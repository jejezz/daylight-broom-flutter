import 'dart:async';
import 'dart:io';

import 'package:daylight_broom/cleaner/disk_info.dart';
import 'package:daylight_broom/cleaner/format.dart';
import 'package:daylight_broom/duplicates/duplicate_controller.dart';
import 'package:daylight_broom/duplicates/duplicate_scanner.dart';
import 'package:daylight_broom/engine/batch_trash.dart';
import 'package:daylight_broom/engine/file_ops.dart';
import 'package:daylight_broom/engine/history.dart';
import 'package:daylight_broom/engine/tidy_engine.dart';
import 'package:daylight_broom/engine/tidy_service.dart';
import 'package:daylight_broom/l10n/app_localizations.dart';
import 'package:daylight_broom/rules/rule_store.dart';
import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/broom/buttons.dart';
import 'package:daylight_broom/ui/duplicates_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _Ops implements FileOps {
  final trashed = <String>[];
  final failOn = <String>{};

  @override
  Future<String> move(String src, String destDir, {String? asName}) => throw UnimplementedError();

  @override
  Future<String?> trash(String path) async {
    if (failOn.contains(path)) throw const FileSystemException('busy');
    trashed.add(path);
    return null;
  }
}

class _Disk extends DiskInfo {
  final revealed = <String>[];

  @override
  Future<void> reveal(String path) async => revealed.add(path);
}

/// 파일을 쓰지 않는 기록 저장소 (위젯 시험의 가짜 시간 안에서 파일 입출력이 멈추지 않게).
class _MemoryHistory extends HistoryStore {
  _MemoryHistory() : super(Directory.systemTemp);

  @override
  Future<List<HistoryEntry>> load() async => [];

  @override
  Future<void> save(List<HistoryEntry> entries) async {}
}

/// 손으로 조종하는 찾기: 진행·묶음을 원하는 때에 보내고, 정지를 기록한다.
class _FakeScan {
  late void Function(DuplicateProgress) progress;
  late void Function(DuplicateGroup) group;
  final done = Completer<DuplicateScanResult?>();
  var cancelled = 0;

  Future<DuplicateScanHandle> start(String root, void Function(DuplicateProgress) onProgress, void Function(DuplicateGroup) onGroup) async {
    progress = onProgress;
    group = onGroup;
    return DuplicateScanHandle(done.future, onCancel: () {
      cancelled++;
      if (!done.isCompleted) done.complete(null);
    });
  }
}

/// 경과 시간을 손으로 정하는 상태 (가짜 시간 안에서는 Stopwatch 가 흐르지 않는다).
class _TimedController extends DuplicateController {
  _TimedController({super.starter, super.ops});

  Duration time = Duration.zero;

  @override
  Duration get elapsed => time;
}

/// 결과를 손으로 하나씩 내보내는 휴지통. 구독이 끊기면 [cancelled].
class _StepTrasher implements BatchTrasher {
  final out = StreamController<TrashResult>();
  List<String> asked = [];
  var cancelled = false;

  @override
  Stream<TrashResult> trashAll(List<String> paths) {
    asked = paths;
    out.onCancel = () => cancelled = true;
    return out.stream;
  }
}

DuplicateGroup _group(String hash, int bytes, List<String> paths) => DuplicateGroup(
      hash: hash,
      bytes: bytes,
      files: [for (var i = 0; i < paths.length; i++) DuplicateFile(path: paths[i], bytes: bytes, modified: DateTime(2026, 1, i + 1))],
    );

