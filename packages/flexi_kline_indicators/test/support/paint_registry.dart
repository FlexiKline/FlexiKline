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

// 全部指标的绘制注册表: 契约用例共用同一份默认配置与挂载方式。

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';
import 'package:flutter/painting.dart';

import 'indicator_test_context.dart';
import 'paint_subjects.dart';
import 'recording_canvas.dart';
import 'reference_forward.dart';

const registryLength = 120;
const registrySize = Size(800, 200);

/// 一次挂载后的绘制入口, 闭包已捕获具体的指标与绘制对象类型。
typedef Bound = ({
  int paintStart,
  int paintEnd,
  void Function(Canvas canvas, int start, int end) paint,
  double Function(Canvas canvas) yAxisTicks,
  Size? Function(Canvas canvas, FlexiCandleModel model) tips,
});

/// 同时提供 theme 与 settingConfig 的上下文: 绘制与 tips 都要读取的成员在这里补齐, 其余成员不被访问。
final class RegistryContext implements PaintContext {
  RegistryContext(this.klineData);

  @override
  KlineData klineData;

  @override
  final FakeTheme theme = FakeTheme();

  @override
  final SettingConfig settingConfig = const SettingConfig();

  @override
  int? getComputedDataIndex(ComputedIndicatorKey key) => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Bound _bind<T extends Indicator>(PaintObject<T> object, T indicator, KlineData data) {
  // ignore: invalid_use_of_protected_member
  object.mount(indicator, RegistryContext(data));
  return (
    paintStart: object.paintStart,
    paintEnd: object.paintEnd,
    paint: (canvas, start, end) => object.paint(canvas, registrySize, start: start, end: end),
    // ignore: invalid_use_of_protected_member
    yAxisTicks: (canvas) => object.paintYAxisTicks(canvas, registrySize),
    tips: (canvas, model) => object.paintTips(canvas, model: model, tipsRect: const Rect.fromLTWH(0, 0, 800, 100)),
  );
}

/// 注册表中的一个指标: 默认配置的工厂, 以及绑定到数据上的方法。
typedef PaintSubject = ({
  String name,
  Indicator Function() indicator,
  Bound Function(Indicator indicator, KlineData data) bind,
});

final paintSubjects = <PaintSubject>[
  (name: 'MA', indicator: () => MAIndicator(), bind: (i, d) => _bind(MAChartSubject(), i as MAIndicator, d)),
  (name: 'MACD', indicator: () => MACDIndicator(), bind: (i, d) => _bind(MACDChartSubject(), i as MACDIndicator, d)),
  (
    name: 'VOLUME',
    indicator: () => VolumeIndicator(),
    bind: (i, d) => _bind(VolumeChartSubject(), i as VolumeIndicator, d),
  ),
  (
    name: 'VOL_MA',
    indicator: () => VolMaIndicator(),
    bind: (i, d) => _bind(VolMaChartSubject(), i as VolMaIndicator, d),
  ),
];

/// 注册表的默认行情, 已按指标计算好结果并铺满全部数据。
KlineData registryData(Indicator indicator) {
  final data = buildKlineDataFromOhlcv(randomWalkForward(registryLength));
  if (indicator is ComputedIndicator) computeIndicator(indicator, data);
  data.start = 0;
  data.end = data.length;
  return data;
}
