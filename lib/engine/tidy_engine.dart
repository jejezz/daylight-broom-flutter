import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../rules/rule.dart';
import 'batch_trash.dart';
import 'file_ops.dart';
import 'history.dart';
import 'ignored_files.dart';
import 'paths.dart';
import 'stability_tracker.dart';

typedef _Signature = ({int size, DateTime modified});

/// 폴더 하나의 변화를 알려 주는 쪽 (테스트에서 바꿔 끼운다).
typedef FolderWatch = Stream<FileSystemEvent> Function(String folder, {required bool recursive});

/// Linux 의 `Directory.watch`는 재귀 감시를 지원하지 않는다.
final _canWatchRecursively = Platform.isMacOS || Platform.isWindows;

/// 감시하는 폴더 하나의 상태. [sub]가 null 이면 끊겨 있어 다시 걸어야 한다.
class _FolderWatcher {
  _FolderWatcher({required this.recursive});

  final bool recursive;
  StreamSubscription<FileSystemEvent>? sub;

  /// 마지막으로 변화 알림을 받은 뒤 이어서 끊긴 횟수.
  int failures = 0;

  /// 다시 걸기 전에 넘길 틱 수.
  int waitTicks = 0;
}

/// 규칙에 걸린 파일 하나와 해야 할 일. 실행하기 전의 계획이라서 미리보기에도 쓴다.
class PlannedAction {
  const PlannedAction({required this.rule, required this.path, required this.facts});

  final Rule rule;
  final String path;
  final FileFacts facts;

  RuleAction get action => rule.action;
}

class PlanResult {
  const PlanResult({required this.actions, required this.waiting});

  final List<PlannedAction> actions;

  /// 규칙에는 맞지만 아직 받는 중일 수 있어 기다리는 파일 수.
  final int waiting;
}

/// 실행한 결과 하나. [resultPath]는 옮긴 곳(이동) 또는 휴지통 안의 위치(알 수 있을 때).
class ActionResult {
  const ActionResult({required this.planned, required this.time, this.resultPath, this.error});

  final PlannedAction planned;
  final DateTime time;
  final String? resultPath;
  final Object? error;

  bool get succeeded => error == null;
}

/// 폴더를 감시하다가 규칙에 맞는 파일을 정리한다.
///
/// - 기본은 폴더 바로 아래의 일반 파일만 본다. 규칙이 [Rule.includeSubfolders]를 켜면 하위 폴더도 훑는다
///   (심볼릭 링크, 숨김 파일·폴더, 다른 규칙의 이동 목적지 폴더는 건드리지 않음).
/// - 받는 중인 임시 파일은 제외하고, 크기·수정 시각이 [settle] 동안 같은 파일만 처리한다.
/// - 규칙은 목록 순서대로 보고 처음 맞는 하나만 적용한다.
class TidyEngine {
  TidyEngine({
    FileOps? ops,
    DateTime Function()? clock,
    this.settle = const Duration(seconds: 5),
    this.tick = const Duration(seconds: 2),
    Map<String, String>? env,
    this.removeEmptyFolders = false,
    BatchTrasher? trasher,
    FolderWatch? watch,
  })  : _ops = ops ?? SystemFileOps(env: env),
        // [ops]를 받았으면 (테스트) 휴지통도 그것으로 하나씩. 아니면 OS 기본 (Windows 는 한 번에 몰아서).
        _trasher = trasher ?? (ops != null ? FileOpsBatchTrasher(ops) : SystemBatchTrasher(ops: SystemFileOps(env: env))),
        _clock = clock ?? DateTime.now,
        _watch = watch ?? ((folder, {required recursive}) => Directory(folder).watch(recursive: recursive)),
        _env = env,
        _stability = StabilityTracker(settle: settle);

  final FileOps _ops;
  final BatchTrasher _trasher;
  final DateTime Function() _clock;
  final FolderWatch _watch;
  final Duration settle;
  final Duration tick;

