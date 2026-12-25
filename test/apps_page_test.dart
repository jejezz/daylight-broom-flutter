import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:daylight_broom/cleaner/disk_info.dart';
import 'package:daylight_broom/cleaner/folder_sizer.dart';
import 'package:daylight_broom/l10n/app_localizations.dart';
import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/apps_page.dart';
import 'package:daylight_broom/ui/broom/buttons.dart';
import 'package:daylight_broom/uninstaller/app_scanner.dart';
import 'package:daylight_broom/uninstaller/app_trasher.dart';
import 'package:daylight_broom/uninstaller/apps_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _WalkSizer implements FolderSizer {
  @override
  Future<SizeResult> measure(List<String> paths) async {
    final (bytes, restricted) = walkSizes(paths);
    return SizeResult(bytes, restricted);
  }
}

class _Reader implements AppInfoReader {
  @override
  Future<({String? bundleId, String? name, String? version})?> read(String appPath) async =>
      (bundleId: 'com.spotify.client', name: 'Spotify', version: '1.2');
}

/// 앱마다 파일 이름을 이름으로 쓴다 (목록에 여럿이 필요할 때).
class _NameReader implements AppInfoReader {
  @override
  Future<({String? bundleId, String? name, String? version})?> read(String appPath) async {
    final name = p.basenameWithoutExtension(appPath);
    return (bundleId: 'test.$name', name: name, version: '1');
  }
}

class _Trash implements AppTrasher {
  final List<String> trashed = [];

  @override
  Future<Map<String, String>> trash(List<String> paths) async {
    trashed.addAll(paths);
    return {};
  }
}

void main() {
  late Directory home;
  late _Trash trash;
  late AppsController controller;

  setUp(() {
    home = Directory.systemTemp.createTempSync('daylight_broom_apps_ui_');
    for (final (rel, n) in [
      ('Applications/Spotify.app/Contents/MacOS/x', 5000),
      ('Library/Caches/com.spotify.client/a', 700),
      ('Library/Application Support/Spotify/data', 900),
    ]) {
      File('${home.path}/$rel')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(n, 1));
    }
    trash = _Trash();
    controller = AppsController(
      scanner: AppScanner(
        reader: _Reader(),
        sizer: _WalkSizer(),
        env: {'HOME': home.path},
        appDirsOverride: ['${home.path}/Applications'],
      ),
      trasher: trash,
    );
  });
  tearDown(() {
    controller.dispose();
    home.deleteSync(recursive: true);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('목록 → 남은 파일(이름 일치는 미선택) → 확인 → 휴지통 (${mode.name})', (tester) async {
      tester.view.physicalSize = const Size(960, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AppsPage(controller: controller, disk: DiskInfo(isMac: false, isWindows: false))),
      ));
      for (var i = 0; i < 20 && !controller.loaded; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pump();
      expect(find.text('Spotify'), findsOneWidget);
      expect(find.text('No installed apps found.'), findsNothing);

      await tester.tap(find.text('Spotify'));
      for (var i = 0; i < 20 && (controller.findingLeftovers || controller.selected == null); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pump();
      expect(find.text('Leftovers in ~/Library · 2'), findsOneWidget);
      expect(find.text('NAME MATCH'), findsOneWidget);
      expect(find.text('5.7 KB to remove'), findsOneWidget); // 앱 + 번들 id 로 찾은 것만

      // 이름으로 찾은 남은 파일을 키보드로 골랐다가 다시 뺀다.
      final byName = find.byWidgetPredicate((w) => w is BroomCheckbox && w.label == 'Spotify');
      bool onByName() {
        final focused = FocusManager.instance.primaryFocus?.context;
        return find.descendant(of: byName, matching: find.byElementPredicate((e) => e == focused)).evaluate().isNotEmpty;
      }

      for (var i = 0; i < 20 && !onByName(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(onByName(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.selectedLeftovers.length, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.selectedLeftovers.length, 1);

      await tester.tap(find.text('Uninstall'));
      await tester.pumpAndSettle();
      expect(find.text('Uninstall Spotify?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(trash.trashed, isEmpty);

      await tester.tap(find.text('Uninstall'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Trash'));
      for (var i = 0; i < 20 && trash.trashed.isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(trash.trashed.length, 2);
      expect(trash.trashed.last, endsWith('Spotify.app'));
      expect(find.text('Select an app to see its leftover files'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('앱 목록을 Tab 으로 옮겨 가 Enter·Space 로 고르고, 목록을 다 돈 뒤 상세로 간다', (tester) async {
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    const count = 30; // 한 화면에 다 들어가지 않는다
    final names = [for (var i = 0; i < count; i++) 'App${'$i'.padLeft(2, '0')}'];
    for (final n in names) {
      File('${home.path}/Many/$n.app/x')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(100, 1));
    }
    final many = AppsController(
      scanner: AppScanner(
          reader: _NameReader(), sizer: _WalkSizer(), env: {'HOME': home.path}, appDirsOverride: ['${home.path}/Many']),
      trasher: trash,
    );
    addTearDown(many.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: AppsPage(controller: many, disk: DiskInfo(isMac: false, isWindows: false))),
    ));
    Future<void> settle(bool Function() done) async {
      for (var i = 0; i < 40 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    Future<void> tab([int n = 1]) async {
      for (var i = 0; i < n; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
    }

    bool focused(String text) => tester.getSemantics(find.text(text)).flagsCollection.isFocused == Tristate.isTrue;

    await settle(() => many.loaded);
    final order = [for (final a in many.apps) a.name];
    expect(order.length, count);

    await tab(3); // 새로 고침 → 찾기 → 첫 앱
    final label = tester.getSemantics(find.text(order[0])).label;
    expect(order[0].allMatches(label).length, 1); // 이름은 한 번만 읽힌다
    expect(focused(order[0]), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(() => many.selected != null && !many.findingLeftovers);
    expect(many.selected?.name, order[0]);

    await tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(() => many.selected?.name == order[1] && !many.findingLeftovers);
    expect(many.selected?.name, order[1]);

    // 상세가 열려 있어도 목록 끝까지 차례로 가고, 화면 밖의 줄은 스크롤되어 보인다.
    for (var i = 2; i < count; i++) {
      await tab();
      expect(focused(order[i]), isTrue, reason: order[i]);
    }
    final list = tester.getRect(find.byType(ListView).first);
    expect(tester.getRect(find.text(order.last)).bottom, lessThanOrEqualTo(list.bottom));
    await tab();
    expect(FocusManager.instance.primaryFocus!.rect.left, greaterThan(260));
    handle.dispose();
  });
}
