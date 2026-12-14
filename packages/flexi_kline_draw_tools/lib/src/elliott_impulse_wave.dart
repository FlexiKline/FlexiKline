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

import 'dart:ui';

import 'package:flexi_kline/flexi_kline.dart';

class ElliottImpulseWaveDrawObject extends DrawObject {
  ElliottImpulseWaveDrawObject(super.overlay, super.config);

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _linePainter = own(LinePainter(style: () => line.toLineStyle()));

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  bool hitTest(DrawContext context, Offset position, {bool isMove = false}) {
    assertCheck();
    return super.hitTest(context, position, isMove: isMove);
  }

  @override
  void draw(DrawContext context, Canvas canvas, Size size) {
    assertCheck();

    Point? last;
    for (final point in points) {
      if (point?.offset.isFinite == true && last != null) {
        // 画线
        _linePainter.paint(canvas, [last.offset, point!.offset]);
      }
      last = point;
    }
  }
}