void main() {
  group('runDuplicateScan', () {
    late Directory root;
    setUp(() => root = Directory.systemTemp.createTempSync('daylight_broom_dup_'));
    tearDown(() => root.deleteSync(recursive: true));

    void write(String rel, List<int> bytes) {
      final f = File(p.join(root.path, rel));
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(bytes);
    }

    test('내용이 같은 파일만 묶고, 크기만 같거나 뒷부분만 다른 파일은 뺀다', () async {
      final big = List<int>.generate(200 * 1024, (i) => i % 251);
      final bigOther = [...big]..[big.length - 1] ^= 1; // 앞부분 64KB 는 같고 끝 1바이트만 다르다
      write('a/photo.jpg', big);
      write('b/photo copy.jpg', big);
      write('c/다른이름.bin', big);
      write('d/almost.jpg', bigOther);
      write('x.txt', 'hello'.codeUnits);
      write('sub/y.txt', 'hello'.codeUnits);
      write('z.txt', 'world'.codeUnits); // 크기는 같고 내용이 다르다
      write('empty1', []);
      write('empty2', []);
      write('.hidden/copy.txt', 'hello'.codeUnits); // 숨김 폴더는 보지 않는다
      write('Some.app/Contents/x.txt', 'hello'.codeUnits); // 패키지 안은 보지 않는다
      write('dl.crdownload', 'hello'.codeUnits); // 다운로드 중인 파일

      final found = <DuplicateGroup>[];
      final progress = <DuplicateProgress>[];
      final r = await runDuplicateScan(root.path, onGroup: found.add, onProgress: progress.add);

      expect(r, isNotNull);
      expect(r!.groups, hasLength(2));
      expect(found, hasLength(2)); // 찾는 대로 알렸다
      final bigGroup = r.groups.first; // 확보 용량이 큰 것부터
      expect(bigGroup.files.map((f) => p.basename(f.path)), unorderedEquals(['photo.jpg', 'photo copy.jpg', '다른이름.bin']));
      expect(bigGroup.wastedBytes, big.length * 2);
      expect(r.groups[1].files.map((f) => p.basename(f.path)), unorderedEquals(['x.txt', 'y.txt']));
      expect(progress.last.done, progress.last.total);
      expect(progress.any((x) => x.current.isNotEmpty), isTrue);
    });

    test('취소하면 null', () async {
      write('a.txt', 'same'.codeUnits);
      write('b.txt', 'same'.codeUnits);
      expect(await runDuplicateScan(root.path, isCancelled: () => true), isNull);
    });

    test('isolate 에서 돌려도 같은 결과를 받는다', () async {
      write('a.txt', 'same'.codeUnits);
      write('b/c.txt', 'same'.codeUnits);
      final groups = <DuplicateGroup>[];
      final handle = await startDuplicateScan(root.path, onGroup: groups.add);
      final r = await handle.result;
      expect(r!.groups.single.files, hasLength(2));
      expect(groups, hasLength(1));
    });
  });

  group('DuplicateController', () {
    test('휴지통으로 보내는 동안 진행을 알리고, 정지하면 남은 것은 선택된 채로 둔다', () async {
      final dir = Directory.systemTemp.createTempSync('daylight_broom_dup_stop_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final paths = [for (final n in ['a', 'b', 'c', 'd']) (File(p.join(dir.path, n))..writeAsStringSync('x')).path];
      final fake = _FakeScan();
      final trasher = _StepTrasher();
      final c = DuplicateController(starter: fake.start, trasher: trasher);
      final scanning = c.scan(dir.path);
      await Future<void>.delayed(Duration.zero);
      final g = _group('h', 1, paths);
      fake.group(g);
      fake.done.complete(DuplicateScanResult(root: dir.path, groups: [g], scannedFiles: 4, unreadable: 0));
      await scanning;

      c.selectAllButOldest(); // b, c, d
      final trashing = c.trashSelected();
      await Future<void>.delayed(Duration.zero);
      expect((c.trashing, c.trashDone, c.trashTotal), (true, 0, 3));
      expect(trasher.asked, paths.skip(1));

      File(paths[1]).deleteSync(); // 실제로 옮겨진 것처럼
      trasher.out.add(TrashResult(paths[1]));
      await Future<void>.delayed(Duration.zero);
      expect((c.trashDone, c.trashCurrent), (1, paths[1]));

      c.stopTrash();
      trasher.out.add(TrashResult(paths[2], 'busy'));
      await trashing;
      expect(trasher.cancelled, isTrue);
      expect(c.trashing, isFalse);
      expect(c.trashStopped, isTrue);
      expect(c.lastMoved, 1);
      expect(c.failedCount, 1);
      expect(c.selected, {paths[2], paths[3]}); // 실패한 것과 보내지 않은 것
      expect(c.groups.single.files.map((f) => f.path), [paths[0], paths[2], paths[3]]);
    });

    test('백업 폴더로 옮기면 고른 폴더 이름과 하위 경로를 두고 원래 자리에서는 사라진다', () async {
      final base = Directory.systemTemp.createTempSync('daylight_broom_dup_backup_');
      addTearDown(() => base.deleteSync(recursive: true));
      final sub = Directory(p.join(base.path, 'photos', 'sub'))..createSync(recursive: true);
      final top = p.join(base.path, 'photos');
      final a = (File(p.join(top, 'a.txt'))..writeAsStringSync('x')).path;
      final b = (File(p.join(sub.path, 'b.txt'))..writeAsStringSync('x')).path;
      final dest = p.join(base.path, 'backup');
      final fake = _FakeScan();
      final records = <HistoryEntry>[];
      final c = DuplicateController(starter: fake.start, ops: SystemFileOps(), onRecord: records.add);
      final scanning = c.scan(top);
      await Future<void>.delayed(Duration.zero);
      final g = _group('h', 1, [a, b]);
      fake.group(g);
      fake.done.complete(DuplicateScanResult(root: top, groups: [g], scannedFiles: 2, unreadable: 0));
      await scanning;

      expect(c.canBackupTo(top), isFalse);
      expect(c.canBackupTo(p.join(top, 'sub')), isFalse);
      expect(c.canBackupTo(dest), isTrue);

      c.selectAllButOldest(); // b
      await c.backupSelected(dest);
      expect(File(b).existsSync(), isFalse);
      expect(File(p.join(dest, 'photos', 'sub', 'b.txt')).existsSync(), isTrue);
      expect(File(a).existsSync(), isTrue);
      expect(c.lastBackupDir, dest);
      expect(records.single.resultPath, dest);
    });

    test('드라이브 루트를 골라도 백업 폴더 안으로 옮긴다', () {
      String name(String root, p.Context ctx) => DuplicateController.backupFolderName(root, context: ctx);
      expect(name(r'E:\', p.windows), 'E');
      expect(name('E:', p.windows), 'E');
      expect(name(r'\\nas\pics', p.windows), 'nas_pics');
      expect(name(r'C:\Users\me\Photos', p.windows), 'Photos');
      expect(name('/', p.posix), '');
      expect(name('/Users/me/a:', p.posix), 'a:'); // 루트가 아니면 이름 그대로
      for (final root in [r'E:\', 'E:', r'\\nas\pics']) {
        final to = p.windows.join(r'D:\backup', name(root, p.windows), 'sub');
        expect(p.windows.isWithin(r'D:\backup', to), isTrue, reason: to);
      }
    });

    test('링크를 거친 경로로 골라도 찾은 폴더 안이면 백업 폴더로 쓸 수 없다', () async {
      final base = Directory.systemTemp.createTempSync('daylight_broom_dup_link_');
      addTearDown(() => base.deleteSync(recursive: true));
      final top = p.join(base.path, 'photos');
      Directory(p.join(top, 'sub')).createSync(recursive: true);
      Directory(p.join(base.path, 'backup')).createSync();
      final link = (Link(p.join(base.path, 'link'))..createSync(top)).path;

      for (final (root, other) in [(top, link), (link, top)]) {
        final fake = _FakeScan();
        final c = DuplicateController(starter: fake.start, ops: SystemFileOps());
        final scanning = c.scan(root);
        await Future<void>.delayed(Duration.zero);
        fake.done.complete(DuplicateScanResult(root: root, groups: [], scannedFiles: 0, unreadable: 0));
        await scanning;

        expect(c.canBackupTo(other), isFalse);
        expect(c.canBackupTo(p.join(other, 'sub')), isFalse);
        expect(c.canBackupTo(p.join(other, 'new', 'deep')), isFalse); // 아직 없는 폴더
        expect(c.canBackupTo(p.join(base.path, 'backup')), isTrue);
        expect(c.canBackupTo(p.join(base.path, 'photos2')), isTrue); // 이름만 비슷한 폴더
      }
    });

    test('FileOpsBatchTrasher 는 하나씩 보내고 실패도 결과로 알린다', () async {
      final ops = _Ops()..failOn.add('/b');
      final results = await FileOpsBatchTrasher(ops).trashAll(['/a', '/b', '/c']).toList();
      expect([for (final r in results) (r.path, r.ok)], [('/a', true), ('/b', false), ('/c', true)]);
      expect(ops.trashed, ['/a', '/c']);
    });

    test('찾는 대로 목록에 붙고, 정지하면 찾은 것을 남긴다', () async {
      final fake = _FakeScan();
      final c = DuplicateController(starter: fake.start, ops: _Ops());
      final scanning = c.scan('/r');
      await Future<void>.delayed(Duration.zero);
      expect(c.scanning, isTrue);
      fake.progress(const DuplicateProgress(phase: DuplicatePhase.hashing, files: 10, done: 5, total: 20, current: '/r/a'));
      fake.group(_group('h1', 100, ['/r/a', '/r/b']));
      expect(c.groups, hasLength(1));
      expect(c.progress!.current, '/r/a');
      c.cancel();
      await scanning;
      expect(fake.cancelled, 1);
      expect(c.status, DuplicateStatus.cancelled);
      expect(c.groups, hasLength(1));
    });

    testWidgets('묶음이 쏟아져도 화면 알림은 모아서 하고, 마지막 것까지 알린다', (tester) async {
      final fake = _FakeScan();
      final c = DuplicateController(starter: fake.start, ops: _Ops());
      final scanning = c.scan('/r');
      await tester.pump();
      var notified = 0;
      var seen = 0;
      c.addListener(() {
        notified++;
        seen = c.groups.length;
      });
      for (var i = 0; i < 1000; i++) {
        fake.group(_group('h$i', 100, ['/r/a$i', '/r/b$i']));
      }
      expect(c.groups, hasLength(1000)); // 상태는 바로 바뀐다
      expect(notified, 1);
      await tester.pump(DuplicateController.scanNotifyInterval);
      expect(notified, 2);
      expect(seen, 1000);
      // 정지하면 밀린 알림을 기다리지 않고 바로 알린다.
      fake.group(_group('last', 100, ['/r/a', '/r/b']));
      c.cancel();
      await scanning;
      expect(c.status, DuplicateStatus.cancelled);
      expect(seen, 1001);
      final after = notified;
      await tester.pump(DuplicateController.scanNotifyInterval * 2);
      expect(notified, after);
      c.dispose();
    });

    test('묶음마다 하나는 남긴다: 마지막 하나는 고를 수 없다', () async {
      final fake = _FakeScan();
      final c = DuplicateController(starter: fake.start, ops: _Ops());
      final scanning = c.scan('/r');
      await Future<void>.delayed(Duration.zero);
      final g = _group('h', 10, ['/r/a', '/r/b', '/r/c']);
      fake.group(g);
      fake.done.complete(DuplicateScanResult(root: '/r', groups: [g], scannedFiles: 3, unreadable: 0));
      await scanning;

      c.toggle(g, '/r/a', true);
      c.toggle(g, '/r/b', true);
      c.toggle(g, '/r/c', true);
      expect(c.selected, {'/r/a', '/r/b'});
      expect(c.canSelect(g, '/r/c'), isFalse);

      c.selectAllButOldest();
      expect(c.selected, {'/r/b', '/r/c'});
    });

    test('고른 것과 파일 하나를 휴지통으로 보내고 이력에 남긴다', () async {
      final fake = _FakeScan();
      final ops = _Ops()..failOn.add('/r/q2');
      final records = <HistoryEntry>[];
      var changed = 0;
      final c = DuplicateController(starter: fake.start, ops: ops, onRecord: records.add, onChanged: () => changed++);
      final scanning = c.scan('/r');
      await Future<void>.delayed(Duration.zero);
      final g1 = _group('h1', 100, ['/r/a', '/r/b', '/r/c']);
      final g2 = _group('h2', 50, ['/r/q1', '/r/q2']);
      fake.group(g1);
      fake.group(g2);
      fake.done.complete(DuplicateScanResult(root: '/r', groups: [g1, g2], scannedFiles: 5, unreadable: 0));
      await scanning;

      c.selectAllButOldest();
      await c.trashSelected();
      expect(ops.trashed, ['/r/b', '/r/c']);
      expect(c.failedCount, 1);
      expect(c.lastMoved, 200);
      expect(c.groups.single.hash, 'h2'); // h1 은 하나만 남아 빠졌다
      expect(c.selected, {'/r/q2'}); // 실패한 것만 선택에 남는다
      expect(records.single.kind, HistoryKind.duplicates);
      expect(records.single.count, 2);
      expect(changed, 1);

      ops.failOn.clear();
      await c.trashOne('/r/q1');
      expect(ops.trashed.last, '/r/q1');
      expect(c.groups, isEmpty);
    });
  });

  testWidgets('찾는 중에 진행·현재 파일·정지 단추와 찾은 묶음이 보이고, 파일마다 열기·휴지통 단추가 있다', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeScan();
    final ops = _Ops();
    final disk = _Disk();
    final c = DuplicateController(starter: fake.start, ops: ops);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DuplicatesPage(controller: c, disk: disk, pickFolder: (_) async => '/r')),
    ));
    expect(find.text('폴더 고르기'), findsOneWidget);
    await tester.tap(find.text('폴더 고르기'));
    await tester.pump();

    fake.progress(const DuplicateProgress(phase: DuplicatePhase.hashing, files: 4, done: 50, total: 100, current: '/r/sub/a.jpg'));
    fake.group(_group('h', 10, ['/r/a.jpg', '/r/sub/a.jpg']));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('/r/sub/a.jpg'), findsOneWidget); // 지금 비교 중인 파일
    expect(find.text('정지'), findsOneWidget);
    expect(find.text('a.jpg'), findsWidgets); // 끝나기 전에 이미 목록에 있다

    await tester.tap(find.byTooltip(Platform.isWindows ? '탐색기에서 열기' : 'Finder에서 보기').last);
    expect(disk.revealed, ['/r/sub/a.jpg']);

    await tester.tap(find.text('정지'));
    await tester.pump();
    expect(c.status, DuplicateStatus.cancelled);
    expect(find.text('정지'), findsNothing);
    expect(find.byType(GradientButton), findsWidgets);

    await tester.tap(find.byTooltip('휴지통으로 보내기').last);
    await tester.pump();
    expect(ops.trashed, ['/r/sub/a.jpg']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('묶음이 늘어도 이미 있는 카드는 다시 만들지 않고, 선택이 바뀌면 다시 만든다', (tester) async {
    final fake = _FakeScan();
    final c = DuplicateController(starter: fake.start, ops: _Ops());
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DuplicatesPage(controller: c, disk: _Disk())),
    ));
    c.scan('/r');
    await tester.pump();
    fake.group(_group('h1', 10, ['/r/one.jpg', '/r/two.jpg']));
    await tester.pump();
    Widget box() => tester.widget(find.byType(BroomCheckbox).first);
    final before = box();
    fake.group(_group('h2', 10, ['/r/three.jpg', '/r/four.jpg']));
    await tester.pump(DuplicateController.scanNotifyInterval);
    await tester.pump();
    expect(find.textContaining('2묶음'), findsOneWidget);
    expect(identical(box(), before), isTrue);

    c.toggle(c.groups.first, '/r/one.jpg', true);
    await tester.pump();
    expect((box() as BroomCheckbox).value, isTrue);
    c.cancel();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('경과 시간은 분:초, 한 시간부터는 시:분:초', () {
    expect(formatElapsed(const Duration(seconds: 7)), '0:07');
    expect(formatElapsed(const Duration(minutes: 12, seconds: 34)), '12:34');
    expect(formatElapsed(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
  });

  testWidgets('묶음이 나오기 전에는 단계와 목록이 나오는 때를 알리고, 진행 소식이 없어도 경과 시간이 흐른다', (tester) async {
    final fake = _FakeScan();
    final c = _TimedController(starter: fake.start, ops: _Ops());
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DuplicatesPage(controller: c, disk: _Disk())),
    ));
    c.scan('/r');
    await tester.pump();
    fake.progress(const DuplicateProgress(phase: DuplicatePhase.listing, files: 1200, current: '/r/a'));
    await tester.pump();
    expect(find.text('경과 0:00'), findsOneWidget);
    expect(find.textContaining('중복 목록은 2단계부터 나옵니다'), findsOneWidget);
    c.time = const Duration(seconds: 83);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('경과 1:23'), findsOneWidget);

    // 비교에 들어가면 1단계에서 정지할 때의 주의는 사라지고, 묶음이 나오면 안내 대신 목록이 보인다.
    fake.progress(const DuplicateProgress(phase: DuplicatePhase.hashing, files: 1200, done: 1, total: 100));
    await tester.pump(DuplicateController.scanNotifyInterval);
    await tester.pump();
    expect(find.textContaining('중복 목록은 2단계부터 나옵니다'), findsNothing);
    expect(find.text('2단계 · 내용 비교'), findsOneWidget);
    fake.group(_group('h', 10, ['/r/a.jpg', '/r/b.jpg']));
    await tester.pump(DuplicateController.scanNotifyInterval);
    await tester.pump();
    expect(find.text('2단계 · 내용 비교'), findsNothing);
    expect(find.text('b.jpg'), findsWidgets);
    c.cancel();
    await tester.pump();
    await tester.pump(); // 정지 알림은 앞 프레임 도중에 온다
    expect(find.textContaining('1:23 걸림'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('훑는 중에 정지하면 보여 줄 결과가 없다고 알린다', (tester) async {
    final fake = _FakeScan();
    final c = DuplicateController(starter: fake.start, ops: _Ops());
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DuplicatesPage(controller: c, disk: _Disk())),
    ));
    c.scan('/r');
    await tester.pump();
    c.cancel();
    await tester.pump();
    expect(find.text('중복 파일을 찾기 전에 멈춰서 보여 줄 결과가 없습니다.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('끌어다 놓은 것 중 첫 폴더를 고르고, 파일뿐이면 null', () {
    final dir = Directory.systemTemp.createTempSync('daylight_broom_drop_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/a.txt')..writeAsStringSync('x');
    final sub = Directory('${dir.path}/sub')..createSync();
    expect(firstDroppedFolder([file.path, sub.path]), sub.path);
    expect(firstDroppedFolder([file.path]), isNull);
    expect(firstDroppedFolder(const []), isNull);
  });

  testWidgets('놓기 영역이 기록 위에 있고, 폴더를 놓으면 바로 찾고, 기록은 따로 지운다', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('daylight_broom_drop_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/a.txt')..writeAsStringSync('x');

    final service = TidyService(engine: TidyEngine(), ruleStore: RuleStore(dir), historyStore: _MemoryHistory());
    await service.recordActivity(HistoryEntry(
        id: 'd1', time: DateTime(2026, 11, 30, 10, 53), ruleId: 'duplicates', ruleName: '/r', kind: HistoryKind.duplicates,
        fileName: '/r', sourcePath: '/r', bytes: 1000, count: 1));
    await service.recordActivity(HistoryEntry(
        id: 'j1', time: DateTime(2026, 11, 30, 10, 56), ruleId: 'junk', ruleName: 'junk', kind: HistoryKind.junk,
        fileName: 'junk', sourcePath: 'junk', bytes: 1000, count: 88));

    final roots = <String>[];
    final fake = _FakeScan();
    final c = DuplicateController(
      starter: (root, onProgress, onGroup) {
        roots.add(root);
        return fake.start(root, onProgress, onGroup);
      },
      ops: _Ops(),
    );
    final key = GlobalKey<DuplicatesPageState>();
    var picks = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: DuplicatesPage(key: key, controller: c, disk: _Disk(), service: service, pickFolder: (_) async {
          picks++;
          return null;
        }),
      ),
    ));

    final zone = find.text('폴더를 여기에 끌어다 놓으세요');
    final history = find.text('최근 정리한 중복 파일');
    expect(zone, findsOneWidget);
    expect(history, findsOneWidget);
    expect(tester.getTopLeft(zone).dy, lessThan(tester.getTopLeft(history).dy));
    expect(find.text('중복 파일 1개 정리'), findsOneWidget);
    expect(find.textContaining('정크'), findsNothing); // 정크 기록은 개요에만

    // 놓기 영역은 누름에 반응하지 않는다 (폴더 고르기는 머리의 단추로).
    await tester.tap(zone);
    await tester.pump();
    expect(picks, 0);

    // 파일만 놓으면 찾지 않고 알린다.
    key.currentState!.handleDrop([file.path]);
    await tester.pump();
    expect(roots, isEmpty);
    expect(find.text('폴더만 놓을 수 있습니다.'), findsOneWidget);

    // 폴더를 놓으면 바로 찾는다.
    key.currentState!.handleDrop([file.path, dir.path]);
    await tester.pump();
    expect(roots, [dir.path]);
    expect(c.scanning, isTrue);
    fake.done.complete(DuplicateScanResult(root: dir.path, groups: const [], scannedFiles: 1, unreadable: 0));
    await tester.pump();
    await tester.pump();

    // 기록 지우기는 중복 파일 기록만 지운다.
    await tester.tap(find.text('기록 지우기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '기록 지우기'));
    await tester.pumpAndSettle();
    expect(service.duplicateHistory, isEmpty);
    expect(service.cleanupHistory.single.id, 'j1');
    expect(find.text('최근 정리한 중복 파일'), findsNothing);
    expect(zone, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('체크박스를 키보드로 골라도 묶음마다 하나는 남는다', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _FakeScan();
    final c = DuplicateController(starter: fake.start, ops: _Ops());
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DuplicatesPage(controller: c, disk: _Disk(), pickFolder: (_) async => '/r')),
    ));
    await tester.tap(find.text('폴더 고르기'));
    await tester.pump();
    fake.group(_group('h', 10, ['/r/a.jpg', '/r/sub/a.jpg']));
    await tester.pump();
    final boxes = find.byType(BroomCheckbox);
    expect(tester.widgetList<BroomCheckbox>(boxes).map((b) => b.label).toSet().length, 2); // 이름이 같아도 구별된다

    Future<void> tabTo(Finder box) async {
      for (var i = 0; i < 40; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump(const Duration(milliseconds: 200));
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused != null && find.descendant(of: box, matching: find.byElementPredicate((e) => e == focused)).evaluate().isNotEmpty) return;
      }
      fail('Tab 으로 닿지 않는다: $box');
    }

    await tabTo(boxes.first);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.selected, {'/r/a.jpg'});

    // 남은 하나는 꺼져 있다: 한 바퀴를 다 돌아도 초점이 가지 않는다.
    expect(tester.widget<BroomCheckbox>(boxes.last).onChanged, isNull);
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(milliseconds: 200));
      final focused = FocusManager.instance.primaryFocus?.context;
      expect(find.descendant(of: boxes.last, matching: find.byElementPredicate((e) => e == focused)), findsNothing);
    }
    // 고른 것은 다시 뺄 수 있다.
    await tabTo(boxes.first);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.selected, isEmpty);
  });
}
