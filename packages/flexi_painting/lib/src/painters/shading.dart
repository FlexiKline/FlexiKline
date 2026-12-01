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

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// 着色时 Paint 的颜色: 用 shader 时取不透明, 不让颜色的透明度叠加到渐变上。
const _opaque = Color(0xFF000000);

/// 把纯色、渐变与分界线下方的着色写进 Paint, 参照矩形与分界线不变时复用 shader。
///
/// 只有设置了下方着色且调用时传了 split 才分色: 以 y = split 为界, 上方按上方着色、下方按下方着色铺开,
/// 合成一个在分界处颜色突变的竖直渐变, 描边或填充只需提交一次。
final class Shading {
  Color _color = _opaque;
  Gradient? _gradient;

  /// 分色时上下两侧的竖直渐变; 没有下方着色时为 null。
  LinearGradient? _above;
  LinearGradient? _below;

  Shader? _shader;
  Rect? _rect;
  double? _split;

  /// 换一组着色; 之前的 shader 作废。
  ///
  /// [color] 与 [gradient] 至少一个不为空(由样式的构造保证); 设置了下方着色时, 两侧的渐变只能是 [LinearGradient]。
  void update(Color? color, Gradient? gradient, Color? belowColor, Gradient? belowGradient) {
    _color = color ?? _opaque;
    _gradient = gradient;
    if (belowColor == null && belowGradient == null) {
      _above = _below = null;
    } else {
      _above = _linear(gradient, color);
      _below = _linear(belowGradient, belowColor);
    }
    reset();
  }

  /// 写入 [paint] 的 color 与 shader; [rect] 为空时取 [canvas] 的裁剪区, 只在需要 shader 时读取。
  void apply(Paint paint, Canvas canvas, Rect? rect, double? split) {
    final above = _above, below = _below, gradient = _gradient;
    if (split != null && above != null && below != null) {
      final area = rect ?? canvas.getLocalClipBounds();
      if (_shader == null || _split != split || _rect != area) {
        _shader = _splitShader(above, below, area, split);
        _rect = area;
        _split = split;
      }
      paint
        ..color = _opaque
        ..shader = _shader;
    } else if (gradient != null) {
      final area = rect ?? canvas.getLocalClipBounds();
      if (_shader == null || _split != null || _rect != area) {
        _shader = gradient.createShader(area);
        _rect = area;
        _split = null;
      }
      paint
        ..color = _opaque
        ..shader = _shader;
    } else {
      paint
        ..shader = null
        ..color = _color;
    }
  }

  /// 丢弃 shader, 下次 [apply] 重建; 着色本身保留。
  void reset() {
    _shader = null;
    _rect = null;
    _split = null;
  }

  static LinearGradient _linear(Gradient? gradient, Color? color) {
    assert(gradient == null || gradient is LinearGradient, 'Split shading only supports LinearGradient: $gradient');
    if (gradient is LinearGradient) return gradient;
    return LinearGradient(colors: [color!, color]);
  }
}

/// 上方 [above] 铺在 [rect.top, split]、下方 [below] 铺在 [split, rect.bottom] 的竖直渐变, 分界处颜色突变。
///
/// 只取两个渐变的颜色、stops 与 begin、end 的竖直分量; 横向分量、tileMode 与 transform 被忽略。
/// split 在 [rect] 之外时只剩一侧, 那一侧仍铺在它到 split 的整段上, 分界线移出时颜色不跳变。
Shader _splitShader(LinearGradient above, LinearGradient below, Rect rect, double split) {
  final top = math.min(rect.top, split);
  final bottom = math.max(rect.bottom, split);
  if (!(bottom > top)) return above.createShader(rect);

  final colors = <Color>[];
  final ys = <double>[];
  _appendSpan(above, rect.top, split, colors, ys);
  _appendSpan(below, split, rect.bottom, colors, ys);
  final height = bottom - top;
  return ui.Gradient.linear(
    Offset(rect.left, top),
    Offset(rect.left, bottom),
    colors,
    [for (final y in ys) (y - top) / height],
  );
}

/// 把 [gradient] 铺在 [y0, y1] 上的颜色写入 [colors] 与 [ys]: 两端各一个 stop, 中间是落在区间内的原 stop。
void _appendSpan(LinearGradient gradient, double y0, double y1, List<Color> colors, List<double> ys) {
  if (!(y1 > y0)) return;
  final begin = gradient.begin.resolve(TextDirection.ltr).y;
  final end = gradient.end.resolve(TextDirection.ltr).y;
  final from = y0 + (begin + 1) / 2 * (y1 - y0);
  final to = y0 + (end + 1) / 2 * (y1 - y0);

  final source = gradient.colors;
  final stops = gradient.stops;
  final n = source.length;
  var positions = [
    for (var i = 0; i < n; i++) from + (stops?[i] ?? (n == 1 ? 0.0 : i / (n - 1))) * (to - from),
  ];
  var palette = source;
  if (to < from) {
    positions = positions.reversed.toList();
    palette = source.reversed.toList();
  }

  Color colorAt(double y) {
    if (y <= positions.first) return palette.first;
    if (y >= positions.last) return palette.last;
    for (var i = 1; i < n; i++) {
      if (y <= positions[i]) {
        final span = positions[i] - positions[i - 1];
        final t = span > 0 ? (y - positions[i - 1]) / span : 1.0;
        return Color.lerp(palette[i - 1], palette[i], t)!;
      }
    }
    return palette.last;
  }

  colors.add(colorAt(y0));
  ys.add(y0);
  for (var i = 0; i < n; i++) {
    if (positions[i] > y0 && positions[i] < y1) {
      colors.add(palette[i]);
      ys.add(positions[i]);
    }
  }
  colors.add(colorAt(y1));
  ys.add(y1);
}
