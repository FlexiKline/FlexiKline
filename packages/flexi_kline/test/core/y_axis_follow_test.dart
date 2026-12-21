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

/// 自动适配的 Y 轴区间按时间追随真实值: 抬手不跳、手指静止也收敛、几何变化立即对齐,
/// 以及主区按价差扩出的留白。
///
/// 覆盖层级: controller 的 `onChartMove` / `onChartPanEnd` / `paintChart`。测试里直接调用
/// `paintChart`, 不在帧内, 每帧按一帧的标称间隔推进。
@TestOn('vm')
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/support.dart';

const _spec = KlineSpec(symbol: 'Y-FOLLOW', interval: FlexiTimeInterval(1, TimeUnit.day));

/// 阶梯蜡烛: 第 i 根(0 为最旧)的中心价格 = base + i * step, 平移一段就会改变可见区间。
List<CandleModel> _stairCandles() => genCandleList(
  count: 200,
  latestTimestamp: 12000000,
  intervalMs: 60000,
  ohlc: (index) {
    final center = 100.0 + index * 10;
    return (open: center - 2.5, high: center + 5, low: center - 5, close: center + 2.5);
  },
);

/// 当前生效区间的上端: 主图区顶边对应的价格。
double _rangeMax(FlexiKlineController chart) => chart.dyToCandleValue(chart.mainChartRect.top)!.toDouble();

/// 当前生效区间的下端: 主图区底边对应的价格。
double _rangeMin(FlexiKlineController chart) => chart.dyToCandleValue(chart.mainChartRect.bottom)!.toDouble();

Future<FlexiKlineController> _arrange(WidgetTester tester, List<CandleModel> candles) async {
  final scene = ControllerScenario();
  addTearDown(scene.dispose);
  await scene.initWithData(
    _spec,
    candles,
    canvasWidth: 400,
    candle: TestCandleIndicator(visibleMinMaxFromData: true),
  );
  final chart = scene.controller;
  chart.flushPendingKlineData();
  await paintChartFrame(tester, chart);
  return chart;
}

/// 不再给输入, 逐帧绘制直到区间追上, 返回追上后的区间上端。
Future<double> _paintUntilSettled(WidgetTester tester, FlexiKlineController chart) async {
  for (var i = 0; i < 200 && chart.isYAxisFollowing; i++) {
    await paintChartFrame(tester, chart);
  }
  expect(chart.isYAxisFollowing, isFalse, reason: '不再有输入时区间必须在有限帧内追上');
  return _rangeMax(chart);
}

void main() {
  group('Y 轴区间追随', () {
    testWidgets('平移后区间逐帧追随, 抬手后从上一帧画出的位置继续收敛', (tester) async {
      final chart = await _arrange(tester, _stairCandles());
      final before = _rangeMax(chart);

      chart.onChartMove(const Offset(200, 0));
      await paintChartFrame(tester, chart);
      final lagging = _rangeMax(chart);
      expect(chart.isYAxisFollowing, isTrue, reason: '可见区间变化后区间应开始追随');

      chart.onChartPanEnd();
      await paintChartFrame(tester, chart);
      final afterPanEnd = _rangeMax(chart);

      final settled = await _paintUntilSettled(tester, chart);
      expect(lagging, isNot(closeTo(settled, 1e-6)), reason: '第一帧不应直接对齐到真实区间');
      expect((afterPanEnd - lagging).sign, (settled - before).sign, reason: '抬手后的一帧沿原方向继续走');
      expect((settled - afterPanEnd).abs(), lessThan((settled - lagging).abs()), reason: '抬手后越走越近');
      expect(afterPanEnd, isNot(closeTo(settled, 1e-6)), reason: '抬手不应一帧切到真实区间');
    });

    testWidgets('手指静止时继续收敛到真实区间, 追上后不再请求重绘', (tester) async {
      final chart = await _arrange(tester, _stairCandles());
      var repaints = 0;
      void onRepaint() => repaints++;
      chart.repaintChart.addListener(onRepaint);
      addTearDown(() => chart.repaintChart.removeListener(onRepaint));

      chart.onChartMove(const Offset(200, 0));
      repaints = 0;
      await paintChartFrame(tester, chart);
      expect(repaints, 1, reason: '追随期间帧后要请求下一帧重绘');

      final settled = await _paintUntilSettled(tester, chart);
      repaints = 0;
      await tester.pump();
      expect(repaints, 0, reason: '追上后不再请求重绘');

      // 追上后的区间就是真实区间: 强制按几何对齐重算一次, 两者一致。
      chart.markRepaintChart(geometry: true);
      await paintChartFrame(tester, chart);
      expect(_rangeMax(chart), closeTo(settled, 1e-6));
    });

    testWidgets('追上后再次平移, 从上一帧画出的区间起步而不是直接对齐', (tester) async {
      final chart = await _arrange(tester, _stairCandles());
      chart.onChartMove(const Offset(200, 0));
      await paintChartFrame(tester, chart);
      final firstSettled = await _paintUntilSettled(tester, chart);

      chart.onChartMove(const Offset(200, 0));
      await paintChartFrame(tester, chart);
      expect(chart.isYAxisFollowing, isTrue);
      final step = _rangeMax(chart);
      final secondSettled = await _paintUntilSettled(tester, chart);

      expect(step, isNot(closeTo(secondSettled, 1e-6)));
      expect((step - firstSettled).sign, (secondSettled - firstSettled).sign);
    });

    testWidgets('几何变化(换数据、改布局)立即对齐, 不从旧区间追过去', (tester) async {
      final chart = await _arrange(tester, _stairCandles());
      chart.onChartMove(const Offset(200, 0));
      await paintChartFrame(tester, chart);
      expect(chart.isYAxisFollowing, isTrue);

      chart.markRepaintChart(geometry: true);
      await paintChartFrame(tester, chart);
      expect(chart.isYAxisFollowing, isFalse);
    });

    testWidgets('yAxisSmoothTime 为 0 时每帧直接取真实区间', (tester) async {
      final chart = await _arrange(tester, _stairCandles());
      chart.updateSettingConfig((config) => config.copyWith(yAxisSmoothTime: 0));

      chart.onChartMove(const Offset(200, 0));
      await paintChartFrame(tester, chart);
      final direct = _rangeMax(chart);
      expect(chart.isYAxisFollowing, isFalse);

      chart.markRepaintChart(geometry: true);
      await paintChartFrame(tester, chart);
      expect(_rangeMax(chart), closeTo(direct, 1e-6));
    });
  });

  group('主区留白', () {
    testWidgets('按合并后的价差上下各扩 mainMinMaxPaddingRatio', (tester) async {
      final chart = await _arrange(tester, genFlatCandleList());
      expect(_rangeMax(chart), closeTo(110, 1e-6), reason: '前置条件: 默认不扩');
      expect(_rangeMin(chart), closeTo(90, 1e-6));

      chart.updateSettingConfig((config) => config.copyWith(mainMinMaxPaddingRatio: 0.05));
      chart.markRepaintChart(geometry: true);
      await paintChartFrame(tester, chart);

      expect(_rangeMax(chart), closeTo(111, 1e-6));
      expect(_rangeMin(chart), closeTo(89, 1e-6));
    });
  });
}
