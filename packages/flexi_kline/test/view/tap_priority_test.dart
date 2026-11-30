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

/// 点击优先级: 绘制对象处于 Exited / Prepared 时, 指标上的点击控件先于绘制对象选中。
///
/// 覆盖: 触摸端与非触摸端 `onTapUp` 在两种状态下的分派顺序。
/// **不覆盖**: 具体指标的命中区域大小、绘制对象的命中判据。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/support.dart';

const _spec = KlineSpec(
  symbol: 'TAP-PRIORITY',
  interval: FlexiTimeInterval(1, TimeUnit.minute),
);

List<CandleModel> _candles() => List.generate(
  40,
  (index) => CandleModel(
    timestamp: 60000 * (index + 1),
    open: 100,
    high: 110 + index % 5,
    low: 90 - index % 3,
    close: 105,
    volume: 1000,
  ),
);

/// 绘制线所在位置: 点击它既落在指标命中区内, 也落在绘制线上。
const _onLine = Offset(60, 120);

/// 指标命中区之外、仍在绘制线上的位置。
const _onLineOnly = Offset(180, 120);

const _hitRect = Rect.fromLTWH(40, 100, 60, 40);

class _Scene {
  _Scene(this.chart, this.indicator);

  final FlexiKlineController chart;
  final TestInteractiveIndicator indicator;
}

Future<_Scene> _arrange(WidgetTester tester, {required bool touch}) async {
  final indicator = TestInteractiveIndicator(
    key: const ExternalIndicatorKey('tap_priority'),
    hitRect: _hitRect,
  );
  final result = await pumpChartInListView(
    tester,
    spec: _spec,
    candles: _candles(),
    candle: TestCandleIndicator(visibleMinMaxFromData: true),
    mainIndicators: [indicator],
    enableDraw: true,
    isTouchDevice: touch,
  );
  final chart = result.chart;
  addTearDown(() => disposeChart(tester, chart));

  final rect = chart.mainRect;
  drawTestLine(
    chart,
    from: Offset(rect.left + 20, rect.top + 120),
    to: Offset(rect.left + 300, rect.top + 120),
  );
  await tester.pump();
  expect(chart.drawState.isEditing, isTrue, reason: '前置: 线已画完');
  return _Scene(chart, indicator);
}

Future<void> _tap(WidgetTester tester, Offset local, {required bool touch}) async {
  if (touch) {
    await tester.tapAt(toChartGlobal(tester, local));
  } else {
    await tester.tapAt(toNonTouchChartGlobal(tester, local), kind: PointerDeviceKind.mouse);
  }
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  for (final touch in [true, false]) {
    final end = touch ? '触摸端' : '非触摸端';

    group('$end onTapUp', () {
      testWidgets('Prepared: 点击落在指标控件与绘制线重叠处 => 指标处理, 绘制线不被选中', (tester) async {
        final scene = await _arrange(tester, touch: touch);
        final chart = scene.chart;
        chart.prepareDraw(force: true);
        chart.prepareDraw();
        await tester.pump();
        expect(chart.drawState.isPrepared, isTrue, reason: '前置: Prepared');

        await _tap(tester, _onLine, touch: touch);

        expect(scene.indicator.object!.calls, ['tap']);
        expect(chart.drawState.isPrepared, isTrue, reason: '绘制线不应被选中');
      });

      testWidgets('Prepared: 点击在指标控件之外的绘制线上 => 选中绘制线', (tester) async {
        final scene = await _arrange(tester, touch: touch);
        final chart = scene.chart;
        chart.prepareDraw(force: true);
        chart.prepareDraw();
        await tester.pump();

        await _tap(tester, _onLineOnly, touch: touch);

        expect(scene.indicator.object!.calls, isEmpty);
        expect(chart.drawState.isEditing, isTrue, reason: '绘制线应被选中');
      });

      testWidgets('Exited(allowSelectWhenExit): 重叠处指标优先', (tester) async {
        final scene = await _arrange(tester, touch: touch);
        final chart = scene.chart;
        chart.exitDraw();
        await tester.pump();
        expect(chart.drawState.isExited, isTrue, reason: '前置: Exited');

        await _tap(tester, _onLine, touch: touch);

        expect(scene.indicator.object!.calls, ['tap']);
        expect(chart.drawState.isExited, isTrue, reason: '绘制线不应被选中');
      });

      testWidgets('Exited(allowSelectWhenExit): 指标控件之外的绘制线上仍可选中', (tester) async {
        final scene = await _arrange(tester, touch: touch);
        final chart = scene.chart;
        chart.exitDraw();
        await tester.pump();

        await _tap(tester, _onLineOnly, touch: touch);

        expect(chart.drawState.isEditing, isTrue);
      });

      testWidgets('Exited(allowSelectWhenExit=false): 点击绘制线不选中', (tester) async {
        final scene = await _arrange(tester, touch: touch);
        final chart = scene.chart;
        chart.updateDrawConfig((config) => config.copyWith(allowSelectWhenExit: false));
        chart.exitDraw();
        await tester.pump();

        await _tap(tester, _onLineOnly, touch: touch);

        expect(chart.drawState.isExited, isTrue);
      });

      testWidgets('Editing: 重叠处仍归绘制层, 指标不收到点击', (tester) async {
        final scene = await _arrange(tester, touch: touch);

        await _tap(tester, _onLine, touch: touch);

        // 点在当前对象上是确认编辑, 状态随之离开 Editing; 这里只断言指标没有收到点击。
        expect(scene.indicator.object!.calls, isEmpty);
      });
    });
  }
}
