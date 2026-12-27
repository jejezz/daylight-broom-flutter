// From jejezz/application-release-templates common/ @ conventions-v1.
//
// 새 앱의 시작점. 규약이 요구하는 연결을 한곳에 모았다:
//   창 크기(window_manager) · 추가 라이선스 · 설정 로드 · 라이트/다크 ·
//   언어 해석 · macOS 앱 메뉴 About · 앱 바 [테마 | 언어 | 정보] · 빈 상태.
// 기존 앱에는 통째로 덮어쓰지 말고 필요한 부분만 옮긴다.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'about/about_dialog.dart';
import 'about/app_menu_bar.dart';
import 'about/extra_licenses.dart';
import 'app_identity.dart';
import 'l10n/app_localizations.dart';
import 'settings/app_settings.dart';
import 'theme/app_theme.dart';
import 'engine/history.dart';
import 'engine/tidy_engine.dart';
import 'engine/tidy_service.dart';
import 'rules/rule_store.dart';
import 'system/legacy_migration.dart';
import 'system/login_item.dart';
import 'tray/tray_controller.dart';
import 'ui/home_screen.dart';
import 'ui/shell.dart';
import 'update/update_scope.dart';
import 'update/update_service.dart';
import 'window/title_bar_style.dart';
import 'window/window_placement.dart';

final bool _isDesktop = Platform.isMacOS || Platform.isWindows || Platform.isLinux;

/// 앱을 바로 끝내는 길 ([TrayController.quit]). 트레이가 만들어질 때 채운다.
Future<void> Function()? _quitNow;

Future<void> main(List<String> args) async {
  // 로그인으로 실행됐으면 창 없이 트레이에서만 시작한다.
  final background = args.contains(backgroundFlag);
  WidgetsFlutterBinding.ensureInitialized();
  registerExtraLicenses();
  // Stevedore에서 이름이 바뀐 앱: 옛 규칙·기록·설정·로그인 항목을 처음 한 번 옮긴다.
  final migration = LegacyMigration();
  await migration.migrateFiles(Directory(RuleStore.appSupportPath()));
  await migration.migratePreferences(await SharedPreferences.getInstance());
  // 옛 로그인 항목은 지우기만 한다. 새 항목은 기본 꺼짐이라, 사용자가 설정에서 켤 때만 등록한다.
  await migration.removeLegacyLoginItem();
  final settings = await AppSettings.load();

  final loginItem = LoginItemController(_isDesktop ? LoginItemBackend.forPlatform() : null, refreshOnInit: !kDebugMode);
  await loginItem.init();
  // 상주가 꺼져 있으면 트레이 아이콘이 없으므로, --background 로 불렸어도 창을 띄운다 (안 보이는 앱이 되지 않게).
  final resident = !loginItem.supported || loginItem.enabled;

  Future<void> Function()? showWindow;
  if (_isDesktop) {
    await windowManager.ensureInitialized();
    showWindow = await _prepareWindow(background: background && resident);
  }

  // 데스크톱이 아니거나 UPDATE_SERVER 가 비어 있으면 null — 업데이트 확인 없음.
  // 업데이트 설치를 위해 끝낼 때도 트레이의 빠른 종료를 쓴다 (엔진이 스스로 내려가면 Windows 에서 10초 넘게 걸린다).
  final updates = await UpdateService.create(quitApp: () async => (_quitNow ?? () async => exit(0))());
  final service = await _startService(settings);
  // UpdateScope 는 MaterialApp 위 — 정보 창이 이것을 읽어 "업데이트 확인" 단추를 붙인다.
  runApp(UpdateScope(
    service: updates,
    child: App(settings: settings, service: service, loginItem: loginItem, updates: updates),
  ));

  if (showWindow != null) {
    final show = showWindow;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(show()));
  }
}

/// 다음 프레임이 그려질 때까지 기다린다.
Future<void> _nextFrame() {
  final completer = Completer<void>();
  WidgetsBinding.instance.addPostFrameCallback((_) => completer.complete());
  WidgetsBinding.instance.scheduleFrame();
  return completer.future;
}

