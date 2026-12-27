import 'dart:io';

import 'package:daylight_broom/cleaner/disk_info.dart';
import 'package:daylight_broom/engine/history.dart';
import 'package:daylight_broom/engine/tidy_engine.dart';
import 'package:daylight_broom/engine/tidy_service.dart';
import 'package:daylight_broom/l10n/app_localizations.dart';
import 'package:daylight_broom/rules/rule.dart';
import 'package:daylight_broom/rules/rule_store.dart';
import 'package:daylight_broom/settings/app_settings.dart';
import 'package:daylight_broom/system/login_item.dart';
import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/theme/broom_style.dart';
import 'package:daylight_broom/ui/broom/buttons.dart';
import 'package:daylight_broom/ui/broom/nav_rail.dart';
import 'package:daylight_broom/ui/shell.dart';
import 'package:daylight_broom/window/title_bar_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  late TidyService service;
  late AppSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
    root = Directory.systemTemp.createTempSync('daylight_broom_shell_');
    final support = Directory('${root.path}/DaylightBroom');
    service = TidyService(engine: TidyEngine(), ruleStore: RuleStore(support), historyStore: HistoryStore(support));
    await service.init();
    await service.engine.stop();
    await service.saveRule(Rule(
      id: 'r1',
      name: '이미지',
      watchedFolder: '${root.path}/in',
      condition: const RuleCondition(extensions: ['png']),
      action: const TrashAction(),
    ));
  });
  tearDown(() async {
    await service.engine.dispose();
    root.deleteSync(recursive: true);
  });

  Widget host({required ThemeMode mode, required VoidCallback onAbout}) => AppSettingsScope(
        settings: settings,
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BroomShell(
            onAbout: onAbout,
            service: service,
            loginItem: LoginItemController(null),
            // 실제 디스크는 읽지 않는다: Windows 는 PowerShell 을 띄워 위젯 테스트에 타이머가 남는다.
            disk: DiskController(DiskInfo(isMac: false, isWindows: false)),
          ),
        ),
      );

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('레일과 자동 정리 화면이 ${mode.name} 테마에서 그려진다', (tester) async {
      tester.view.physicalSize = const Size(960, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var about = 0;
      await tester.pumpWidget(host(mode: mode, onAbout: () => about++));
      await tester.pump();

      expect(find.text('개요'), findsOneWidget); // 첫 페이지
      await tester.tap(find.text('자동 정리').first); // 레일 항목
      await tester.pump();
      expect(find.byType(GradientButton).hitTestable(), findsOneWidget); // 지금 정리
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('정보'));
      expect(about, 1);

      // 앱 바는 창 전체 폭의 불투명한 단색이고 OS 제목 표시줄과 색이 같다 (title-bar.md). 레일은 바로 아래에서 시작한다.
      final bar = tester.getRect(find.byType(AppBar));
      expect((bar.topLeft, bar.width), (Offset.zero, 960));
      expect(tester.getRect(find.byType(NavRail)).top, bar.bottom);
      final material = tester.widget<Material>(find.descendant(of: find.byType(AppBar), matching: find.byType(Material)).first);
      expect(material.color!.a, 1);
      expect(material.color, titleBarColorsFor(Theme.of(tester.element(find.byType(BroomShell)))).caption);

      final style = Theme.of(tester.element(find.byType(BroomShell))).extension<BroomStyle>()!;
      expect(style.glowScale, mode == ThemeMode.dark ? 1 : lessThan(1));
    });
  }

  test('BroomStyle.lerp는 양 끝에서 각 테마 값과 같다', () {
    expect(BroomStyle.dark.lerp(BroomStyle.light, 0).glowScale, BroomStyle.dark.glowScale);
    expect(BroomStyle.dark.lerp(BroomStyle.light, 1).border, BroomStyle.light.border);
  });
}
