// Copyright 2024 Andy.Zhao
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

/// [TouchDoubleTapGestureRecognizer] 的准入判定：是否让第二下进入竞技场。
///
/// 覆盖层级：识别器自身的 `isPointerAllowed`。不覆盖：竞技场内的胜负，见 `zoom_slider_double_tap_test.dart`。
library;

import 'package:flexi_kline/src/view/touch_double_tap_gesture_recognizer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

const _origin = Offset(100, 100);

/// 窗口内的第二下: 越过 kDoubleTapMinTime、在 kDoubleTapTimeout 内。
Future<void> _intoWindow(WidgetTester tester) => tester.pump(const Duration(milliseconds: 100));

// 各用例在测试体末尾 dispose: 识别器的计时器须在测试结束的计时器检查前取消, 放进 addTearDown 会被判为未完成。
void main() {
  testWidgets('窗口内、距离内的按下被接纳', (tester) async {
    final recognizer = TouchDoubleTapGestureRecognizer()..onDoubleTap = (_) {};

    recognizer.armFirstTap(_origin);
    await _intoWindow(tester);

    expect(recognizer.isPointerAllowed(const PointerDownEvent(position: _origin)), isTrue);

    recognizer.dispose();
  });

  testWidgets('第一下登记后回调被置空 => 第二下不进竞技场', (tester) async {
    final recognizer = TouchDoubleTapGestureRecognizer()..onDoubleTap = (_) {};

    recognizer.armFirstTap(_origin);
    recognizer.onDoubleTap = null;
    await _intoWindow(tester);

    expect(recognizer.isPointerAllowed(const PointerDownEvent(position: _origin)), isFalse);

    recognizer.dispose();
  });

  testWidgets('回调为空时不登记第一下', (tester) async {
    final recognizer = TouchDoubleTapGestureRecognizer();

    recognizer.armFirstTap(_origin);
    await _intoWindow(tester);
    recognizer.onDoubleTap = (_) {};

    expect(recognizer.isPointerAllowed(const PointerDownEvent(position: _origin)), isFalse);

    recognizer.dispose();
  });

  testWidgets('未满 kDoubleTapMinTime 或超出 kDoubleTapSlop => 不接纳', (tester) async {
    final recognizer = TouchDoubleTapGestureRecognizer()..onDoubleTap = (_) {};

    recognizer.armFirstTap(_origin);
    expect(recognizer.isPointerAllowed(const PointerDownEvent(position: _origin)), isFalse, reason: '太快');

    await _intoWindow(tester);
    expect(
      recognizer.isPointerAllowed(PointerDownEvent(position: _origin + const Offset(kDoubleTapSlop + 1, 0))),
      isFalse,
      reason: '太远',
    );

    recognizer.dispose();
  });
}