/// ui-ux.md §5: 최소 크기는 960×600 이하 (1366×768 노트북).
/// 시작 위치는 WindowPlacement — 모니터마다 배율이 다른 Windows 듀얼
/// 모니터에서 center: true/저장 좌표 복원이 창을 화면 밖에 놓는다.
/// 배치가 끝나고 첫 프레임이 그려진 뒤에 show() 를 불러야 깜빡이지 않는다 (§5).
Future<Future<void> Function()> _prepareWindow({required bool background}) async {
  const windowSize = Size(960, 640);
  WindowPlacement? placement;
  if (WindowPlacement.enabled) {
    placement = WindowPlacement(await SharedPreferences.getInstance(), defaultSize: windowSize);
  }
  final options = WindowOptions(
    size: windowSize,
    minimumSize: const Size(800, 560),
    center: placement == null,
    title: AppIdentity.displayName,
  );
  final placed = Completer<void>();
  await windowManager.waitUntilReadyToShow(options, () async {
    // 백그라운드 시작이어도 위치는 잡아 둔다(center: true가 하던 일) — 나중에
    // 트레이에서 열 때 같은 자리에 뜬다.
    await placement?.placeInitially();
    placed.complete();
  });
  return () async {
    await placed.future;
    placement?.attach();
    if (background) return;
    await _nextFrame();
    await windowManager.show();
    await windowManager.focus();
  };
}

/// 저장된 규칙으로 감시를 시작한다. 규칙이 없으면 감시할 폴더도 없다.
Future<TidyService> _startService(AppSettings settings) async {
  final engine = TidyEngine(removeEmptyFolders: settings.removeEmptyFolders);
  settings.addListener(() => engine.removeEmptyFolders = settings.removeEmptyFolders);
  final service = TidyService(
    engine: engine,
    ruleStore: RuleStore.standard(),
    historyStore: HistoryStore.standard(),
  );
  await service.init();
  return service;
}

class App extends StatefulWidget {
  const App({super.key, required this.settings, required this.service, required this.loginItem, this.updates});

  final AppSettings settings;
  final TidyService service;
  final LoginItemController loginItem;

  /// 시작할 때 새 버전을 확인한다. null 이면 업데이트 확인을 쓰지 않는다.
  final UpdateService? updates;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _homeKey = GlobalKey<HomeScreenState>();
  TrayController? _tray;

  @override
  void initState() {
    super.initState();
    if (_isDesktop) {
      _tray = TrayController(
        settings: widget.settings,
        loginItem: widget.loginItem,
        onAbout: () async => _showAbout(),
        onTidyNow: () async => _homeKey.currentState?.tidyNow(),
        // 끝내기 전에 폴더 감시와 타이머를 멈춘다.
        onBeforeExit: () => widget.service.engine.dispose(),
      );
      _tray!.init();
      _quitNow = _tray!.quit;
    }
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_syncTitleBar);
    _syncTitleBar();
    widget.updates?.startAutomaticCheck(_navigatorKey);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_syncTitleBar);
    _tray?.dispose();
    widget.service.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _syncTitleBar();

  /// 제목 표시줄의 밝기(theming.md §4)와 색(title-bar.md)을 앱 테마에 맞춘다.
  void _syncTitleBar() {
    if (!_isDesktop || Platform.isLinux) return;
    final brightness = switch (widget.settings.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    unawaited(windowManager.setBrightness(brightness));
    final palette = widget.settings.accentPalette;
    unawaited(applyTitleBarStyle(
      brightness == Brightness.dark ? AppTheme.dark(palette: palette) : AppTheme.light(palette: palette),
    ));
  }

  void _showAbout() {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    final l10n = AppLocalizations.of(context);
    showAppAboutDialog(context, tagline: l10n.aboutTagline, description: l10n.aboutDescription);
  }

  void _checkForUpdates() {
    final context = _navigatorKey.currentContext;
    if (context != null) widget.updates?.checkManually(context);
  }

  @override
  Widget build(BuildContext context) {
    return AppSettingsScope(
      settings: widget.settings,
      child: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => MaterialApp(
          navigatorKey: _navigatorKey,
          title: AppIdentity.displayName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(dense: _isDesktop, palette: widget.settings.accentPalette),
          darkTheme: AppTheme.dark(dense: _isDesktop, palette: widget.settings.accentPalette),
          themeMode: widget.settings.themeMode,
          locale: widget.settings.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: AppSettings.resolveLocale,
          builder: (context, child) {
            // 설정의 글자 크기 배율을 OS 배율 위에 곱한다.
            final media = MediaQuery.of(context);
            final scale = media.textScaler.scale(1) * widget.settings.textScale;
            return MediaQuery(
              data: media.copyWith(textScaler: TextScaler.linear(scale)),
              child: AppMenuBar(
                onAbout: _showAbout,
                onCheckForUpdates: widget.updates == null ? null : _checkForUpdates,
                child: child!,
              ),
            );
          },
          home: BroomShell(homeKey: _homeKey, onAbout: _showAbout, service: widget.service, loginItem: widget.loginItem),
        ),
      ),
    );
  }
}
