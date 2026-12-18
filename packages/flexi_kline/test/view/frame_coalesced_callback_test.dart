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

import 'package:flexi_kline/src/view/frame_coalesced_callback.dart';
import 'package:flutter_test/flutter_test.dart';

/// 手势更新按帧合并: 一帧内只处理最后一次, 在下一帧绘制前执行; 收尾前可同步冲掉待处理的那次。
void main() {
  testWidgets('一帧内多次调用只在下一帧执行最后一次', (tester) async {
    final calls = <int>[];
    final callback = FrameCoalescedCallback<int>(calls.add);
    addTearDown(callback.cancel);

    callback(1);
    callback(2);
    callback(3);
    expect(calls, isEmpty, reason: '调用当下不执行');

    await tester.pump();
    expect(calls, [3]);

    await tester.pump();
    expect(calls, [3], reason: '没有新调用就不再执行');
  });

  testWidgets('每帧各调用一次则每帧各执行一次', (tester) async {
    final calls = <int>[];
    final callback = FrameCoalescedCallback<int>(calls.add);
    addTearDown(callback.cancel);

    for (var i = 0; i < 3; i++) {
      callback(i);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(calls, [0, 1, 2]);
  });

  testWidgets('flush 同步执行待处理的一次, 下一帧不再重复', (tester) async {
    final calls = <int>[];
    final callback = FrameCoalescedCallback<int>(calls.add);
    addTearDown(callback.cancel);

    callback(7);
    callback.flush();
    expect(calls, [7]);

    await tester.pump();
    expect(calls, [7]);

    callback.flush();
    expect(calls, [7], reason: '没有待处理的调用时 flush 不执行');
  });

  testWidgets('cancel 丢弃待处理的一次', (tester) async {
    final calls = <int>[];
    final callback = FrameCoalescedCallback<int>(calls.add);

    callback(1);
    callback.cancel();
    await tester.pump();
    expect(calls, isEmpty);
  });
}