  /// 하위 폴더의 파일을 옮긴 뒤 그 폴더가 비면 지운다 (감시 폴더 자체는 지우지 않는다).
  bool removeEmptyFolders;
  final Map<String, String>? _env;
  final StabilityTracker _stability;

  List<Rule> _rules = const [];

  /// 건드리지 않을 파일: 되돌려 놓은 파일, 실행에 실패한 파일. 크기·수정 시각이
  /// 그대로인 동안만 건너뛴다 — 되돌린 파일을 규칙이 바로 다시 옮기거나 실패를
  /// 무한히 되풀이하는 일을 막는다.
  final Map<String, _Signature> _suppressed = {};
  final Map<String, _FolderWatcher> _watchers = {};
  Timer? _timer;
  bool _dirty = false;
  bool _busy = false;

  final _results = StreamController<List<ActionResult>>.broadcast();
  final _errors = StreamController<Object>.broadcast();

  /// 실행이 끝날 때마다 그 결과들이 나온다.
  Stream<List<ActionResult>> get results => _results.stream;

  /// 폴더를 열지 못하는 등 감시 중 생긴 오류 (권한 거부 포함).
  Stream<Object> get errors => _errors.stream;

  List<Rule> get rules => _rules;

  bool get isRunning => _timer != null;

  String _folderOf(Rule r) => expandPath(r.watchedFolder, env: _env);

  /// 규칙을 바꾼다. 실행 중이면 감시 폴더도 새 규칙에 맞게 다시 잡는다.
  Future<void> setRules(List<Rule> rules) async {
    _rules = List.unmodifiable(rules);
    if (isRunning) await _syncWatchers();
  }

  /// [path]를 내용이 바뀔 때까지 정리 대상에서 뺀다.
  Future<void> suppress(String path) async {
    try {
      final stat = await File(path).stat();
      if (stat.type == FileSystemEntityType.file) _suppressed[path] = (size: stat.size, modified: stat.modified);
    } on FileSystemException {
      // 이미 없다
    }
  }

  /// 기록한 이동·휴지통 동작을 되돌린다. 원래 폴더가 없어졌으면 만들고, 원래 이름이
  /// 이미 쓰이고 있으면 번호를 붙인다. 되돌려진 경로를 돌려준다.
  Future<String> undo(HistoryEntry entry) async {
    final from = entry.resultPath;
    if (!entry.canUndo || from == null) throw StateError('되돌릴 수 없는 기록입니다');
    if (await FileSystemEntity.type(from, followLinks: false) != FileSystemEntityType.file) {
      throw FileSystemException('옮긴 파일을 찾을 수 없습니다', from);
    }
    final restored = await _ops.move(from, p.dirname(entry.sourcePath), asName: p.basename(entry.sourcePath));
    await suppress(restored);
    return restored;
  }

