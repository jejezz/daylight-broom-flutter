import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/broom/nav_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 짧은 이름: 스크롤 영역이 글자 폭으로 줄지 않는지. 긴 이름: 글자가 스크롤바 자리까지 늘지 않는지.
  for (final label in ['중복 파일', '아주 긴 항목 이름']) {
    testWidgets('레일이 스크롤될 때 스크롤바가 아이콘과 글자를 가리지 않고 10px 넘게 떨어진다 ($label)', (tester) async {
      tester.view.physicalSize = const Size(400, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Align(
            alignment: Alignment.topLeft,
            child: NavRail(
              index: 0,
              onChanged: (_) {},
              items: [for (var i = 0; i < 8; i++) NavItem(icon: Icons.home, label: label)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
      expect(position.maxScrollExtent, greaterThan(0)); // 스크롤이 필요한 높이

      final bar = find.byType(Scrollbar);
      expect(bar, findsOneWidget);
      final theme = ScrollbarTheme.of(tester.element(bar));
      final barLeft = tester.getRect(bar).right - (theme.thickness?.resolve({WidgetState.hovered}) ?? 8) - (theme.crossAxisMargin ?? 0);
      for (final e in [...find.byType(Text).evaluate(), ...find.byType(Icon).evaluate()]) {
        expect(tester.getRect(find.byElementPredicate((x) => x == e)).right, lessThanOrEqualTo(barLeft - 10));
      }
      expect(tester.getRect(bar).width, 103); // 레일 폭 104 - 오른쪽 테두리 1
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows}));
  }

  testWidgets('메뉴와 아래쪽 단추를 Tab 으로 옮겨 가 Enter·Space 로 누르고, 이름은 한 번만 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    final pressed = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Align(
        alignment: Alignment.topLeft,
        child: NavRail(
          index: 0,
          onChanged: (i) => pressed.add('$i'),
          items: const [NavItem(icon: Icons.home, label: '개요'), NavItem(icon: Icons.copy, label: '중복 파일')],
          footer: const [NavItem(icon: Icons.info, label: '정보')],
          footerActions: [() => pressed.add('정보')],
        ),
      ),
    ));
    for (final (label, selected) in [('개요', true), ('중복 파일', false), ('정보', false)]) {
      expect(
        tester.getSemantics(find.text(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasSelectedState: true,
          isSelected: selected,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    }
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(key);
    }
    expect(pressed, ['0', '1', '정보']);
    handle.dispose();
  });

  testWidgets('Tab 은 레일을 다 돈 뒤 본문으로 간다 (높이가 겹쳐도 오가지 않는다)', (tester) async {
    final pressed = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          NavRail(
            index: 0,
            onChanged: (i) => pressed.add('메뉴 $i'),
            items: [for (var i = 0; i < 3; i++) NavItem(icon: Icons.home, label: '메뉴 $i')],
            footer: const [NavItem(icon: Icons.info, label: '정보')],
            footerActions: [() => pressed.add('정보')],
          ),
          Expanded(
            child: Column(children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 90),
                  child: TextButton(onPressed: () => pressed.add('본문 $i'), child: Text('본문 $i')),
                ),
            ]),
          ),
        ]),
      ),
    ));
    for (var i = 0; i < 7; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    }
    expect(pressed, ['메뉴 0', '메뉴 1', '메뉴 2', '정보', '본문 0', '본문 1', '본문 2']);
  });

  testWidgets('레일이 스크롤될 때 Tab 으로 간 항목이 화면 안으로 들어온다', (tester) async {
    tester.view.physicalSize = const Size(400, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Align(
        alignment: Alignment.topLeft,
        child: NavRail(
          index: 0,
          onChanged: (_) {},
          items: [for (var i = 0; i < 8; i++) NavItem(icon: Icons.home, label: '항목 $i')],
        ),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    final view = tester.getRect(find.byType(SingleChildScrollView));
    expect(tester.getRect(find.text('항목 7')).bottom, lessThanOrEqualTo(view.bottom));
  });
}
