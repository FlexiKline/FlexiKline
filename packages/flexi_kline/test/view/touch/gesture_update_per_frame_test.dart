// Copyright 2024 Andy.Zhao
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
// https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

/// 手势更新按帧生效: 每帧都跟手, 一帧内的多个事件合并成一次。
///
/// 原先按定时器节流, 周期与 vsync 不同步, 相邻帧拿到的更新忽多忽少, 画面顿挫; 定时器周期
/// 未到期时, 紧随输入的那一帧完全不动。这里每帧移动一次, 断言每一帧状态都变了。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(
  symbol: 'PER-FRAME',
  interval: FlexiTimeInterval(1, TimeUnit.minute),
);

/// 图表内的空白落点, 右侧留足余量。
const _blank = Offset(200, 240);

Future<FlexiKlineController> _arrange(WidgetTester tester) async {
  final scene = await pumpChartInListView(tester, spec: _spec, candles: genFlatCandleList());
  return scene.chart;
}

/// 单指从 [_blank] 横向拖 5 步(每步 5px、逐帧), 越过抢占阈值进入平移。
Future<TestGesture> _startPan(WidgetTester tester) async {
  final gesture = await tester.startGesture(toChartGlobal(tester, _blank), kind: PointerDeviceKind.touch);
  for (var i = 0; i < 5; i++) {
    await gesture.moveBy(const Offset(5, 0));
    await tester.pump(chartGestureFrame);
  }
  return gesture;
}

/// 逐帧执行 [frames] 次 [move], 返回状态没有变化的帧数。
///
/// 每次输入后立刻出一帧(零时长 pump), 再推进一帧时长: 对应真机上输入之后紧接着 vsync。
/// 定时器节流的周期(1/刷新率)此时还没到期, 被推迟的输入赶不上这一帧。
Future<int> _stalledFrames(
  WidgetTester tester,
  double Function() probe,
  Future<void> Function() move, {
  int frames = 6,
}) async {
  var stalled = 0;
  for (var i = 0; i < frames; i++) {
    final before = probe();
    await move();
    await tester.pump();
    if (probe() == before) stalled++;
    await tester.pump(chartGestureFrame);
  }
  return stalled;
}

void main() {
  testWidgets('双指捏合: 每帧都更新', (tester) async {
    final chart = await _arrange(tester);
    addTearDown(() => disposeChart(tester, chart));

    final (a, b) = await startTwoFingers(tester, center: _blank);
    // 逐帧张开, 越过 kScaleSlop 切到缩放。
    for (var i = 0; i < 4; i++) {
      await a.moveBy(const Offset(-5, 0));
      await b.moveBy(const Offset(5, 0));
      await tester.pump(chartGestureFrame);
    }

    final stalled = await _stalledFrames(tester, () => chart.candleWidth, () async {
      await a.moveBy(const Offset(-5, 0));
      await b.moveBy(const Offset(5, 0));
    });
    expect(stalled, 0, reason: '每帧都有两指的移动, 蜡烛宽度每帧都要变');

    await a.up();
    await b.up();
    await tester.pump(chartGestureSettle);
  });

  testWidgets('单指平移: 每帧都更新', (tester) async {
    final chart = await _arrange(tester);
    addTearDown(() => disposeChart(tester, chart));

    final gesture = await _startPan(tester);
    final stalled = await _stalledFrames(tester, () => chart.paintDxOffset, () => gesture.moveBy(const Offset(5, 0)));
    expect(stalled, 0);

    await gesture.up();
    await tester.pump(chartGestureSettle);
  });

  testWidgets('长按十字线: 每帧都更新', (tester) async {
    final chart = await _arrange(tester);
    addTearDown(() => disposeChart(tester, chart));

    final gesture = await tester.startGesture(toChartGlobal(tester, _blank), kind: PointerDeviceKind.touch);
    await tester.pump(const Duration(milliseconds: 600));
    expect(chart.isCrossing, isTrue, reason: '前置: 长按进入十字线');

    final stalled = await _stalledFrames(
      tester,
      () => chart.crossOffset!.dy,
      () => gesture.moveBy(const Offset(0, -10)),
    );
    expect(stalled, 0);

    await gesture.up();
    await tester.pump(chartGestureSettle);
  });

  testWidgets('抬手前的最后一次移动不丢, 抬手后不再变化', (tester) async {
    final chart = await _arrange(tester);
    addTearDown(() => disposeChart(tester, chart));

    final gesture = await _startPan(tester);
    final before = chart.paintDxOffset;
    // 不给时间戳: 抬手速度算不出, 不会启动惯性, 抬手后的任何变化都只可能来自残留的更新。
    await gesture.moveBy(const Offset(10, 0));
    await gesture.up();
    final atLift = chart.paintDxOffset;
    await tester.pump(chartGestureSettle);

    expect(atLift, isNot(before), reason: '抬手前的最后一次移动要在收尾前生效');
    expect(chart.paintDxOffset, atLift, reason: '抬手后不再有更新');
  });
}
