import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/broom/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(List<Widget> children) => MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: children))),
      );

  Matcher button(String label) => matchesSemantics(
        label: label,
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      );

  testWidgets('주 단추와 보조 단추는 화면 낭독기에 단추로 알려진다', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host([
      GradientButton(label: '스캔', onPressed: () {}),
      GhostButton(label: '새로 고침', onPressed: () {}),
      const GradientButton(label: '꺼짐', onPressed: null),
      const GhostButton(label: '꺼짐 2', onPressed: null),
    ]));
    expect(tester.getSemantics(find.byType(GradientButton).first), button('스캔'));
    expect(tester.getSemantics(find.byType(GhostButton).first), button('새로 고침'));
    // 꺼진 단추는 누를 수도 초점을 줄 수도 없다.
    expect(tester.getSemantics(find.byType(GradientButton).last),
        matchesSemantics(label: '꺼짐', isButton: true, hasEnabledState: true));
    expect(tester.getSemantics(find.byType(GhostButton).last),
        matchesSemantics(label: '꺼짐 2', isButton: true, hasEnabledState: true));
    handle.dispose();
  });

  testWidgets('Tab 으로 옮겨 가 Enter·Space 로 누르고, 꺼진 단추는 건너뛰며, 크기는 그대로다', (tester) async {
    final pressed = <String>[];
    await tester.pumpWidget(host([
      GradientButton(label: 'a', onPressed: () => pressed.add('a')),
      const GradientButton(label: 'off', onPressed: null),
      GhostButton(label: 'b', onPressed: () => pressed.add('b')),
    ]));
    final size = tester.getSize(find.byType(GradientButton).first);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(GradientButton).first), size);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(pressed, ['a', 'b']);

    await tester.tap(find.text('a'));
    await tester.tap(find.text('b'));
    await tester.tap(find.text('off'));
    await tester.pumpAndSettle();
    expect(pressed, ['a', 'b', 'a', 'b']);
  });
}
