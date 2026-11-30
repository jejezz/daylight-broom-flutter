import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:daylight_broom/engine/history.dart';
import 'package:daylight_broom/engine/tidy_engine.dart';
import 'package:daylight_broom/engine/tidy_service.dart';
import 'package:daylight_broom/l10n/app_localizations.dart';
import 'package:daylight_broom/rules/presets.dart';
import 'package:daylight_broom/rules/rule_store.dart';
import 'package:daylight_broom/settings/app_settings.dart';
import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/presets_dialog.dart';

void main() {
  late Directory root;
  late TidyService service;

  // 실제 글꼴이어야 높이가 앱과 같다.
  setUpAll(() async {
    final font = FontLoader('SeoulNamsan');
    for (final weight in ['regular', 'bold', 'extra_bold']) {
      final bytes = File('assets/fonts/seoul_namsan_$weight.ttf').readAsBytesSync();
      font.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await font.load();
  });

  setUp(() {
    root = Directory.systemTemp.createTempSync('daylight_broom_presets_');
    final support = Directory('${root.path}/DaylightBroom');
    service = TidyService(
      engine: TidyEngine(env: {'HOME': root.path}),
      ruleStore: RuleStore(support),
      historyStore: HistoryStore(support),
    );
  });
  tearDown(() async {
    await service.engine.dispose();
    root.deleteSync(recursive: true);
  });

  // lib/main.dart 의 기본 창 크기와 최소 창 크기.
  for (final size in const [Size(960, 640), Size(800, 560)]) {
    for (final scale in const [1.0, AppSettings.maxTextScale]) {
      for (final locale in AppLocalizations.supportedLocales) {
        testWidgets(
          '추천 규칙 창은 ${size.width.toInt()}×${size.height.toInt()}, 글자 $scale배($locale)에서 넘치지 않는다',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final l10n = lookupAppLocalizations(locale);

            await tester.pumpWidget(MaterialApp(
              theme: AppTheme.light(dense: true),
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showPresetsDialog(context, service),
                    child: const Text('open'),
                  ),
                ),
              ),
            ));
            await tester.tap(find.text('open'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // 제목과 단추는 처음부터 보인다.
            final title = find.text(l10n.presetsTitle);
            final cancel = find.widgetWithText(TextButton, l10n.commonCancel);
            final add = find.byType(FilledButton);
            expect(title.hitTestable(), findsOneWidget);
            expect(cancel.hitTestable(), findsOneWidget);
            expect(add.hitTestable(), findsOneWidget);
            final titleAt = tester.getRect(title);
            final addAt = tester.getRect(add);

            // 마지막 항목까지 스크롤해서 고를 수 있고, 그동안 제목과 단추는 제자리다.
            final last = find.widgetWithText(CheckboxListTile, presetLabel(l10n, RulePreset.values.last));
            await tester.ensureVisible(last);
            await tester.pumpAndSettle();
            expect(tester.widget<CheckboxListTile>(last).value, isTrue);
            await tester.tap(last);
            await tester.pumpAndSettle();
            expect(tester.widget<CheckboxListTile>(last).value, isFalse);
            expect(tester.getRect(title), titleAt);
            expect(tester.getRect(add), addAt);
            expect(tester.takeException(), isNull);
          },
          variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows}),
        );
      }
    }
  }
}
