// 사용자 매뉴얼(docs/manual)에 넣을 한국어 화면을 만든다. README 스크린샷(tool/screenshots)처럼 실제 창을
// 캡처하지 않고 위젯 테스트로 가짜 데이터를 그리므로 사용자의 실제 폴더·앱 이름이 이미지에 들어가지 않는다.
//
//   HOME="$PWD/build/manual_home" flutter test tool/manual/capture_test.dart
//
// HOME 을 build/manual_home 으로 바꿔야 한다: 자동 정리 미리보기·추천 규칙은 `~/Downloads`를 실제로 읽으므로,
// 가짜 홈에 만든 견본 파일만 보이게 한다. HOME 이 manual_home 이 아니면 실행을 거부한다(진짜 Downloads 보호).
//
// 결과: docs/manual/images/*.png (한국어 UI, 기본 창 960×640 의 2배 해상도. 대화상자 그림은 그 둘레만 잘라 낸다).

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:daylight_broom/cleaner/disk_info.dart';
import 'package:daylight_broom/cleaner/folder_sizer.dart';
import 'package:daylight_broom/cleaner/junk_controller.dart';
import 'package:daylight_broom/cleaner/scan_target.dart';
import 'package:daylight_broom/cleaner/scanner.dart';
import 'package:daylight_broom/diskusage/usage_cache.dart';
import 'package:daylight_broom/diskusage/usage_controller.dart';
import 'package:daylight_broom/diskusage/usage_model.dart';
import 'package:daylight_broom/duplicates/duplicate_controller.dart';
import 'package:daylight_broom/duplicates/duplicate_scanner.dart';
import 'package:daylight_broom/engine/history.dart';
import 'package:daylight_broom/engine/tidy_engine.dart';
import 'package:daylight_broom/engine/tidy_service.dart';
import 'package:daylight_broom/l10n/app_localizations.dart';
import 'package:daylight_broom/rules/rule.dart';
import 'package:daylight_broom/rules/rule_store.dart';
import 'package:daylight_broom/settings/app_settings.dart';
import 'package:daylight_broom/settings/settings_dialog.dart';
import 'package:daylight_broom/system/login_item.dart';
import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/home_screen.dart';
import 'package:daylight_broom/ui/junk_page.dart';
import 'package:daylight_broom/ui/preview_dialog.dart';
import 'package:daylight_broom/ui/presets_dialog.dart';
import 'package:daylight_broom/ui/rule_editor.dart';
import 'package:daylight_broom/ui/shell.dart';
import 'package:daylight_broom/uninstaller/app_scanner.dart';
import 'package:daylight_broom/uninstaller/app_trasher.dart';
import 'package:daylight_broom/uninstaller/apps_controller.dart';
import 'package:daylight_broom/uninstaller/installed_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _gb = 1000000000, _mb = 1000000;

/// 폴더 이름(마지막 경로 조각)으로 크기를 정해 준다.
class _FixedSizer implements FolderSizer {
  _FixedSizer(this.sizes);

  final Map<String, int> sizes;

  @override
  Future<SizeResult> measure(List<String> paths) async =>
      SizeResult({for (final p in paths) p: sizes[p.split(RegExp(r'[\\/]')).last] ?? 0});
}

