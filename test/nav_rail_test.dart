import 'package:daylight_broom/theme/app_theme.dart';
import 'package:daylight_broom/ui/broom/nav_rail.dart';
import 'package:flutter/material.dart';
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
}
