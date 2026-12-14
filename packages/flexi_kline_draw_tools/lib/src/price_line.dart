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
import 'package:flutter/painting.dart';

import 'draw_param.dart';
import 'draw_tools_config.dart';

class PriceLineDrawObject extends DrawObject {
  PriceLineDrawObject(super.overlay, super.config);

  static PriceLineDrawParam get drawParam => DrawToolsConfig.instance.priceLine;

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _linePainter = own(LinePainter(style: () => line.toLineStyle()));

  late final _labelPainter = own(LabelPainter(style: () => (drawParam.priceText ?? ticksTextConfig).toLabelStyle()));

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  bool hitTest(DrawContext context, Offset position, {bool isMove = false}) {
    assertCheck();

    final first = points.firstOrNull?.offset;
    if (first == null) return false;

    final mainRect = context.mainRect;
    if (!mainRect.include(first)) return false;

    final distance = position.distanceToRayLine(
      first,
      Offset(mainRect.right, first.dy),
    );
    return distance <= hitTestMinDistance;
  }

  @override
  void draw(DrawContext context, Canvas canvas, Size size) {
    assertCheck();

    final first = points.firstOrNull?.offset;
    if (first == null) return;
    final mainRect = context.mainRect;
    if (!mainRect.include(first)) {
      context.logi('draw($type), but first:$first not in mainRect.');
      return;
    }

    // 画线
    _linePainter.paint(canvas, [first, Offset(mainRect.right, first.dy)]);

    // 画价值文本区域
    final value = context.dyToValue(first.dy);
    if (value != null) {
      final precision = context.klineData.precision;
      final margin = drawParam.priceTextMargin;
      _labelPainter.paint(
        canvas,
        (value, precision),
        build: () => formatValueTicksText(value, precision: precision),
        anchor: Offset(first.dx + margin.left, first.dy - margin.bottom),
        align: Alignment.bottomLeft,
      );
    }
  }
}