  /// 지금 폴더들을 훑어서 할 일을 계획한다. 파일을 건드리지 않는다.
  /// [requireStable]이 true면 아직 안정되지 않은 파일은 [PlanResult.waiting]으로만 센다.
  /// [rules]를 주면 저장된 규칙 대신 그것만으로 계획한다 (규칙 편집기의 미리보기).
  Future<PlanResult> plan({required bool requireStable, List<Rule>? rules}) async {
    final now = _clock();
    final byFolder = <String, List<Rule>>{};
    for (final r in (rules ?? _rules).where((r) => r.enabled)) {
      byFolder.putIfAbsent(_folderOf(r), () => []).add(r);
    }

    final destinations = _destinations(rules ?? _rules);
    final actions = <PlannedAction>[];
    final live = <String>{};
    var waiting = 0;

    for (final entry in byFolder.entries) {
      final List<File> files;
      try {
        files = await _listFiles(entry.key, recursive: entry.value.any((r) => r.includeSubfolders), skip: destinations);
      } on FileSystemException catch (e) {
        _errors.add(e);
        continue;
      }
      for (final e in files) {
        final topLevel = p.dirname(e.path) == entry.key;
        final name = p.basename(e.path);
        if (isIgnoredFileName(name)) continue;
        final FileStat stat;
        try {
          stat = await e.stat();
        } on FileSystemException {
          continue; // 그 사이 사라짐
        }
        final facts = FileFacts(name: name, sizeBytes: stat.size, modified: stat.modified);
        final rule = entry.value.where((r) => (topLevel || r.includeSubfolders) && r.matches(facts, now: now)).firstOrNull;
        if (rule == null) continue;
        final held = _suppressed[e.path];
        if (held != null) {
          if (held.size == stat.size && held.modified == stat.modified) continue;
          _suppressed.remove(e.path); // 내용이 바뀌었으니 다시 대상
        }
        live.add(e.path);
        // 수동 정리도 방금 바뀐 파일(받는 중일 수 있음)은 건드리지 않는다.
        if (!requireStable && settle > Duration.zero && now.difference(stat.modified) < settle) {
          waiting++;
          continue;
        }
        if (requireStable &&
            !_stability.isStable(e.path, size: stat.size, modified: stat.modified, now: now)) {
          waiting++;
          continue;
        }
        actions.add(PlannedAction(rule: rule, path: e.path, facts: facts));
      }
    }
    _stability.retainOnly(live);
    return PlanResult(actions: actions, waiting: waiting);
  }

  /// 한 번에 동시에 처리할 파일 수. 특히 Windows에서는 하나마다 프로세스를 띄워
  /// 휴지통으로 보내므로, 순서대로 하나씩 하면 파일이 많을 때 오래 멈춰 있는 것처럼 보인다.
  static const _applyConcurrency = 8;

  /// 계획을 실행한다. 계획한 뒤 파일이 바뀌었으면(받기가 다시 시작되는 등) 건너뛴다.
  /// 실행한 것의 결과만 돌려준다 — 건너뛴 것은 다음 훑기에서 다시 본다.
  /// [onProgress]가 있으면 하나 끝낼 때마다 (끝낸 수, 전체 수)로 부른다.
  Future<List<ActionResult>> apply(
    List<PlannedAction> planned, {
    void Function(int done, int total)? onProgress,
  }) async {
    final total = planned.length;
    final out = List<ActionResult?>.filled(total, null);
    var done = 0;
    void tick() {
      done++;
      onProgress?.call(done, total);
    }

    void finish(int i, FileStat stat, {String? resultPath, Object? error}) {
      final item = planned[i];
      if (error == null) {
        _stability.forget(item.path);
        out[i] = ActionResult(planned: item, time: _clock(), resultPath: resultPath);
      } else {
        _suppressed[item.path] = (size: stat.size, modified: stat.modified);
        out[i] = ActionResult(planned: item, time: _clock(), error: error);
      }
    }

    // 휴지통으로 보낼 것은 모아 두었다가 한 번에 보낸다 (Windows 는 파일마다 PowerShell 을 띄우면 몇 초씩 걸린다).
    final toTrash = <String, (int, FileStat)>{};

    Future<void> run(int i) async {
      final item = planned[i];
      var queued = false;
      try {
        final FileStat stat;
        try {
          stat = await File(item.path).stat();
        } on FileSystemException {
          return;
        }
        if (stat.type != FileSystemEntityType.file ||
            stat.size != item.facts.sizeBytes ||
            stat.modified != item.facts.modified) {
          return;
        }
        switch (item.action) {
          case TrashAction():
            toTrash[item.path] = (i, stat);
            queued = true;
          case MoveAction(:final destination):
            try {
              finish(i, stat, resultPath: await _ops.move(item.path, destination));
            } on Object catch (e) {
              finish(i, stat, error: e);
            }
        }
      } finally {
        if (!queued) tick();
      }
    }

    onProgress?.call(0, total);
    for (var start = 0; start < total; start += _applyConcurrency) {
      final end = (start + _applyConcurrency < total) ? start + _applyConcurrency : total;
      await Future.wait([for (var i = start; i < end; i++) run(i)]);
    }

    if (toTrash.isNotEmpty) {
      final pending = {...toTrash.keys};
      try {
        await for (final r in _trasher.trashAll(toTrash.keys.toList())) {
          if (!pending.remove(r.path)) continue;
          final (i, stat) = toTrash[r.path]!;
          finish(i, stat, resultPath: r.location, error: r.ok ? null : FileSystemException(r.error!, r.path));
          tick();
        }
      } on Object catch (e) {
        for (final path in pending) {
          final (i, stat) = toTrash[path]!;
          finish(i, stat, error: e);
          tick();
        }
        pending.clear();
      }
      // 결과가 오지 않은 것은 다음 훑기에서 다시 본다 (실행하지 않은 것으로 둔다).
      for (final _ in pending) {
        tick();
      }
    }

    final results = out.whereType<ActionResult>().toList();
    if (removeEmptyFolders) await _removeEmptiedFolders([for (final r in results) if (r.succeeded) r.planned]);
    if (results.isNotEmpty) _results.add(results);
    return results;
  }

