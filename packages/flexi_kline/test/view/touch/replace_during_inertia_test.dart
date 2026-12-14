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

/// 惯性平移进行中整段替换数据: 复位偏移时打断惯性, 停在初始位置。
///
/// 经真实手势 → 惯性动画; **未经真机验证**。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'REPLACE-INERTIA', interval: FlexiTimeInterval(1, TimeUnit.minute));

void main() {
  testWidgets('惯性中整段替换: 打断惯性, 停在初始位置', (tester) async {
    final scene = await pumpChartInListView(tester, spec: _spec, candles: genFlatCandleList(count: 2000));
    addTearDown(() => disposeChart(tester, scene.chart));
    final chart = scene.chart;
    final initial = chart.getInitPaintDxOffset();

    final gesture = await tester.startGesture(
      toChartGlobal(tester, const Offset(100, 240)),
      kind: PointerDeviceKind.touch,
    );
    final at = await movePointers(tester, [gesture], unit: const Offset(40, 0), steps: 7);
    await gesture.up(timeStamp: at);
    for (var i = 0; i < 5; i++) {
      await tester.pump(chartGestureFrame);
    }
    final offset = chart.paintDxOffset;
    await tester.pump(chartGestureFrame);
    expect(chart.paintDxOffset, greaterThan(offset), reason: '前置: 惯性仍在推进');

    chart.replaceKlineData(_spec, genFlatCandleList(count: 2000));
    await tester.pump(chartGestureFrame);
    expect(chart.paintDxOffset, initial);

    await tester.pump(const Duration(seconds: 2));
    expect(chart.paintDxOffset, initial, reason: '惯性已被打断, 不再从初始位置继续滑动');
  });
}
