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

import 'package:flutter/painting.dart';

/// 按 [shape] 在 [rect] 上的内轮廓裁切; 圆角矩形与正圆走 clipRRect, 与各自 getInnerPath 的几何相同。
void clipShape(Canvas canvas, ShapeBorder shape, Rect rect) {
  switch (shape) {
    case RoundedRectangleBorder(:final borderRadius, :final side):
      canvas.clipRRect(borderRadius.resolve(TextDirection.ltr).toRRect(rect).deflate(side.strokeInset));
    case CircleBorder(eccentricity: 0, :final side):
      final radius = rect.shortestSide / 2 - side.strokeInset;
      final circle = Rect.fromCircle(center: rect.center, radius: radius);
      canvas.clipRRect(RRect.fromRectAndRadius(circle, Radius.circular(radius)));
    default:
      canvas.clipPath(shape.getInnerPath(rect, textDirection: TextDirection.ltr));
  }
}
