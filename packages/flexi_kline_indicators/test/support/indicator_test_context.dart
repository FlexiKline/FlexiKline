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

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';

/// 一根 K 线的 OHLCV 输入。
typedef Ohlcv = ({double o, double h, double l, double c, double v});

/// 基准时间戳与一天毫秒数
const int _baseTs = 1700000000000;
const int _dayMs = 86400000;

/// 由「旧→新」的收盘价列表构造 [KlineData]，每根 K 线用 close 作为 O/H/L/C，volume=0。
/// 适用于仅依赖收盘价的指标（MA/EMA/RSI/ROC/TRIX/MACD 等）。
///
/// [precision] 为交易对价格精度，默认 [defaultPrecision]；见 [buildKlineDataFromOhlcv]。
KlineData buildKlineDataFromCloses(
  List<double> closesOldToNew, {
  int slotCount = 1,
  int? precision,
}) {
  return buildKlineDataFromOhlcv(
    [
      for (final c in closesOldToNew) (o: c, h: c, l: c, c: c, v: 0.0),
    ],
    slotCount: slotCount,
    precision: precision,
  );
}

/// 由「旧→新」的 OHLCV 列表构造 [KlineData]。
/// 适用于依赖高/低/量的指标（WR/CCI/DMI/KDJ/SAR/OBV/VOLUME 等）。
///
/// [precision] 是 `klineData.precision`（宿主按交易对价格精度下发），默认 [defaultPrecision]。
KlineData buildKlineDataFromOhlcv(
  List<Ohlcv> barsOldToNew, {
  int slotCount = 1,
  int? precision,
}) {
  final req = KlineSpec(
    symbol: 'test',
    interval: const FlexiTimeInterval(1, TimeUnit.day),
    precision: precision ?? defaultPrecision,
  );
  final list = <FlexiCandleModel>[];
  for (int i = 0; i < barsOldToNew.length; i++) {
    final b = barsOldToNew[i];
    final candle = CandleModel(
      timestamp: _baseTs + i * _dayMs,
      open: b.o.toString(),
      high: b.h.toString(),
      low: b.l.toString(),
      close: b.c.toString(),
      volume: b.v.toString(),
    );
    list.add(FlexiCandleModel.init(candle: candle, count: slotCount));
  }
  return KlineData(req, list: list);
}

/// 使用指标自己的 [IndicatorCalculator] 计算 [data]。
void computeIndicator(
  ComputedIndicator indicator,
  KlineData data, {
  int dataIndex = 0,
  Range? range,
  bool reset = true,
}) {
  indicator
      .createCalculator(dataIndex)
      .compute(
        data,
        range ?? data.computableRange,
        reset: reset,
      );
}

/// 只提供 [klineData] 与 slot 下标的最小绘制上下文，供 computeVisibleMinMax 这类只读数据的方法挂载
/// PaintObject。其余成员走 noSuchMethod，被意外调用时抛 NoSuchMethodError，用例能及时发现新增的依赖。
///
/// 写法同 volume_data_test.dart 的 `_VolumePaintContext`，多了 `ComputedPaintObject.mount` 要用的
/// `getComputedDataIndex`。
final class FakeIndicatorPaintContext implements PaintContext {
  FakeIndicatorPaintContext(this.klineData, {this.dataIndex = 0});

  @override
  final KlineData klineData;

  final int dataIndex;

  @override
  int? getComputedDataIndex(ComputedIndicatorKey key) => dataIndex;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 用 [indicator] 自己的计算器全量计算 [data]，再挂载它的 PaintObject；返回后可直接调用 computeVisibleMinMax。
///
/// [dataIndex] 要与计算时的槽位一致：`buildKlineData*` 默认 `slotCount: 1`，用 0。
ComputedPaintObject mountComputedPaintObject(ComputedIndicator indicator, KlineData data, {int dataIndex = 0}) {
  computeIndicator(indicator, data, dataIndex: dataIndex);
  final paintObject = indicator.createPaintObject();
  paintObject.mount(indicator, FakeIndicatorPaintContext(data, dataIndex: dataIndex));
  return paintObject;
}
