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

/// 触摸端双击：滑竿区与图表其他位置一样由双击识别器派发，回调带上落点。
///
/// 默认设了回调时单击等双击超时；开 `immediateTouchTap` 后第一下照常开关十字线，第二下才回调，
/// 被指标控件消费的点击不算第一下。
/// 覆盖层级：真实手势经竞技场（含外层 ListView）派发到 controller。不覆盖：真机触摸采样。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(
  symbol: 'ZOOM-SLIDER-DOUBLE-TAP',
  interval: FlexiTimeInterval(1, TimeUnit.minute),
);

/// 两次点击之间的间隔，落在 `kDoubleTapMinTime` 与 `kDoubleTapTimeout` 之间。
const _gap = Duration(milliseconds: 100);

/// 用例结束前泵过 `kDoubleTapTimeout`，让识别器的计时器走完。
const _settle = Duration(milliseconds: 400);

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

/// 指标点击命中区, 远离主区中心与滑竿。
const _hitRect = Rect.fromLTWH(20, 20, 30, 20);

late TestInteractiveIndicator _indicator;

Future<FlexiKlineController> _arrange(
  WidgetTester tester, {
  FlexiDoubleTapCallback? onDoubleTap,
  bool immediateTouchTap = false,
  ValueListenable<bool>? immediateTouchTapListenable,
}) async {
  _indicator = TestInteractiveIndicator(key: const ExternalIndicatorKey('touch_double_tap'), hitRect: _hitRect);
  final result = await pumpChartInListView(
    tester,
    spec: _spec,
    candles: _candles(),
    mainIndicators: [_indicator],
    candle: TestCandleIndicator(visibleMinMaxFromData: true),
    onDoubleTap: onDoubleTap,
    immediateTouchTap: immediateTouchTap,
    immediateTouchTapListenable: immediateTouchTapListenable,
  );
  final chart = result.chart;
  addTearDown(() => disposeChart(tester, chart));
  chart.updateGestureConfig((config) => config.copyWith(enableZoom: true, useCustomZoomRect: true));
  chart.setChartZoomSlideBarRect(
    Rect.fromLTWH(chart.mainRect.right - 24, chart.mainRect.top, 24, chart.mainRect.height),
  );
  await tester.pump();
  await tester.pump();
  expect(chart.chartZoomSlideBarRect.isEmpty, isFalse, reason: '滑竿区必须已生效');
  return chart;
}

Offset _slider(FlexiKlineController chart) => Offset(chart.chartZoomSlideBarRect.center.dx, chart.mainRect.center.dy);

Future<void> _doubleTap(WidgetTester tester, Offset local) async {
  await tester.tapAt(toChartGlobal(tester, local));
  await tester.pump(_gap);
  await tester.tapAt(toChartGlobal(tester, local));
  await tester.pump(_settle);
}

void _enterZoom(FlexiKlineController chart) {
  final from = _slider(chart);
  expect(chart.onChartZoomStart(from), isTrue);
  chart.onChartZoomUpdate(from.dy - 60);
  chart.onChartZoomEnd();
  expect(chart.isChartZooming, isTrue, reason: '前置条件: 已进入缩放态');
}

