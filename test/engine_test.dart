import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:daylight_broom/engine/batch_trash.dart';
import 'package:daylight_broom/engine/file_ops.dart';
import 'package:daylight_broom/engine/ignored_files.dart';
import 'package:daylight_broom/engine/paths.dart';
import 'package:daylight_broom/engine/stability_tracker.dart';
import 'package:daylight_broom/engine/tidy_engine.dart';
import 'package:daylight_broom/rules/rule.dart';

class _FakeOps implements FileOps {
  final trashed = <String>[];

  @override
  Future<String> move(String src, String destDir, {String? asName}) =>
      SystemFileOps().move(src, destDir, asName: asName);

  @override
  Future<String?> trash(String path) async {
    trashed.add(path);
    File(path).deleteSync();
    return '/fake-trash/$path';
  }
}

/// 한 번에 받은 목록을 기록하고, [failOn]은 실패로 돌려준다.
class _RecordingTrasher implements BatchTrasher {
  final calls = <List<String>>[];
  final failOn = <String>{};

  @override
  Stream<TrashResult> trashAll(List<String> paths) async* {
    calls.add(paths);
    for (final p in paths) {
      if (failOn.any(p.endsWith)) {
        yield TrashResult(p, 'locked');
      } else {
        File(p).deleteSync();
        yield TrashResult(p, null, '/trash/$p');
      }
    }
  }
}