  /// 켜져 있는 이동 규칙의 목적지 폴더들. 정리된 파일이 쌓이는 곳이라 다시 훑지 않는다.
  Set<String> _destinations(List<Rule> rules) => {
        for (final r in rules.where((r) => r.enabled))
          if (r.action case MoveAction(:final destination)) expandPath(destination, env: _env),
      };

  /// [root] 아래 파일을 모은다. [recursive]면 하위 폴더까지, 단 숨김 폴더와 [skip] 폴더(와 그 아래)는 건너뛴다.
  /// 최상위 폴더를 읽지 못하면 예외를 던지고, 하위 폴더는 읽지 못해도 조용히 넘어간다.
  Future<List<File>> _listFiles(String root, {required bool recursive, required Set<String> skip}) async {
    final files = <File>[];
    final pending = [root];
    while (pending.isNotEmpty) {
      final dir = pending.removeLast();
      final List<FileSystemEntity> entries;
      try {
        entries = await Directory(dir).list(followLinks: false).toList();
      } on FileSystemException {
        if (dir == root) rethrow;
        continue;
      }
      for (final e in entries) {
        if (e is File) {
          files.add(e);
        } else if (recursive && e is Directory) {
          final name = p.basename(e.path);
          if (name.startsWith('.') || skip.any((s) => p.equals(s, e.path) || p.isWithin(s, e.path))) continue;
          pending.add(e.path);
        }
      }
    }
    return files;
  }

  /// 파일을 옮겨 비게 된 하위 폴더를 지운다. 안쪽부터 위로 올라가며, 감시 폴더와 이동 목적지는 남긴다.
  /// 비었거나 `.DS_Store`만 남은 폴더만 지우므로 사라지는 내용이 없다.
  Future<void> _removeEmptiedFolders(List<PlannedAction> done) async {
    final destinations = _destinations(_rules);
    final candidates = {
      for (final a in done)
        if (p.isWithin(_folderOf(a.rule), p.dirname(a.path))) p.dirname(a.path): _folderOf(a.rule),
    };
    final ordered = candidates.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    for (final start in ordered) {
      final root = candidates[start]!;
      var dir = start;
      while (p.isWithin(root, dir) && !destinations.any((d) => p.equals(d, dir))) {
        try {
          final entries = await Directory(dir).list(followLinks: false).toList();
          // Finder가 만든 .DS_Store만 남았으면 빈 폴더로 본다.
          if (entries.any((e) => e is! File || p.basename(e.path) != '.DS_Store')) break;
          for (final e in entries) {
            await e.delete();
          }
          await Directory(dir).delete();
        } on FileSystemException {
          break; // 이미 없거나 지울 수 없음
        }
        dir = p.dirname(dir);
      }
    }
  }