void main() {
  testWidgets('双击滑竿 => 回调收到滑竿内落点, 框架不改缩放态', (tester) async {
    final positions = <Offset>[];
    final chart = await _arrange(tester, onDoubleTap: positions.add);
    _enterZoom(chart);

    await _doubleTap(tester, _slider(chart));

    expect(positions, [_slider(chart)]);
    expect(chart.isChartZooming, isTrue);
  });

  testWidgets('宿主在回调里按落点退出缩放 => Y 轴复位', (tester) async {
    late final FlexiKlineController chart;
    chart = await _arrange(
      tester,
      onDoubleTap: (position) {
        if (chart.chartZoomSlideBarRect.include(position)) chart.exitChartZoom();
      },
    );
    _enterZoom(chart);

    await _doubleTap(tester, _slider(chart));

    expect(chart.isChartZooming, isFalse);
  });

  testWidgets('双击主区 => 回调收到主区落点', (tester) async {
    final positions = <Offset>[];
    final chart = await _arrange(tester, onDoubleTap: positions.add);
    final target = chart.mainRect.center;

    await _doubleTap(tester, target);

    expect(positions, [target]);
  });

  testWidgets('未设回调 => 单击滑竿不等双击超时, 立即启动 cross', (tester) async {
    final chart = await _arrange(tester);

    await tester.tapAt(toChartGlobal(tester, _slider(chart)));
    await tester.pump();

    expect(chart.isCrossing, isTrue);
  });

  group('默认: 设了回调时单击等双击超时', () {
    testWidgets('单击 => 超时前不启动 cross, 超时后启动', (tester) async {
      final chart = await _arrange(tester, onDoubleTap: (_) {});

      await tester.tapAt(toChartGlobal(tester, chart.mainRect.center));
      await tester.pump();
      expect(chart.isCrossing, isFalse);

      await tester.pump(_settle);
      expect(chart.isCrossing, isTrue);
    });

    testWidgets('双击 => 只回调, 不启动 cross', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add);
      final target = chart.mainRect.center;

      await _doubleTap(tester, target);

      expect(positions, [target]);
      expect(chart.isCrossing, isFalse);
    });
  });

  group('运行中切换 immediateTouchTap', () {
    testWidgets('关闭后恢复等双击超时, 再开启又立即响应, 双击始终可用', (tester) async {
      final positions = <Offset>[];
      final immediate = ValueNotifier(true);
      addTearDown(immediate.dispose);
      final chart = await _arrange(
        tester,
        onDoubleTap: positions.add,
        immediateTouchTapListenable: immediate,
      );
      final target = chart.mainRect.center;

      await tester.tapAt(toChartGlobal(tester, target));
      await tester.pump();
      expect(chart.isCrossing, isTrue, reason: '开启: 立即响应');
      await tester.pump(_settle);
      chart.requestCancelCross();

      immediate.value = false;
      await tester.pump();
      await tester.tapAt(toChartGlobal(tester, target));
      await tester.pump();
      expect(chart.isCrossing, isFalse, reason: '关闭: 等双击超时');
      await tester.pump(_settle);
      expect(chart.isCrossing, isTrue);
      chart.requestCancelCross();
      await _doubleTap(tester, target);
      expect(positions, [target], reason: '关闭后原版识别器仍能派发双击');

      immediate.value = true;
      await tester.pump();
      chart.requestCancelCross();
      positions.clear();
      await tester.tapAt(toChartGlobal(tester, target));
      await tester.pump();
      expect(chart.isCrossing, isTrue, reason: '再次开启: 立即响应');
      await tester.pump(_gap);
      await tester.tapAt(toChartGlobal(tester, target));
      await tester.pump(_settle);
      expect(positions, [target], reason: '再次开启后双击可用');
    });
  });

  group('immediateTouchTap: 单击不等双击超时', () {
    testWidgets('单击 => 立即启动 cross', (tester) async {
      final chart = await _arrange(tester, onDoubleTap: (_) {}, immediateTouchTap: true);

      await tester.tapAt(toChartGlobal(tester, chart.mainRect.center));
      await tester.pump();

      expect(chart.isCrossing, isTrue);
      await tester.pump(_settle);
    });

    testWidgets('双击 => 第一下开 cross, 第二下只回调、不再切换 cross', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);
      final target = chart.mainRect.center;

      await _doubleTap(tester, target);

      expect(positions, [target]);
      expect(chart.isCrossing, isTrue);
    });

    testWidgets('宿主在回调里撤销第一下 => cross 关闭', (tester) async {
      late final FlexiKlineController chart;
      chart = await _arrange(tester, onDoubleTap: (_) => chart.requestCancelCross(), immediateTouchTap: true);

      await _doubleTap(tester, chart.mainRect.center);

      expect(chart.isCrossing, isFalse);
    });

    testWidgets('两下间隔超过 kDoubleTapTimeout => 第二下是单击, 关闭 cross', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);
      final target = toChartGlobal(tester, chart.mainRect.center);

      await tester.tapAt(target);
      await tester.pump(_settle);
      await tester.tapAt(target);
      await tester.pump(_settle);

      expect(positions, isEmpty);
      expect(chart.isCrossing, isFalse);
    });

    testWidgets('第二下拖动 => 不算双击', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);
      final target = toChartGlobal(tester, chart.mainRect.center);

      await tester.tapAt(target);
      await tester.pump(_gap);
      final gesture = await tester.startGesture(target);
      await gesture.moveBy(const Offset(40, 0));
      await gesture.up();
      await tester.pump(_settle);

      expect(positions, isEmpty);
    });

    testWidgets('第二下按住超过 kLongPressTimeout 再就地抬起 => 不算双击', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);
      final target = toChartGlobal(tester, chart.mainRect.center);

      await tester.tapAt(target);
      await tester.pump(_gap);
      final gesture = await tester.startGesture(target);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pump(_settle);

      expect(positions, isEmpty);
    });

    testWidgets('第二下有小于 touch slop 的抖动 => 仍算双击, 不被拖动抢走', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);
      final target = toChartGlobal(tester, chart.mainRect.center);
      expect(chart.isCrossing, isFalse);

      await tester.tapAt(target);
      await tester.pump(_gap);
      expect(chart.isCrossing, isTrue, reason: '前置: 第一下已开十字线, 第二下落点归十字线拖动');
      final gesture = await tester.startGesture(target);
      await gesture.moveBy(const Offset(12, 0));
      await gesture.up();
      await tester.pump(_settle);

      expect(positions, hasLength(1));
    });

    testWidgets('第二下抖动超过 touch slop => 放弃双击, 回到十字线拖动', (tester) async {
      final positions = <Offset>[];
      final chart = await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);
      final target = toChartGlobal(tester, chart.mainRect.center);

      await tester.tapAt(target);
      await tester.pump(_gap);
      final gesture = await tester.startGesture(target);
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(30, 0));
      await gesture.up();
      await tester.pump(_settle);

      expect(positions, isEmpty);
    });

    testWidgets('第一下被指标控件消费 => 连点仍是两次单击, 不算双击', (tester) async {
      final positions = <Offset>[];
      await _arrange(tester, onDoubleTap: positions.add, immediateTouchTap: true);

      await _doubleTap(tester, _hitRect.center);

      expect(positions, isEmpty);
      expect(_indicator.object!.calls, ['tap', 'tap']);
    });
  });
}
