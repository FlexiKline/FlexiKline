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

/// 惯性平移撞到数据边界后立即结束: 平移结束事件在撞边界那一帧派发, 不等惯性时长走完。
///
/// 经真实手势 → 惯性动画; **未经真机验证**。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'INERTIA-BOUNDARY', interval: FlexiTimeInterval(1, TimeUnit.minute));

class _PanCounter extends FlexiKlineObserver {
  int count = 0;

  @override
  void onEvent(FlexiKlineEvent event) {
    if (event.type == FlexiKlineEventType.pan) count++;
  }
}

void main() {
  /// 沿 [dx] 方向快速拖动后抬手, 返回撞边界前后的平移结束事件数。
  Future<void> flingToBoundary(WidgetTester tester, double dx) async {
    final scene = await pumpChartInListView(tester, spec: _spec, candles: genFlatCandleList(count: 120));
    addTearDown(() => disposeChart(tester, scene.chart));
    final chart = scene.chart;
    final counter = _PanCounter();
    chart.addObserver(counter);
    addTearDown(() => chart.removeObserver(counter));

    final gesture = await tester.startGesture(
      toChartGlobal(tester, const Offset(100, 240)),
      kind: PointerDeviceKind.touch,
    );
    final at = await movePointers(tester, [gesture], unit: Offset(dx, 0), steps: 7);
    await gesture.up(timeStamp: at);
    expect(counter.count, 0, reason: '前置: 抬手后惯性才刚开始, 尚无平移结束事件');

    var clamped = false;
    var frames = 0;
    while (!clamped && frames < 300) {
      await tester.pump(chartGestureFrame);
      frames++;
      clamped =
          chart.paintDxOffset <= chart.minPaintDxOffset + 1e-6 || chart.paintDxOffset >= chart.maxPaintDxOffset - 1e-6;
      if (!clamped) expect(counter.count, 0, reason: '未撞边界时惯性仍在进行');
    }
    expect(clamped, isTrue, reason: '前置: 惯性应撞到边界');

    await tester.pump(chartGestureFrame);
    expect(counter.count, 1, reason: '撞边界后立即派发平移结束事件, 不等惯性时长走完');

    await tester.pump(const Duration(seconds: 4));
    expect(counter.count, 1, reason: '平移结束事件只派发一次');
  }

  testWidgets('向历史方向惯性撞到边界: 当帧结束', (tester) => flingToBoundary(tester, 40));

  testWidgets('向最新方向惯性撞到边界: 当帧结束', (tester) => flingToBoundary(tester, -40));
}
