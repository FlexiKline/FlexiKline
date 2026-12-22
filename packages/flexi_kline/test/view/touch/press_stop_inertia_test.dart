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

/// 触摸端惯性中按下即停: 这次按下只用于停止, 本轮的单击与长按不生效, 接着拖动照常平移。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(
  symbol: 'PRESS-STOP',
  interval: FlexiTimeInterval(1, TimeUnit.minute),
);

const _blankPosition = Offset(100, 240);

Future<FlexiKlineController> _pumpChart(WidgetTester tester) async {
  final scene = await pumpChartInListView(tester, spec: _spec, candles: genFlatCandleList(count: 2000));
  addTearDown(() => disposeChart(tester, scene.chart));
  return scene.chart;
}

/// 甩动抬手并推进两帧, 返回时惯性动画正在进行。
Future<void> _fling(WidgetTester tester, FlexiKlineController chart) async {
  final gesture = await tester.startGesture(toChartGlobal(tester, _blankPosition), kind: PointerDeviceKind.touch);
  final at = await movePointers(tester, [gesture], unit: const Offset(40, 0), steps: 7);
  await gesture.up(timeStamp: at);
  await tester.pump(chartGestureFrame);
  final start = chart.paintDxOffset;
  await tester.pump(chartGestureFrame);
  expect(chart.paintDxOffset, isNot(start), reason: '前置: 惯性动画正在进行');
}

/// 按下后连续推进几帧, 返回期间 [FlexiKlineController.paintDxOffset] 是否保持不变。
Future<bool> _offsetHeld(WidgetTester tester, FlexiKlineController chart) async {
  final held = chart.paintDxOffset;
  for (var i = 0; i < 5; i++) {
    await tester.pump(chartGestureFrame);
  }
  return chart.paintDxOffset == held;
}

void main() {
  testWidgets('惯性中单击: 立即停住, 不开十字线', (tester) async {
    final chart = await _pumpChart(tester);
    await _fling(tester, chart);

    final gesture = await tester.startGesture(toChartGlobal(tester, _blankPosition), kind: PointerDeviceKind.touch);
    await tester.pump(chartGestureFrame);
    expect(await _offsetHeld(tester, chart), isTrue, reason: '按下即停');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));

    expect(chart.isCrossing, isFalse, reason: '停止惯性的这次点击不开十字线');
  });

  testWidgets('惯性中长按: 立即停住, 不开十字线', (tester) async {
    final chart = await _pumpChart(tester);
    await _fling(tester, chart);

    final gesture = await tester.startGesture(toChartGlobal(tester, _blankPosition), kind: PointerDeviceKind.touch);
    await tester.pump(const Duration(milliseconds: 600));
    expect(chart.isCrossing, isFalse, reason: '停止惯性的这次长按不开十字线');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('惯性中按下后拖动: 照常平移', (tester) async {
    final chart = await _pumpChart(tester);
    await _fling(tester, chart);

    final gesture = await tester.startGesture(toChartGlobal(tester, _blankPosition), kind: PointerDeviceKind.touch);
    await tester.pump(chartGestureFrame);
    final stopped = chart.paintDxOffset;
    await movePointers(tester, [gesture], unit: const Offset(-10, 0), steps: 6);
    await gesture.up();
    await tester.pump(const Duration(seconds: 2));

    expect(chart.paintDxOffset, isNot(stopped), reason: '按下停住后拖动仍平移图表');
  });

  testWidgets('没有惯性时单击照常开十字线', (tester) async {
    final chart = await _pumpChart(tester);

    await tester.tapAt(toChartGlobal(tester, _blankPosition));
    await tester.pump(const Duration(milliseconds: 400));

    expect(chart.isCrossing, isTrue);
  });
}
