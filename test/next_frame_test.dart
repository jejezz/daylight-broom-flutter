import 'package:daylight_broom/window/next_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('창이 숨어 있어도 프레임을 요청하고, 그려지면 끝난다', (tester) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    addTearDown(() => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    expect(binding.framesEnabled, isFalse);

    var done = false;
    nextFrame().then((_) => done = true);
    expect(binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(done, isTrue);
    await tester.pump(const Duration(seconds: 1)); // 남은 제한 시간 타이머
  });

  testWidgets('프레임이 오지 않아도 제한 시간 뒤에는 끝난다', (tester) async {
    await tester.runAsync(() => nextFrame(timeout: const Duration(milliseconds: 20)));
  });
}