void main() {
  group('expandPath', () {
    const env = {'HOME': '/Users/me'};
    test('~를 홈으로 풀고 끝 구분자를 없앤다', () {
      expect(expandPath('~', env: env), '/Users/me');
      expect(expandPath('~/Downloads/', env: env), '/Users/me/Downloads');
      expect(expandPath('/tmp/x', env: env), '/tmp/x');
    });
  });

  group('isIgnoredFileName', () {
    test('받는 중·숨김·OS 파일은 제외', () {
      for (final n in ['a.crdownload', 'B.PART', 'c.download', '.DS_Store', '~\$doc.docx', 'Thumbs.db', 'x.tmp']) {
        expect(isIgnoredFileName(n), isTrue, reason: n);
      }
      for (final n in ['a.pdf', 'download.zip', 'part1.txt']) {
        expect(isIgnoredFileName(n), isFalse, reason: n);
      }
    });
  });

  group('StabilityTracker', () {
    final t0 = DateTime(2026, 10, 1, 12);
    final m = DateTime(2026, 10, 1, 11);

    test('처음 본 파일은 불안정, settle 동안 같으면 안정', () {
      final t = StabilityTracker(settle: const Duration(seconds: 5));
      expect(t.isStable('a', size: 10, modified: m, now: t0), isFalse);
      expect(t.isStable('a', size: 10, modified: m, now: t0.add(const Duration(seconds: 4))), isFalse);
      expect(t.isStable('a', size: 10, modified: m, now: t0.add(const Duration(seconds: 5))), isTrue);
    });

    test('크기가 바뀌면 다시 처음부터 센다', () {
      final t = StabilityTracker(settle: const Duration(seconds: 5));
      t.isStable('a', size: 10, modified: m, now: t0);
      expect(t.isStable('a', size: 20, modified: m, now: t0.add(const Duration(seconds: 6))), isFalse);
      expect(t.isStable('a', size: 20, modified: m, now: t0.add(const Duration(seconds: 11))), isTrue);
    });
  });

  group('uniquePath', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('daylight_broom_unique_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('같은 이름이 있으면 번호를 붙인다 (겹 확장자 포함)', () async {
      expect(await uniquePath(dir.path, 'a.pdf'), p.join(dir.path, 'a.pdf'));
      File('${dir.path}/a.pdf').writeAsStringSync('x');
      expect(await uniquePath(dir.path, 'a.pdf'), p.join(dir.path, 'a (1).pdf'));
      File('${dir.path}/a (1).pdf').writeAsStringSync('x');
      expect(await uniquePath(dir.path, 'a.pdf'), p.join(dir.path, 'a (2).pdf'));
      File('${dir.path}/b.tar.gz').writeAsStringSync('x');
      expect(await uniquePath(dir.path, 'b.tar.gz'), p.join(dir.path, 'b (1).tar.gz'));
    });
  });

  test('휴지통 일괄 전송은 임시 폴더를 남기지 않는다', () async {
    Set<String> temps() => {
          for (final e in Directory.systemTemp.listSync())
            if (p.basename(e.path).startsWith('daylight_broom_trash_')) e.path,
        };
    final before = temps();
    // 없는 파일이라 결과는 실패지만 (다른 OS 에는 PowerShell 도 없다) 임시 폴더는 늘 만들어진다.
    final missing = p.join(Directory.systemTemp.path, 'daylight_broom_no_such_file');
    final results = await SystemBatchTrasher(ops: _FakeOps(), isWindows: true).trashAll([missing]).toList();
    expect(results.single.ok, isFalse);
    expect(temps().difference(before), isEmpty);
  });

  group('TidyEngine', () {
    late Directory root;
    late Directory downloads;
    late _FakeOps ops;
    var now = DateTime.now();

    Rule moveRule(String id, List<String> ext, String dest, {int? olderThanDays}) => Rule(
          id: id,
          name: id,
          watchedFolder: downloads.path,
          condition: RuleCondition(extensions: ext, olderThanDays: olderThanDays),
          action: MoveAction(dest),
        );

    File put(String name, {String body = 'data', Duration age = Duration.zero}) {
      final f = File('${downloads.path}/$name')..writeAsStringSync(body);
      f.setLastModifiedSync(DateTime.now().subtract(age));
      return f;
    }

    setUp(() {
      root = Directory.systemTemp.createTempSync('daylight_broom_engine_');
      downloads = Directory('${root.path}/Downloads')..createSync();
      ops = _FakeOps();
      now = DateTime.now();
    });
    tearDown(() => root.deleteSync(recursive: true));

    TidyEngine engine({Duration settle = Duration.zero}) =>
        TidyEngine(ops: ops, settle: settle, clock: () => now);

    test('처음 맞는 규칙 하나만 적용하고, 꺼진 규칙·무관한 파일은 건드리지 않는다', () async {
      put('a.pdf');
      put('b.txt');
      final e = engine();
      await e.setRules([
        moveRule('off', ['pdf'], '${root.path}/off').copyWith(enabled: false),
        moveRule('first', ['pdf'], '${root.path}/first'),
        moveRule('second', ['pdf', 'txt'], '${root.path}/second'),
      ]);
      final plan = await e.plan(requireStable: false);
      expect({for (final a in plan.actions) a.facts.name: a.rule.id}, {'a.pdf': 'first', 'b.txt': 'second'});
    });

    test('임시 파일·숨김 파일·하위 폴더·링크는 계획에서 빠진다', () async {
      put('a.pdf.crdownload');
      put('.hidden.pdf');
      put('real.pdf');
      Directory('${downloads.path}/sub.pdf').createSync();
      File('${downloads.path}/sub.pdf/inner.pdf').writeAsStringSync('x');
      Link('${downloads.path}/link.pdf').createSync('${downloads.path}/real.pdf');
      final e = engine();
      await e.setRules([moveRule('r', ['pdf', 'crdownload'], '${root.path}/out')]);
      final plan = await e.plan(requireStable: false);
      expect(plan.actions.map((a) => a.facts.name), ['real.pdf']);
    });

    test('requireStable이면 처음엔 기다리고 settle이 지나면 계획한다', () async {
      put('a.pdf');
      final e = engine(settle: const Duration(seconds: 5));
      await e.setRules([moveRule('r', ['pdf'], '${root.path}/out')]);
      var plan = await e.plan(requireStable: true);
      expect((plan.actions.length, plan.waiting), (0, 1));
      now = now.add(const Duration(seconds: 6));
      plan = await e.plan(requireStable: true);
      expect((plan.actions.length, plan.waiting), (1, 0));
    });

    test('이동: 실제로 옮기고, 같은 이름이 있으면 덮어쓰지 않는다', () async {
      final out = Directory('${root.path}/out')..createSync();
      File('${out.path}/a.pdf').writeAsStringSync('old');
      put('a.pdf', body: 'new');
      final e = engine();
      await e.setRules([moveRule('r', ['pdf'], out.path)]);
      final results = await e.apply((await e.plan(requireStable: false)).actions);
      expect(results.single.succeeded, isTrue);
      expect(results.single.resultPath, p.join(out.path, 'a (1).pdf'));
      expect(File('${out.path}/a.pdf').readAsStringSync(), 'old');
      expect(File('${out.path}/a (1).pdf').readAsStringSync(), 'new');
      expect(File('${downloads.path}/a.pdf').existsSync(), isFalse);
    });

    test('휴지통: 오래된 파일만 보낸다', () async {
      put('old.zip', age: const Duration(days: 40));
      put('new.zip');
      final e = engine();
      await e.setRules([
        Rule(
          id: 't',
          name: 't',
          watchedFolder: downloads.path,
          condition: const RuleCondition(extensions: ['zip'], olderThanDays: 30),
          action: const TrashAction(),
        ),
      ]);
      final results = await e.apply((await e.plan(requireStable: false)).actions);
      expect(results.map((r) => r.planned.facts.name), ['old.zip']);
      expect(ops.trashed.single, endsWith('old.zip'));
      expect(File('${downloads.path}/new.zip').existsSync(), isTrue);
    });

    test('휴지통 규칙은 한 번에 몰아서 보내고, 실패한 파일은 다음에 다시 시도하지 않는다', () async {
      for (final n in ['a.zip', 'b.zip', 'c.zip']) {
        put(n, age: const Duration(days: 40));
      }
      put('keep.pdf');
      final trasher = _RecordingTrasher()..failOn.add('b.zip');
      final e = TidyEngine(ops: ops, trasher: trasher);
      addTearDown(e.dispose);
      await e.setRules([
        Rule(
          id: 't',
          name: 't',
          watchedFolder: downloads.path,
          condition: const RuleCondition(extensions: ['zip'], olderThanDays: 30),
          action: const TrashAction(),
        ),
      ]);
      final progress = <(int, int)>[];
      final results =
          await e.apply((await e.plan(requireStable: false)).actions, onProgress: (d, t) => progress.add((d, t)));
      expect(trasher.calls, hasLength(1)); // 한 번에
      expect(trasher.calls.single.map((p) => p.split(RegExp(r'[/\\]')).last), unorderedEquals(['a.zip', 'b.zip', 'c.zip']));
      expect(ops.trashed, isEmpty); // 하나씩 보내는 길은 쓰지 않았다
      final byName = {for (final r in results) r.planned.facts.name: r};
      expect(byName['a.zip']!.succeeded, isTrue);
      expect(byName['a.zip']!.resultPath, startsWith('/trash/')); // 되돌리기용 위치를 넘긴다
      expect(byName['b.zip']!.error, isA<FileSystemException>());
      expect(progress.last, (3, 3));
      // 실패한 b.zip 은 그대로인 동안 다시 계획하지 않는다.
      expect((await e.plan(requireStable: false)).actions, isEmpty);
    });

    test('계획 뒤에 파일이 바뀌었으면 건너뛴다', () async {
      final f = put('a.pdf');
      final e = engine();
      await e.setRules([moveRule('r', ['pdf'], '${root.path}/out')]);
      final plan = await e.plan(requireStable: false);
      f.writeAsStringSync('more data now'); // 받기가 계속되는 상황
      expect(await e.apply(plan.actions), isEmpty);
      expect(f.existsSync(), isTrue);
    });

    test('감시: 새로 생긴 파일을 안정된 뒤 자동으로 옮긴다', () async {
      final out = '${root.path}/out';
      final e = TidyEngine(
        ops: ops,
        settle: const Duration(milliseconds: 300),
        tick: const Duration(milliseconds: 100),
      );
      addTearDown(e.dispose);
      await e.setRules([moveRule('r', ['txt'], out)]);
      await e.start();

      final moved = e.results.first.timeout(const Duration(seconds: 8));
      put('late.txt');
      final results = await moved;
      expect(results.single.planned.facts.name, 'late.txt');
      expect(File('$out/late.txt').existsSync(), isTrue);
      expect(File('${downloads.path}/late.txt').existsSync(), isFalse);
    });

    TidyEngine watching({FolderWatch? watch}) => TidyEngine(
          ops: ops,
          settle: const Duration(milliseconds: 300),
          tick: const Duration(milliseconds: 100),
          watch: watch,
        );

    /// 시작 직후의 첫 훑기가 지나가기를 기다린다: 그 뒤로는 폴더 변화 알림만이 엔진을 깨운다.
    Future<void> firstScan() => Future<void>.delayed(const Duration(milliseconds: 1000));

    test('감시: 하위 폴더를 포함하는 규칙은 하위 폴더에 생긴 파일도 알아챈다', () async {
      final inner = Directory(p.join(downloads.path, 'inner'))..createSync();
      final e = watching();
      addTearDown(e.dispose);
      await e.setRules([moveRule('r', ['txt'], '${root.path}/out').copyWith(includeSubfolders: true)]);
      await e.start();
      await firstScan();

      final moved = e.results.first.timeout(const Duration(seconds: 8));
      File(p.join(inner.path, 'late.txt')).writeAsStringSync('x');
      expect((await moved).single.planned.facts.name, 'late.txt');
    });

    test('감시: 폴더가 지워졌다 다시 생기면 다시 감시한다', () async {
      final e = watching();
      addTearDown(e.dispose);
      await e.setRules([moveRule('r', ['txt'], '${root.path}/out')]);
      await e.start();
      await firstScan();
      downloads.deleteSync();
      await firstScan();
      downloads.createSync();
      await firstScan();

      final moved = e.results.first.timeout(const Duration(seconds: 8));
      put('late.txt');
      expect((await moved).single.planned.facts.name, 'late.txt');
    });

    test('감시: 오류로 끊기면 다시 걸고, 끊긴 사이의 변화도 처리한다', () async {
      final opened = <({StreamController<FileSystemEvent> events, bool recursive})>[];
      final e = watching(watch: (folder, {required recursive}) {
        final c = StreamController<FileSystemEvent>();
        opened.add((events: c, recursive: recursive));
        return c.stream;
      });
      addTearDown(e.dispose);
      final errors = <Object>[];
      e.errors.listen(errors.add);
      final rule = moveRule('r', ['txt'], '${root.path}/out');
      await e.setRules([rule]);
      await e.start();
      await firstScan();
      expect(opened.single.recursive, isFalse);

      // 하위 폴더 옵션을 켜면 재귀로 다시 건다.
      await e.setRules([rule.copyWith(includeSubfolders: true)]);
      expect(opened, hasLength(2));
      expect(opened.first.events.hasListener, isFalse);
      expect(opened.last.recursive, isTrue);
      await firstScan();

      // Windows 에서 알림 버퍼가 넘쳤을 때처럼 오류를 내고 닫힌다. 알림 없이 생긴 파일도 다시 건 뒤 옮긴다.
      final moved = e.results.first.timeout(const Duration(seconds: 8));
      put('late.txt');
      opened.last.events.addError(const FileSystemException('Directory watcher closed unexpectedly'));
      unawaited(opened.last.events.close());
      expect((await moved).single.planned.facts.name, 'late.txt');
      expect(opened, hasLength(3));
      expect(errors, isEmpty); // 바로 이어졌으니 알리지 않는다
    });

    test('감시: 다시 걸기가 계속 실패하면 한 번만 알리고 간격을 늘린다', () async {
      var tries = 0;
      final e = watching(watch: (folder, {required recursive}) {
        tries++;
        return Stream.error(const FileSystemException('denied'));
      });
      addTearDown(e.dispose);
      final errors = <Object>[];
      e.errors.listen(errors.add);
      await e.setRules([moveRule('r', ['txt'], '${root.path}/out')]);
      await e.start();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(errors, hasLength(1));
      expect(tries, inInclusiveRange(2, 5)); // 틱마다 걸면 15번쯤
    });

    test('감시 폴더가 없으면 오류를 알리고 멈추지 않는다', () async {
      final e = engine();
      addTearDown(e.dispose);
      final err = e.errors.first.timeout(const Duration(seconds: 3));
      await e.setRules([
        Rule(
          id: 'x',
          name: 'x',
          watchedFolder: '${root.path}/nope',
          condition: const RuleCondition(extensions: ['pdf']),
          action: const TrashAction(),
        ),
      ]);
      await e.plan(requireStable: false);
      expect(await err, isA<FileSystemException>());
    });

    group('하위 폴더', () {
      Rule sub({bool include = true}) =>
          moveRule('r', ['pdf'], '${downloads.path}/Sorted').copyWith(includeSubfolders: include);

      test('옵션을 켠 규칙만 하위 폴더를 보고, 숨김 폴더와 이동 목적지는 건너뛴다', () async {
        put('top.pdf');
        for (final d in ['a/b', '.hid', 'Sorted']) {
          Directory('${downloads.path}/$d').createSync(recursive: true);
          File('${downloads.path}/$d/in.pdf').writeAsStringSync('x');
        }
        final e = engine();
        await e.setRules([sub(include: false)]);
        expect((await e.plan(requireStable: false)).actions.map((a) => a.facts.name), ['top.pdf']);
        await e.setRules([sub()]);
        final paths = (await e.plan(requireStable: false)).actions.map((a) => p.relative(a.path, from: downloads.path));
        expect(paths.toSet(), {'top.pdf', p.join('a', 'b', 'in.pdf')});
      });

      test('비게 된 폴더는 옵션이 켜졌을 때만 지우고, 감시 폴더와 비어 있지 않은 폴더는 남긴다', () async {
        Directory('${downloads.path}/a/b').createSync(recursive: true);
        File('${downloads.path}/a/b/in.pdf').writeAsStringSync('x');
        File('${downloads.path}/a/b/.DS_Store').writeAsStringSync('x');
        Directory('${downloads.path}/keep').createSync();
        File('${downloads.path}/keep/in.pdf').writeAsStringSync('x');
        File('${downloads.path}/keep/note.txt').writeAsStringSync('x');

        final off = engine();
        await off.setRules([sub()]);
        await off.apply((await off.plan(requireStable: false)).actions);
        expect(Directory('${downloads.path}/a/b').existsSync(), isTrue);

        File('${downloads.path}/a/b/in.pdf').writeAsStringSync('y'); // 위에서 이미 옮겼으니 다시 만든다
        final on = TidyEngine(ops: ops, settle: Duration.zero, clock: () => now, removeEmptyFolders: true);
        await on.setRules([sub()]);
        await on.apply((await on.plan(requireStable: false)).actions);
        expect(Directory('${downloads.path}/a').existsSync(), isFalse);
        expect(Directory('${downloads.path}/keep').existsSync(), isTrue);
        expect(downloads.existsSync(), isTrue);
        expect(Directory('${downloads.path}/Sorted').existsSync(), isTrue);
      });
    });
  });
}
