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

/// `GestureConfig.keepCrossAfterLongPress`：长按松手后十字线是否保留。
///
/// 覆盖层级：真实手势经竞技场派发到 controller。不覆盖：真机触摸采样。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(
  symbol: 'LONG-PRESS-KEEP',
  interval: FlexiTimeInterval(1, TimeUnit.minute),
);

const _blank = Offset(300, 240);
const _frame = Duration(milliseconds: 16);
const _settle = Duration(milliseconds: 60);

Future<FlexiKlineController> _pumpChart(WidgetTester tester, {required bool keep}) async {
  final chart = createChartController();
  chart.updateGestureConfig((c) => c.copyWith(keepCrossAfterLongPress: keep));
  chart.switchKlineData(_spec);
  chart.replaceKlineData(
    _spec,
    List.generate(
      20,
      (i) => CandleModel(
        timestamp: 20000 - (19 - i) * 60000,
        open: 100,
        high: 110,
        low: 90,
        close: 105,
        volume: 1000,
      ),
    ),
  );
  await tester.pumpWidget(
    TestApp(
      home: SizedBox(
        width: 400,
        height: 480,
        child: FlexiKlineWidget(
          controller: chart,
          candle: TestCandleIndicator(),
          time: TestTimeIndicator(),
          isTouchDevice: true,
        ),
      ),
    ),
  );
  await pumpUntilChart(
    tester,
    () => chart.isMounted && chart.mainChartWidth > 0 && chart.klineData.isNotEmpty,
    'chart data and layout',
  );
  return chart;
}

Offset _toGlobal(WidgetTester tester, Offset local) {
  final box = tester.renderObject<RenderBox>(find.byKey(const ValueKey('TouchListener')));
  return box.localToGlobal(local);
}

/// 长按开启十字线并松手。
Future<void> _longPressAndRelease(WidgetTester tester, FlexiKlineController chart) async {
  final gesture = await tester.startGesture(_toGlobal(tester, _blank), kind: PointerDeviceKind.touch);
  await tester.pump(const Duration(milliseconds: 600));
  expect(chart.isCrossing, isTrue);
  await gesture.up();
  await tester.pump(_settle);
}

void main() {
  testWidgets('默认: 长按松手后十字线关闭', (tester) async {
    final chart = await _pumpChart(tester, keep: false);
    addTearDown(() => disposeChart(tester, chart));

    await _longPressAndRelease(tester, chart);

    expect(chart.isCrossing, isFalse);
  });

  testWidgets('长按被系统打断(来电等): 与松手一样收尾', (tester) async {
    final chart = await _pumpChart(tester, keep: false);
    addTearDown(() => disposeChart(tester, chart));

    final gesture = await tester.startGesture(_toGlobal(tester, _blank), kind: PointerDeviceKind.touch);
    await tester.pump(const Duration(milliseconds: 600));
    expect(chart.isCrossing, isTrue);
    await gesture.cancel();
    await tester.pump(_settle);

    expect(chart.isCrossing, isFalse);
  });

  testWidgets('开启: 长按松手后保留, 继续拖动跟随, 再次点击关闭', (tester) async {
    final chart = await _pumpChart(tester, keep: true);
    addTearDown(() => disposeChart(tester, chart));

    await _longPressAndRelease(tester, chart);
    expect(chart.isCrossing, isTrue, reason: '松手后保留十字线');

    final beforeDy = chart.crossOffset!.dy;
    final drag = await tester.startGesture(_toGlobal(tester, _blank), kind: PointerDeviceKind.touch);
    for (var i = 0; i < 8; i++) {
      await drag.moveBy(const Offset(0, -5));
      await tester.pump(_frame);
    }
    await drag.up();
    await tester.pump(_settle);
    expect(chart.isCrossing, isTrue);
    expect(chart.crossOffset!.dy, lessThan(beforeDy), reason: '拖动时十字线随手指移动');

    await tester.tapAt(_toGlobal(tester, _blank));
    await tester.pump(_settle);
    expect(chart.isCrossing, isFalse, reason: '再次点击退出');
  });
}
