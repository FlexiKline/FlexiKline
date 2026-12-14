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

/// 已挂载的 Controller 再次 [SettingBinding.mountIndicators] 时(新 Widget 接手), 按上次生效的声明增量同步。
library;

import 'package:decimal/decimal.dart';
import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'AAA', interval: FlexiTimeInterval(1, TimeUnit.day));

const _c0 = ComputedIndicatorKey('c0');
const _c1 = ComputedIndicatorKey('c1');
const _c2 = ComputedIndicatorKey('c2');

List<CandleModel> _candles(int n) => List.generate(
  n,
  (i) => CandleModel(
    timestamp: 1000 + i * 86400000,
    open: Decimal.fromInt(100 + i),
    high: Decimal.fromInt(110 + i),
    low: Decimal.fromInt(90 + i),
    close: Decimal.fromInt(105 + i),
    volume: Decimal.fromInt(1000 + i),
  ),
);

TestComputedIndicator _sub(ComputedIndicatorKey key) => TestComputedIndicator(key: key, autoActivate: true);

void main() {
  testWidgets('再次挂载按新声明同步: 保留的维持激活与 slot, 移除的释放 slot, 新增的激活', (tester) async {
    final scene = ControllerScenario();
    addTearDown(scene.dispose);
    final ctrl = scene.controller;
    await scene.initWithData(_spec, _candles(3), subIndicators: [_sub(_c0), _sub(_c1)]);
    ctrl.flushPendingKlineData();
    await tester.pumpAndSettle();
    final c0Slot = ctrl.getComputedDataIndex(_c0);

    ctrl.mountIndicators(
      candle: TestCandleIndicator(),
      time: TestTimeIndicator(),
      mainIndicators: const [],
      subIndicators: [_sub(_c0), _sub(_c2)],
    );

    expect(ctrl.hasAddedSubIndicator(_c0), isTrue);
    expect(ctrl.getComputedDataIndex(_c0), c0Slot);
    expect(ctrl.hasRegisteredInSub(_c1), isFalse);
    expect(ctrl.getComputedDataIndex(_c1), isNull);
    expect(ctrl.hasAddedSubIndicator(_c2), isTrue);
    expect(ctrl.isMounted, isTrue);
  });
}
