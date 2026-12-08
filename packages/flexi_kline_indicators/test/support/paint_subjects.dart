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

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/src/ma/ma.dart';
import 'package:flexi_kline_indicators/src/macd/macd.dart';
import 'package:flexi_kline_indicators/src/vol_ma/vol_ma.dart';
import 'package:flexi_kline_indicators/src/volume/volume.dart';
import 'package:flutter/painting.dart';

/// 固定蜡烛几何, 绘制仍走各指标真实的 paint 实现。最新根中心 x=496, 蜡烛宽 8, 值 v 映射到 y = 100 - v。
mixin FixedLineGeometry<T extends Indicator> on PaintObject<T> {
  @override
  double get candleActualWidth => 8;
  @override
  double get candleWidthHalf => 4;
  @override
  double get latestCandleDx => 496;
  @override
  Rect get chartRect => const Rect.fromLTRB(0, 0, 800, 200);
  @override
  double valueToDy(double value, {bool correct = false}) => 100 - value.toDouble();
}

class MASubject extends MAPaintObject<MAIndicator> with FixedLineGeometry {}

/// 图表几何: 800×200 画布, 最新根贴右缘, 值按当前可见区间映射到整个高度。注册表使用。
mixin ChartGeometry<T extends Indicator> on PaintObject<T> {
  @override
  Rect get chartRect => const Rect.fromLTRB(0, 0, 800, 200);
  @override
  double get candleWidth => 6;
  @override
  double get candleSpacing => 2;
  @override
  double get candleActualWidth => 8;
  @override
  double get candleWidthHalf => 4;
  @override
  double get latestCandleDx => 796;
  @override
  Color get longColor => const Color(0xFF00AA00);
  @override
  Color get shortColor => const Color(0xFFAA0000);
  @override
  double valueToDy(double value, {bool correct = false}) {
    final range = computeVisibleMinMax(0, klineData.length);
    if (range == null || range.max == range.min) return 100;
    return 190 - (value - range.min) / (range.max - range.min) * 180;
  }
}

class MAChartSubject extends MAPaintObject<MAIndicator> with ChartGeometry {}

class MACDChartSubject extends MACDPaintObject<MACDIndicator> with ChartGeometry {}

class VolumeChartSubject extends VolumePaintObject<VolumeIndicator> with ChartGeometry {}

class VolMaChartSubject extends VolMaPaintObject<VolMaIndicator> with ChartGeometry {}
