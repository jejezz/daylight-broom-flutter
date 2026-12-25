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

  testWidgets('고르기 칩은 고른 상태를 알리고, Tab 으로 옮겨 가 Enter·Space 로 고르며, 크기는 그대로다', (tester) async {
    final handle = tester.ensureSemantics();
    final picked = <String>[];
    await tester.pumpWidget(host([
      SelectChip(label: 'C:', selected: true, onSelected: () => picked.add('C')),
      const SelectChip(label: 'off', selected: false, onSelected: null),
      SelectChip(label: 'D:', selected: false, onSelected: () => picked.add('D')),
    ]));
    Matcher chip(String label, {required bool selected}) => matchesSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasSelectedState: true,
          isSelected: selected,
          hasTapAction: true,
          hasFocusAction: true,
        );
    expect(tester.getSemantics(find.byType(SelectChip).first), chip('C:', selected: true));
    expect(tester.getSemantics(find.byType(SelectChip).last), chip('D:', selected: false));
    final size = tester.getSize(find.byType(SelectChip).first);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(SelectChip).first), size);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab); // 꺼진 칩은 건너뛴다
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(picked, ['C', 'D']);

    await tester.tap(find.text('D:'));
    await tester.pumpAndSettle();
    expect(picked, ['C', 'D', 'D']);
    handle.dispose();
  });

  testWidgets('체크박스는 이름과 상태를 알리고, Tab·Enter·Space 로 바꾸며, 꺼진 것은 마우스로도 키보드로도 바뀌지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <String>[];
    await tester.pumpWidget(host([
      BroomCheckbox(label: '켬', value: true, onChanged: (v) => changes.add('켬 $v')),
      BroomCheckbox(label: '꺼짐', value: false, onChanged: null),
      BroomCheckbox(label: '일부', value: null, onChanged: (v) => changes.add('일부 $v')),
      BroomCheckbox(label: '끔', value: false, onChanged: (v) => changes.add('끔 $v')),
    ]));
    Matcher box(String label, {bool checked = false, bool mixed = false}) => matchesSemantics(
          label: label,
          hasCheckedState: true,
          isChecked: checked,
          isCheckStateMixed: mixed,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        );
    final boxes = find.byType(BroomCheckbox);
    expect(tester.getSemantics(boxes.at(0)), box('켬', checked: true));
    expect(tester.getSemantics(boxes.at(1)), matchesSemantics(label: '꺼짐', hasCheckedState: true, hasEnabledState: true));
    expect(tester.getSemantics(boxes.at(2)), box('일부', mixed: true));
    expect(tester.getSemantics(boxes.at(3)), box('끔'));

    for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(key);
    }
    expect(changes, ['켬 false', '일부 true', '끔 true']);
    expect(tester.getSize(boxes.at(3)), const Size(18, 18)); // 초점이 있어도 자리는 그대로

    await tester.tap(boxes.at(1));
    await tester.tap(boxes.at(3));
    expect(changes, ['켬 false', '일부 true', '끔 true', '끔 true']);
    handle.dispose();
  });
}
