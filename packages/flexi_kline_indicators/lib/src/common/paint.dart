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

import 'dart:ui' show PointMode;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 指标 tips: 富文本左上角锚定 tipsRect, 超宽时在 tipsRect 宽度内换行。
mixin PaintTipsMixin<T extends Indicator> on PaintObject<T> {
  /// 同屏只画一份 tips(常态画最新一根, cross 时画当前一根), 容量 1。
  late final _tipsLabelPainter = own(LabelPainter());
  LabelStyle _tipsStyle = const LabelStyle();

  /// 画 tips, 返回占用的尺寸(含 [padding]), 供编排层累计 tips 区高度。
  ///
  /// [key] 必须完全决定文本: 数值、精度与主题色进 key; indicator 自身的配置不必进,
  /// 声明更新时资源已被 reset。[build] 只在未命中时调用。
  @protected
  Size paintTipsText(
    Canvas canvas,
    Object key, {
    required InlineSpan Function() build,
    required Rect tipsRect,
    required EdgeInsets padding,
  }) {
    // 根样式不带 overflow: TextLayoutCache 见到 ellipsis 会截断首行, tips 要的是换行。
    if (_tipsStyle.padding != padding) _tipsStyle = LabelStyle(padding: padding);
    // padding 随调用传入, 样式走 paintWith; 同一实例跨帧传入时走 identical 快路径。
    return _tipsLabelPainter
        .paintWith(canvas, key, _tipsStyle, build: build, anchor: tipsRect.topLeft, bounds: tipsRect)
        .size;
  }
}

/// 成交量柱: 涨跌各收集到一个 [PointBuffer], 每种颜色一次 drawRawPoints。
/// 零量柱退化为零高度的线段, 不单独画出。
mixin PaintVolumeBarsMixin<T extends Indicator> on PaintObject<T> {
  late final _longBars = own(PointBuffer());
  late final _shortBars = own(PointBuffer());

  /// 柱是线宽为蜡烛宽度的线段, 颜色与线宽在每次提交前赋值; 端帽保持 butt, 否则两端各外延半个柱宽。
  final _barPaint = Paint()..style = PaintingStyle.stroke;

  @protected
  void paintVolumeBars(Canvas canvas, {required int start, required int end, required int alpha}) {
    final list = klineData.list;
    final dyBottom = chartRect.bottom;

    for (var i = start; i < end; i++) {
      final model = list[i];
      final dx = indexToDx(i);
      final dy = valueToDy(model.vol);
      final isLong = model.close >= model.open;
      (isLong ? _longBars : _shortBars).addSegment(dx, dy, dx, dyBottom);
    }

    _barPaint.strokeWidth = candleWidth;
    _longBars.flush(canvas, PointMode.lines, _barPaint..color = longColor.withAlpha(alpha));
    _shortBars.flush(canvas, PointMode.lines, _barPaint..color = shortColor.withAlpha(alpha));
  }
}