class _SampleDisk extends DiskInfo {
  @override
  Future<List<DiskVolume>> volumes() async => [
        const DiskVolume(name: 'C:', path: r'C:\', isSystem: true, total: 512000000000, free: 141000000000),
        const DiskVolume(name: 'D: Data', path: r'D:\', isSystem: false, total: 1000000000000, free: 612000000000),
      ];

  @override
  Future<bool?> hasFullDiskAccess() async => null;
}

class _OnLogin implements LoginItemBackend {
  bool on = true;
  @override
  Future<bool> isEnabled() async => on;
  @override
  Future<void> setEnabled(bool enabled) async => on = enabled;
  @override
  Future<void> refresh() async {}
}

class _NoTrash implements AppTrasher {
  @override
  Future<Map<String, String>> trash(List<String> paths) async => {};
}

/// 앱 제거 화면용 견본 앱 (macOS 경로).
class _SampleApps extends AppScanner {
  _SampleApps() : super(appDirsOverride: const []);

  static const _apps = [
    InstalledApp(path: '/Applications/Figma.app', bytes: 512 * _mb, bundleId: 'com.figma.Desktop', displayName: 'Figma', version: '124.3'),
    InstalledApp(path: '/Applications/Notion.app', bytes: 388 * _mb, bundleId: 'notion.id', displayName: 'Notion', version: '4.2.1'),
    InstalledApp(path: '/Applications/Slack.app', bytes: 421 * _mb, bundleId: 'com.tinyspeck.slackmacgap', displayName: 'Slack', version: '4.41.0'),
    InstalledApp(path: '/Applications/Spotify.app', bytes: 296 * _mb, bundleId: 'com.spotify.client', displayName: 'Spotify', version: '1.2.50'),
    InstalledApp(path: '/Applications/VLC.app', bytes: 142 * _mb, bundleId: 'org.videolan.vlc', displayName: 'VLC', version: '3.0.21'),
    InstalledApp(path: '/Applications/Zoom.app', bytes: 268 * _mb, bundleId: 'us.zoom.xos', displayName: 'zoom.us', version: '6.2.5'),
  ];

  @override
  Future<List<InstalledApp>> listApps() async => _apps;

  @override
  Future<List<Leftover>> findLeftovers(InstalledApp app) async {
    final h = Platform.environment['HOME']!;
    return [
      Leftover(path: '$h/Library/Caches/com.spotify.client', bytes: 1240 * _mb, match: LeftoverMatch.bundleId),
      Leftover(path: '$h/Library/Application Support/Spotify', bytes: 612 * _mb, match: LeftoverMatch.name),
      Leftover(path: '$h/Library/Preferences/com.spotify.client.plist', bytes: 12000, match: LeftoverMatch.bundleId),
      Leftover(path: '$h/Library/Saved Application State/com.spotify.client.savedState', bytes: 48000, match: LeftoverMatch.bundleId),
      Leftover(path: '$h/Library/HTTPStorages/com.spotify.client', bytes: 2100000, match: LeftoverMatch.bundleId),
    ];
  }
}

/// 디스크 분석: 지난 분석 결과를 불러온 것처럼 견본을 돌려준다.
class _SampleUsage extends UsageCache {
  _SampleUsage() : super(Directory.systemTemp);

  @override
  Future<DiskUsage?> load(String root) async {
    if (root != r'C:\') return null;
    const u = r'C:\Users\me';
    return DiskUsage(
      root: root,
      separator: r'\',
      scannedAt: DateTime.now().subtract(const Duration(hours: 2)),
      fileCounts: [182400, 9120, 3210, 412, 498300],
      dirs: [
        {r'C:\Program Files\Adobe': 18 * _gb, r'C:\Program Files\Microsoft Office': 4 * _gb, r'C:\Program Files (x86)\Steam': 42 * _gb, r'C:\Program Files\JetBrains': 6 * _gb},
        {'$u\\Documents': 9 * _gb, '$u\\Documents\\Work': 3 * _gb, '$u\\Downloads': 2 * _gb},
        {'$u\\Music': 14 * _gb, '$u\\Music\\Podcasts': 3 * _gb},
        {'$u\\Videos': 21 * _gb, '$u\\Videos\\Family': 34 * _gb, '$u\\Videos\\Screen recordings': 8 * _gb, '$u\\Downloads': 5 * _gb,
         r'C:\OBS Recordings': 12 * _gb, r'C:\Games\Cutscenes': 7 * _gb},
        {r'C:\Windows': 32 * _gb, '$u\\AppData': 46 * _gb, '$u\\Pictures': 19 * _gb, r'C:\ProgramData': 12 * _gb},
      ],
      topFiles: [
        const [],
        const [],
        const [],
        [
          UsageFile('$u\\Videos\\Family\\2026-summer-trip.mp4', (8.4 * _gb).round()),
          UsageFile('$u\\Videos\\Family\\wedding-full.mov', (6.1 * _gb).round()),
          UsageFile('$u\\Downloads\\lecture-week3.mkv', (3.2 * _gb).round()),
          UsageFile('$u\\Videos\\Screen recordings\\demo-final.mp4', (1.9 * _gb).round()),
        ],
        const [],
      ],
      unreadable: 0,
    );
  }

  @override
  Future<void> save(DiskUsage usage) async {}
}

/// 중복 파일: 찾기를 흉내 낸다 (묶음을 바로 돌려준다).
Future<DuplicateScanHandle> _sampleDuplicates(
    String root, void Function(DuplicateProgress) onProgress, void Function(DuplicateGroup) onGroup) async {
  final d = DateTime(2026, 3, 2);
  DuplicateFile f(String path, int bytes, int days) => DuplicateFile(path: '$root\\$path', bytes: bytes, modified: d.add(Duration(days: days)));
  final groups = [
    DuplicateGroup(hash: 'a', bytes: 1840 * _mb, files: [
      f('ubuntu-24.04-desktop-amd64.iso', 1840 * _mb, 0),
      f('ubuntu-24.04-desktop-amd64 (1).iso', 1840 * _mb, 40),
    ]),
    DuplicateGroup(hash: 'b', bytes: 64 * _mb, files: [
      f('IMG_2041.MOV', 64 * _mb, 3),
      f(r'사진 정리\IMG_2041.MOV', 64 * _mb, 90),
      f(r'사진 정리\백업\IMG_2041 복사본.MOV', 64 * _mb, 120),
    ]),
    DuplicateGroup(hash: 'c', bytes: 12 * _mb, files: [
      f('2026 사업계획서_최종.pdf', 12 * _mb, 10),
      f('2026 사업계획서_최종(2).pdf', 12 * _mb, 11),
    ]),
  ];
  for (final g in groups) {
    onGroup(g);
  }
  return DuplicateScanHandle(
    Future.value(DuplicateScanResult(root: root, groups: groups, scannedFiles: 2318, unreadable: 0)),
    onCancel: () {},
  );
}

Future<ui.Image> _crop(ui.Image source, Rect area) async {
  final src = area.intersect(Offset.zero & Size(source.width.toDouble(), source.height.toDouble()));
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(source, src, Offset.zero & src.size, Paint());
  return recorder.endRecording().toImage(src.width.round(), src.height.round());
}

Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  Future<ByteData> bytes(String path) async => ByteData.view((await File(path).readAsBytes()).buffer);
  final app = FontLoader('SeoulNamsan');
  for (final f in ['regular', 'bold', 'extra_bold']) {
    app.addFont(bytes('assets/fonts/seoul_namsan_$f.ttf'));
  }
  await app.load();
  await (FontLoader('MaterialIcons')..addFont(bytes('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  final home = Platform.environment['HOME'] ?? '';
  if (!home.replaceAll(r'\', '/').endsWith('build/manual_home')) {
    throw StateError('HOME 을 build/manual_home 으로 두고 실행하세요 (지금: $home)');
  }

  late Directory root;
  late TidyService service;
  late JunkController junk;
  late AppSettings settings;

  setUp(() async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();

    // 가짜 홈의 Downloads: 자동 정리 미리보기와 추천 규칙이 실제로 읽는다.
    final downloads = Directory('$home/Downloads');
    if (downloads.existsSync()) downloads.deleteSync(recursive: true);
    downloads.createSync(recursive: true);
    final old = DateTime.now().subtract(const Duration(days: 2));
    final ancient = DateTime.now().subtract(const Duration(days: 45));
    for (final (name, size, time) in [
      ('견적서_11월.pdf', 220000, old),
      ('회의록_1124.docx', 48000, old),
      ('매출_2026Q3.xlsx', 96000, old),
      ('screenshot-1128.png', 840000, old),
      ('IMG_3021.heic', 2100000, old),
      ('profile.jpg', 360000, old),
      ('setup-tool-2.4.exe', 4200000, old),
      ('VSCodeUserSetup-x64.exe', 9800000, old),
      ('old-project.zip', 5400000, ancient),
      ('logs-2026-10.tar.gz', 1200000, ancient),
      ('Chrome 설치 파일.crdownload', 3000000, DateTime.now()),
    ]) {
      final f = File('${downloads.path}/$name')..writeAsBytesSync(Uint8List(size));
      f.setLastModifiedSync(time);
    }

    root = Directory.systemTemp.createTempSync('daylight_broom_manual_');
    for (final d in [
      r'temp\msedge_installer', r'temp\NVIDIA Corporation', r'temp\vscode-update', r'local\Microsoft\Windows\INetCache',
      r'local\CrashDumps', r'local\Google\Chrome\User Data\Default\Cache', r'local\Microsoft\Edge\User Data\Default\Cache',
      r'.gradle\caches', r'local\npm-cache', r'.nuget\packages', r'local\Pub\Cache',
    ]) {
      Directory('${root.path}\\$d').createSync(recursive: true);
    }
    final sizer = _FixedSizer({
      'msedge_installer': 640 * _mb, 'NVIDIA Corporation': 1180 * _mb, 'vscode-update': 310 * _mb,
      'INetCache': 420 * _mb, 'CrashDumps': 260 * _mb, 'Cache': 880 * _mb,
      'caches': 3600 * _mb, 'npm-cache': 910 * _mb, 'packages': 1450 * _mb,
    });
    ScanTarget t(String id, TargetGroup g, Safety s, String dir, {bool children = false}) =>
        ScanTarget(id: id, group: g, safety: s, paths: {CleanerPlatform.windows: [dir]}, listChildren: children);
    junk = JunkController(
      scanner: JunkScanner(
        platform: CleanerPlatform.windows,
        env: {'USERPROFILE': root.path, 'TEMP': '${root.path}\\temp', 'LOCALAPPDATA': '${root.path}\\local'},
        sizer: sizer,
        targetsOverride: [
          t('win_temp', TargetGroup.system, Safety.rebuild, '%TEMP%', children: true),
          t('win_inet_cache', TargetGroup.system, Safety.safe, r'%LOCALAPPDATA%\Microsoft\Windows\INetCache'),
          t('win_crash_dumps', TargetGroup.system, Safety.safe, r'%LOCALAPPDATA%\CrashDumps'),
          t('browser_chrome', TargetGroup.browser, Safety.rebuild, r'%LOCALAPPDATA%\Google\Chrome\User Data\Default\Cache'),
          t('browser_edge', TargetGroup.browser, Safety.rebuild, r'%LOCALAPPDATA%\Microsoft\Edge\User Data\Default\Cache'),
          t('gradle', TargetGroup.developer, Safety.rebuild, r'~\.gradle\caches'),
          t('npm', TargetGroup.developer, Safety.rebuild, r'%LOCALAPPDATA%\npm-cache'),
          t('nuget', TargetGroup.developer, Safety.rebuild, r'~\.nuget\packages'),
        ],
      ),
    );

    final support = Directory('${root.path}\\DaylightBroom');
    service = TidyService(engine: TidyEngine(), ruleStore: RuleStore(support), historyStore: HistoryStore(support));
    await service.init();
    await service.engine.stop();
    Rule rule(String id, String name, List<String> ext, RuleAction action, {int? days}) => Rule(
          id: id,
          name: name,
          watchedFolder: '~/Downloads',
          condition: RuleCondition(extensions: ext, olderThanDays: days),
          action: action,
        );
    await service.saveRule(rule('1', '문서', ['pdf', 'docx', 'xlsx', 'hwp'], const MoveAction('~/Documents/Downloads')));
    await service.saveRule(rule('2', '이미지', ['png', 'jpg', 'heic'], const MoveAction('~/Pictures/Downloads')));
    await service.saveRule(rule('3', '설치 파일', ['exe', 'msi'], const MoveAction('~/Documents/Installers')));
    await service.saveRule(rule('4', '오래된 압축 파일', ['zip', 'tar.gz'], const TrashAction(), days: 30));

    final now = DateTime.now();
    const u = r'C:\Users\me';
    HistoryEntry moved(String file, String rule, String dest, int minutesAgo) => HistoryEntry(
          id: 'm$minutesAgo',
          time: now.subtract(Duration(minutes: minutesAgo)),
          ruleId: '1',
          ruleName: rule,
          kind: HistoryKind.move,
          fileName: file,
          sourcePath: '$u\\Downloads\\$file',
          resultPath: '$dest\\$file',
        );
    await service.recordActivity(moved('청구서_10월.pdf', '문서', '$u\\Documents\\Downloads', 180));
    await service.recordActivity(moved('banner-draft.png', '이미지', '$u\\Pictures\\Downloads', 95));
    await service.recordActivity(HistoryEntry(
      id: 'd1',
      time: now.subtract(const Duration(minutes: 40)),
      ruleId: 'duplicates',
      ruleName: 'duplicates',
      kind: HistoryKind.duplicates,
      fileName: 'Downloads',
      sourcePath: '$u\\Downloads',
      bytes: 1840 * _mb,
      count: 1,
    ));
    await service.recordActivity(HistoryEntry(
      id: 'j1',
      time: now.subtract(const Duration(minutes: 8)),
      ruleId: 'junk',
      ruleName: 'junk',
      kind: HistoryKind.junk,
      fileName: 'Temp',
      sourcePath: '$u\\AppData\\Local\\Temp',
      bytes: 4200 * _mb,
      count: 9,
    ));
  });
  tearDown(() async {
    junk.dispose();
    await service.engine.dispose();
    root.deleteSync(recursive: true);
  });

  /// 앱을 그리고, [act]로 화면을 옮긴 뒤 docs/manual/images/[name].png 로 저장한다.
  void shot(String name, Future<void> Function(WidgetTester tester, BuildContext Function() ctx) act,
      {ThemeMode mode = ThemeMode.light, bool withApps = false, bool scanJunk = true, double height = 640, bool dialogOnly = false}) {
    testWidgets(name, (tester) async {
      await tester.runAsync(_loadFonts);
      tester.view.physicalSize = Size(1920, height * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final homeKey = GlobalKey<HomeScreenState>();
      final disk = DiskController(_SampleDisk());
      final apps = withApps ? AppsController(scanner: _SampleApps(), trasher: _NoTrash()) : null;
      final usage = UsageController(cache: _SampleUsage());
      final dups = DuplicateController(starter: _sampleDuplicates);
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: AppSettingsScope(
          settings: settings,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            locale: const Locale('ko'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BroomShell(
              onAbout: () {},
              service: service,
              homeKey: homeKey,
              loginItem: LoginItemController(_OnLogin(), refreshOnInit: false),
              junk: junk,
              disk: disk,
              apps: apps,
              usage: usage,
              duplicates: dups,
            ),
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      if (scanJunk) {
        await tester.runAsync(junk.scan);
        await tester.pump();
      }
      BuildContext ctx() => tester.element(find.byType(HomeScreen, skipOffstage: false));
      // ctx 는 값이 아니라 부를 때마다 context 를 새로 찾는 함수라 async 간격을 넘겨도 낡지 않는다.
      // ignore: use_build_context_synchronously
      await act(tester, ctx);
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        var image = await boundary.toImage(pixelRatio: 2); // PDF 에서 글자가 또렷하도록 2배
        if (dialogOnly) {
          // 대화상자와 그 둘레 조금만 남긴다 (설명서에서 글자가 읽히게).
          final panel = find.descendant(of: find.byType(Dialog), matching: find.byType(Material)).first;
          final area = tester.getRect(panel).inflate(20);
          image = await _crop(image, Rect.fromLTRB(area.left * 2, area.top * 2, area.right * 2, area.bottom * 2));
        }
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('docs/manual/images/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
      apps?.dispose();
      usage.dispose();
      dups.dispose();
      disk.dispose();
    });
  }

  Future<void> nav(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).first);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  shot('overview', (t, ctx) async {});
  shot('overview-before-scan', (t, ctx) async {}, scanJunk: false);
  shot('overview-dark', (t, ctx) async {}, mode: ThemeMode.dark);
  shot('tidy', (t, ctx) async => nav(t, '자동 정리'));
  shot('tidy-presets', (t, ctx) async {
    await nav(t, '자동 정리');
    showPresetsDialog(ctx(), service);
    await settle(t);
  }, height: 760, dialogOnly: true); // 960×640 에서는 이 창이 66px 넘친다 (앱 버그)
  shot('tidy-rule-editor', (t, ctx) async {
    await nav(t, '자동 정리');
    showRuleEditor(ctx(), service, rule: service.rules.last);
    await settle(t);
  }, height: 860, dialogOnly: true);
  shot('tidy-preview', (t, ctx) async {
    await nav(t, '자동 정리');
    showTidyPreview(ctx(), service);
    await settle(t);
  }, dialogOnly: true);
  shot('junk', (t, ctx) async => nav(t, '정크 정리'));
  shot('junk-confirm', (t, ctx) async {
    await nav(t, '정크 정리');
    showJunkConfirm(ctx(), controller: junk);
    await settle(t);
  }, dialogOnly: true);
  shot('apps', (t, ctx) async {
    await nav(t, '앱 제거');
    await settle(t);
    await t.tap(find.text('Spotify').first);
    await settle(t);
  }, withApps: true);
  shot('duplicates', (t, ctx) async {
    await nav(t, '중복 파일');
    final dups = t.widget<BroomShell>(find.byType(BroomShell)).duplicates!;
    await t.runAsync(() => dups.scan(r'C:\Users\me\Downloads'));
    await t.pump();
    await t.tap(find.text('가장 오래된 것만 남기고 선택').first);
    await t.pump();
  });
  shot('storage', (t, ctx) async {
    await nav(t, '디스크 분석');
    await settle(t);
  });
  shot('storage-category', (t, ctx) async {
    await nav(t, '디스크 분석');
    await settle(t);
    await t.tap(find.text('비디오').first);
    await settle(t);
  });
  shot('settings-appearance', (t, ctx) async {
    showSettingsDialog(ctx(), loginItem: LoginItemController(_OnLogin(), refreshOnInit: false));
    await settle(t);
  }, height: 900, dialogOnly: true);
  shot('settings-cleanup', (t, ctx) async {
    final login = LoginItemController(_OnLogin(), refreshOnInit: false);
    await t.runAsync(login.init);
    showSettingsDialog(ctx(), initial: SettingsSection.cleanup, loginItem: login);
    await settle(t);
  }, dialogOnly: true);
}