  /// 감시를 시작한다. 시작 직후 한 번 훑고, 이후에는 폴더에 변화가 있을 때만 깨어난다.
  Future<void> start() async {
    if (isRunning) return;
    _dirty = true;
    _timer = Timer.periodic(tick, (_) => _onTick());
    await _syncWatchers();
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    final watchers = _watchers.values.toList();
    _watchers.clear();
    for (final w in watchers) {
      await w.sub?.cancel();
    }
  }

  Future<void> dispose() async {
    await stop();
    await _results.close();
    await _errors.close();
  }

  /// 감시 폴더를 규칙에 맞춘다. 하위 폴더를 포함하는 규칙이 하나라도 있으면 그 폴더는 재귀로 감시한다
  /// (아니면 하위 폴더에 생긴 파일은 최상위에 다른 변화가 있을 때까지 정리되지 않는다).
  Future<void> _syncWatchers() async {
    final wanted = <String, bool>{};
    for (final r in _rules.where((r) => r.enabled)) {
      final folder = _folderOf(r);
      wanted[folder] = (wanted[folder] ?? false) || (r.includeSubfolders && _canWatchRecursively);
    }
    final gone = <_FolderWatcher>[];
    _watchers.removeWhere((folder, w) {
      if (wanted[folder] == w.recursive) return false;
      gone.add(w);
      return true;
    });
    for (final MapEntry(key: folder, value: recursive) in wanted.entries) {
      _watchers.putIfAbsent(folder, () => _FolderWatcher(recursive: recursive));
    }
    for (final w in gone) {
      await w.sub?.cancel();
    }
    await _connectWatchers();
    _dirty = true;
  }

  /// 연결되지 않은 감시를 건다: 처음 거는 것과, 도중에 끊긴 것. 폴더가 없으면 생길 때까지 기다린다
  /// (없다는 오류는 [plan]이 알린다).
  Future<void> _connectWatchers() async {
    for (final MapEntry(key: folder, value: w) in _watchers.entries.toList()) {
      if (w.sub != null) continue;
      if (w.waitTicks > 0) {
        w.waitTicks--;
        continue;
      }
      if (!await Directory(folder).exists()) continue;
      // 기다리는 사이 멈췄거나, 규칙이 바뀌었거나, 다른 쪽이 먼저 걸었다.
      if (!isRunning || w.sub != null || !identical(_watchers[folder], w)) continue;
      try {
        w.sub = _watch(folder, recursive: w.recursive).listen(
          (_) {
            w.failures = 0;
            _dirty = true;
          },
          onError: (Object e) => _onWatchLost(w, e),
          onDone: () => _onWatchLost(w, null),
          cancelOnError: true,
        );
      } on FileSystemException catch (e) {
        _onWatchLost(w, e);
      }
      _dirty = true; // 끊겨 있던 동안의 변화는 알림이 오지 않았다
    }
  }

  /// 감시가 끊겼다. Windows 는 변화가 한꺼번에 몰리면 알림 버퍼가 넘쳐 감시를 닫고, 감시하던 폴더가 지워져도 닫힌다.
  /// 다음 틱에 다시 걸고, 거듭 실패하면 간격을 늘린다. 바로 이어지면 알릴 일이 아니므로 다시 걸기도 실패했을 때 한 번만 알린다.
  void _onWatchLost(_FolderWatcher w, Object? error) {
    w.sub = null;
    w.failures++;
    w.waitTicks = w.failures == 1 ? 0 : 1 << (w.failures - 1).clamp(1, 5);
    if (w.failures == 2 && error != null && !_errors.isClosed) _errors.add(error);
  }

  Future<void> _onTick() async {
    if (_busy) return;
    _busy = true;
    try {
      await _connectWatchers();
      if (!_dirty || !isRunning) return;
      _dirty = false;
      final plan = await this.plan(requireStable: true);
      final done = await apply(plan.actions);
      // 기다리는 파일이 있거나 건너뛴 것이 있으면 변화 알림이 없어도 다시 본다.
      if (plan.waiting > 0 || done.length < plan.actions.length) _dirty = true;
    } on Object catch (e) {
      _errors.add(e);
    } finally {
      _busy = false;
    }
  }
}
