import 'dart:async';

import 'package:flutter/widgets.dart';

/// 다음 프레임이 그려질 때까지 기다린다. 창이 숨어 있어도 끝난다.
///
/// macOS에서는 창이 숨은 채 시작해 생명주기가 `hidden`이고, 이때 `scheduleFrame()`은 아무 일도 하지 않는다.
/// 그것으로 기다리면 창을 보이는 코드까지 가지 못하므로 프레임을 강제로 요청한다.
/// 그래도 프레임이 오지 않으면 [timeout] 뒤에 돌아간다: 잠깐 깜빡이는 것이 창이 안 뜨는 것보다 낫다.
Future<void> nextFrame({Duration timeout = const Duration(milliseconds: 500)}) {
  final completer = Completer<void>();
  WidgetsBinding.instance.addPostFrameCallback((_) => completer.complete());
  WidgetsBinding.instance.scheduleForcedFrame();
  return completer.future.timeout(timeout, onTimeout: () {});
}
