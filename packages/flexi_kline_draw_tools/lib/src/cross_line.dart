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

class CrossLineDrawObject extends DrawObject {
  CrossLineDrawObject(super.overlay, super.config);

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _linePainter = own(LinePainter(style: () => line.toLineStyle()));

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  bool hitTest(DrawContext context, Offset position, {bool isMove = false}) {
    assertCheck();

    final first = points.firstOrNull?.offset;
    if (first == null) return false;

    final mainRect = context.mainRect;
    if (mainRect.includeDx(first.dx) || mainRect.includeDy(first.dy)) {
      final deviation = isMove ? hitTestMinDistance * 10 : hitTestMinDistance;

      double distance = position.distanceToLine(
        Offset(mainRect.left, first.dy),
        Offset(mainRect.right, first.dy),
      );
      if (distance <= deviation) return true;

      distance = position.distanceToLine(
        Offset(first.dx, mainRect.top),
        Offset(first.dx, mainRect.bottom),
      );
      if (distance <= deviation) return true;
    }
    return false;
  }

  @override
  void draw(DrawContext context, Canvas canvas, Size size) {
    assertCheck();

    final first = points.firstOrNull?.offset;
    if (first == null) return;

    final mainRect = context.mainRect;
    if (mainRect.includeDx(first.dx) || mainRect.includeDy(first.dy)) {
      _linePainter.paintSegments(canvas, [
        Offset(mainRect.left, first.dy),
        Offset(mainRect.right, first.dy),
        Offset(first.dx, mainRect.top),
        Offset(first.dx, mainRect.bottom),
      ]);
    }
  }
}
