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

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/src/vol_ma/vol_ma.dart';
import 'package:flexi_kline_indicators/src/volume/volume.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'indicator_test_context.dart';
import 'recording_canvas.dart';
import 'reference_forward.dart';

const barBottom = 200.0;
const barLongColor = Color(0xFF00AA00);
const barShortColor = Color(0xFFAA0000);
const barTestLength = 120;

/// 固定蜡烛几何与涨跌色, 量越大柱越高(量 / 10 像素, 量 < 5 时高度不足 0.5)。
mixin BarFixedGeometry<T extends Indicator> on PaintObject<T> {
  @override
  double get candleActualWidth => 8;
  @override
  double get candleWidthHalf => 4;
  @override
  double get candleWidth => 6;
  @override
  double get latestCandleDx => 496;
  @override
  Rect get chartRect => const Rect.fromLTRB(0, 0, 800, barBottom);
  @override
  Color get longColor => barLongColor;
  @override
  Color get shortColor => barShortColor;
  @override
  double valueToDy(double value, {bool correct = false}) => barBottom - value.toDouble() / 10;
}

class VolumeBarSubject extends VolumePaintObject<VolumeIndicator> with BarFixedGeometry {}

class VolMaBarSubject extends VolMaPaintObject<VolMaIndicator> with BarFixedGeometry {}

KlineData barTestData(ComputedIndicator? indicator) {
  final data = buildKlineDataFromOhlcv(randomWalkForward(barTestLength));
  if (indicator != null) computeIndicator(indicator, data);
  data.start = 0;
  data.end = data.length;
  return data;
}

/// 按涨跌分组, 逐根还原期望的线段: 顶端 y 由 [top] 决定, 底端是 chartRect.bottom。
({List<double> long, List<double> short}) expectedBars(KlineData data, double Function(double vol) top) {
  final longPoints = <double>[], shortPoints = <double>[];
  for (int i = data.start; i < data.end; i++) {
    final m = data.list[i];
    final dx = 496 - (data.length - 1 - i) * 8.0;
    (m.close >= m.open ? longPoints : shortPoints).addAll([dx, top(m.vol.toDouble()), dx, barBottom]);
  }
  return (long: longPoints, short: shortPoints);
}

void expectBatches(RecordingCanvas canvas, ({List<double> long, List<double> short}) expected, int alpha) {
  expect(canvas.rawPoints, hasLength(2), reason: '涨跌各一批');
  final [long, short] = canvas.rawPoints;
  expect(long.mode, ui.PointMode.lines);
  expect(short.mode, ui.PointMode.lines);
  expect(long.strokeWidth, 6);
  expect(short.strokeWidth, 6);
  expect(long.color, barLongColor.withAlpha(alpha).toARGB32());
  expect(short.color, barShortColor.withAlpha(alpha).toARGB32());
  // drawRawPoints 的坐标是 float32.
  expect(long.points, List<double>.of(Float32List.fromList(expected.long)));
  expect(short.points, List<double>.of(Float32List.fromList(expected.short)));
}
