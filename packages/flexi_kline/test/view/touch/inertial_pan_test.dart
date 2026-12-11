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

/// 触摸端惯性平移与拖动的速度衔接: 抬手后第一段动画的位移速度与拖动末段一致, 不突然加速。
///
/// 经真实手势 → [VelocityTracker] → 惯性动画。**不覆盖**真机上的速度估计误差，**未经真机验证**。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(
  symbol: 'INERTIAL-PAN',
  interval: FlexiTimeInterval(1, TimeUnit.minute),
);

const _blankPosition = Offset(100, 240);

/// 匀速拖动 [stepPx] 每帧后抬手, 返回拖动末帧与惯性首帧的位移。
Future<({double drag, double inertia})> _flingAndMeasure(WidgetTester tester, double stepPx) async {
  final scene = await pumpChartInListView(tester, spec: _spec, candles: genFlatCandleList(count: 2000));
  addTearDown(() => disposeChart(tester, scene.chart));

  final gesture = await tester.startGesture(
    toChartGlobal(tester, _blankPosition),
    kind: PointerDeviceKind.touch,
  );
  final step = Offset(stepPx, 0);
  // 前几帧越过抢占阈值, 末两帧才是匀速拖动的样本。
  var at = await movePointers(tester, [gesture], unit: step, steps: 6);
  final beforeLast = scene.chart.paintDxOffset;
  at = await movePointers(tester, [gesture], unit: step, steps: 1, since: at);
  final drag = (scene.chart.paintDxOffset - beforeLast).abs();

  await gesture.up(timeStamp: at);
  // 第一帧挂上 ticker, 第二帧才推进一帧时长。
  await tester.pump(chartGestureFrame);
  final start = scene.chart.paintDxOffset;
  await tester.pump(chartGestureFrame);
  final inertia = (scene.chart.paintDxOffset - start).abs();

  await tester.pump(const Duration(seconds: 4));
  return (drag: drag, inertia: inertia);
}

void main() {
  for (final stepPx in [8.0, 40.0]) {
    testWidgets('每帧 ${stepPx}px 拖动抬手 => 惯性首帧位移与拖动一致', (tester) async {
      final (:drag, :inertia) = await _flingAndMeasure(tester, stepPx);
      expect(drag, closeTo(stepPx, 0.5), reason: '前置: 拖动应 1:1 跟手');
      expect(inertia, closeTo(drag, drag * 0.15), reason: '惯性起点速度应等于抬手速度');
    });
  }
}
