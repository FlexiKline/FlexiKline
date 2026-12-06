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

/// 缩放态下单指拖动的领地：只有从主区起手才平移价格区间。
///
/// 从副区起手时，横向只平移蜡烛，纵向让给外层滚动；触摸端与非触摸端行为一致。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'ZOOM-PAN', interval: FlexiTimeInterval(1, TimeUnit.minute));

const _step = 5.0;
const _frame = Duration(milliseconds: 16);
const _settle = Duration(milliseconds: 60);

/// 滑竿区取主区最右一条；拖动落点都避开它。
const _sliderWidth = 40.0;

Future<({FlexiKlineController chart, ScrollController scroll})> _arrange(
  WidgetTester tester, {
  bool isTouchDevice = true,
}) async {
  final key = directKey(1);
  final scene = await pumpChartInListView(
    tester,
    spec: _spec,
    candles: genFlatCandleList(),
    candle: TestCandleIndicator(visibleMinMaxFromData: true),
    subIndicators: [TestDirectIndicator(key: key)],
    isTouchDevice: isTouchDevice,
  );
  final chart = scene.chart;
  expect(chart.showSubIndicator(key), isTrue);
  await tester.pump();
  await tester.pump();
  expect(chart.subRect.height, greaterThan(0), reason: '副区必须已显示');

  chart.updateGestureConfig((config) => config.copyWith(enableZoom: true, useCustomZoomRect: true));
  final slider = Rect.fromLTWH(
    chart.mainRect.right - _sliderWidth,
    chart.mainRect.top,
    _sliderWidth,
    chart.mainRect.height,
  );
  chart.setChartZoomSlideBarRect(slider);
  await tester.pump();
  await paintChartFrame(tester, chart);
  // 抓滑竿向上拖到顶, 让 Y 轴区间被用户接管。
  expect(chart.onChartZoomStart(Offset(slider.center.dx, chart.mainChartRect.bottom)), isTrue);
  chart.onChartZoomUpdate(chart.mainChartRect.top);
  chart.onChartZoomEnd();
  expect(chart.isChartZooming, isTrue);
  return scene;
}

Offset _mainPoint(FlexiKlineController chart) => Offset(chart.mainRect.center.dx - 40, chart.mainRect.center.dy);

Offset _subPoint(FlexiKlineController chart) => Offset(chart.subRect.center.dx - 40, chart.subRect.center.dy);

double _priceAt(FlexiKlineController chart) => chart.dyToCandleValue(chart.mainChartRect.top)!.toDouble();

Future<TestGesture> _drag(
  WidgetTester tester, {
  required Offset from,
  required Offset unit,
  required int steps,
  required bool touch,
}) async {
  final toGlobal = touch ? toChartGlobal : toNonTouchChartGlobal;
  final gesture = await tester.startGesture(
    toGlobal(tester, from),
    kind: touch ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
  );
  var at = Duration.zero;
  for (var i = 0; i < steps; i++) {
    at += _frame;
    await gesture.moveBy(unit * _step, timeStamp: at);
    await tester.pump(_frame);
  }
  await gesture.up();
  await tester.pump(_settle);
  return gesture;
}

void main() {
  group('触摸端', () {
    testWidgets('主区起手纵拖: 平移价格区间', (tester) async {
      final scene = await _arrange(tester);
      addTearDown(() => disposeChart(tester, scene.chart));
      final before = _priceAt(scene.chart);

      await _drag(tester, from: _mainPoint(scene.chart), unit: const Offset(0, 1), steps: 8, touch: true);

      expect(_priceAt(scene.chart), isNot(before));
      expect(scene.scroll.offset, 0, reason: '缩放态主区纵拖归图表');
    });

    testWidgets('副区起手纵拖: 让给外层滚动, 价格区间不动', (tester) async {
      final scene = await _arrange(tester);
      addTearDown(() => disposeChart(tester, scene.chart));
      final before = _priceAt(scene.chart);

      await _drag(tester, from: _subPoint(scene.chart), unit: const Offset(0, -1), steps: 8, touch: true);

      expect(scene.scroll.offset, greaterThan(0), reason: '副区纵拖应归外层滚动');
      expect(_priceAt(scene.chart), before);
    });

    testWidgets('副区起手横拖带纵向抖动: 只平移蜡烛, 价格区间不动', (tester) async {
      final scene = await _arrange(tester);
      addTearDown(() => disposeChart(tester, scene.chart));
      final beforePrice = _priceAt(scene.chart);
      final beforeDx = scene.chart.paintDxOffset;

      // dx:dy = 4:1, 落在横向占优锥内。
      await _drag(tester, from: _subPoint(scene.chart), unit: const Offset(1, 0.25), steps: 8, touch: true);

      expect(scene.chart.paintDxOffset, isNot(beforeDx));
      expect(_priceAt(scene.chart), beforePrice);
    });
  });

  group('非触摸端', () {
    testWidgets('主区起手纵拖: 平移价格区间', (tester) async {
      final scene = await _arrange(tester, isTouchDevice: false);
      addTearDown(() => disposeChart(tester, scene.chart));
      final before = _priceAt(scene.chart);

      await _drag(tester, from: _mainPoint(scene.chart), unit: const Offset(0, 1), steps: 8, touch: false);

      expect(_priceAt(scene.chart), isNot(before));
    });

    testWidgets('副区起手拖动: 只平移蜡烛, 价格区间不动', (tester) async {
      final scene = await _arrange(tester, isTouchDevice: false);
      addTearDown(() => disposeChart(tester, scene.chart));
      final beforePrice = _priceAt(scene.chart);
      final beforeDx = scene.chart.paintDxOffset;

      await _drag(tester, from: _subPoint(scene.chart), unit: const Offset(1, 1), steps: 8, touch: false);

      expect(scene.chart.paintDxOffset, isNot(beforeDx));
      expect(_priceAt(scene.chart), beforePrice);
    });
  });
}
