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

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';
import '../geometry/smooth_curve.dart';
import 'shading.dart';
import 'style_source.dart';

/// 填充的样式; 不可变, 按值比较。
///
/// 着色: [color] 与 [gradient] 至少一个不为空, [gradient] 不为空时覆盖 [color], 铺在绘制时的参照矩形上。
/// [belowColor] / [belowGradient] 是分界线下方的着色, 只在绘制时传了 split 才生效(涨跌分色),
/// 两侧的渐变只能是 [LinearGradient]。
@immutable
final class AreaStyle {
  const AreaStyle({
    this.color,
    this.gradient,
    this.belowColor,
    this.belowGradient,
    this.smoothness = 0,
  }) : assert(color != null || gradient != null),
       assert(smoothness >= 0 && smoothness <= 1);

  final Color? color;
  final Gradient? gradient;
  final Color? belowColor;
  final Gradient? belowGradient;

  /// 边沿点与点之间的平滑程度, 取 [0, 1]; 0 为折线。与描边的 [LineStyle.smoothness] 取相同值时填充贴合线,
  /// 见 [SmoothCurve]。多边形不受影响。
  final double smoothness;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AreaStyle &&
          color == other.color &&
          gradient == other.gradient &&
          belowColor == other.belowColor &&
          belowGradient == other.belowGradient &&
          smoothness == other.smoothness;

  @override
  int get hashCode => Object.hash(color, gradient, belowColor, belowGradient, smoothness);

  /// 派生变体。参数为 null 表示沿用原值, 因此不能借此清除 [color] / [gradient] / [belowColor] / [belowGradient]。
  AreaStyle copyWith({
    Color? color,
    Gradient? gradient,
    Color? belowColor,
    Gradient? belowGradient,
    double? smoothness,
  }) => AreaStyle(
    color: color ?? this.color,
    gradient: gradient ?? this.gradient,
    belowColor: belowColor ?? this.belowColor,
    belowGradient: belowGradient ?? this.belowGradient,
    smoothness: smoothness ?? this.smoothness,
  );
}

/// 只填充不描边, 跨帧持有 Paint、shader 与 Path。
///
/// 样式由构造时的 style 在首次绘制时取值, [reset] 后的下一次绘制重新取值; 取到 null 时不画,
/// 取到的样式与上次相等时继续复用 Paint 与 shader。样式随数据逐帧变化时用 `...With` 系列;
/// 一个实例只走其中一种, 交替使用会让缓存反复重建。
///
/// 不裁剪几何, 交给光栅化按裁剪区处理。渐变与分色铺在 shaderRect 上, 为空时取裁剪区。
final class AreaPainter implements PaintResource {
  AreaPainter({AreaStyle? Function()? style}) : _source = StyleSource(style);

  final StyleSource<AreaStyle> _source;
  final _paint = Paint();
  final _shading = Shading();
  final _path = Path();

  /// 已写进 [_paint] 的样式。
  AreaStyle? _applied;

  /// 沿 [points] 的边(按样式为折线或平滑曲线)向水平线 y = [baseline] 投影围成的区域: 末点竖直落到基准线, 沿基准线回到首点下方。
  ///
  /// 少于 2 个点时不画; 传 [split] 时按样式的下方着色分色。
  void paintToBaseline(
    Canvas canvas,
    List<Offset> points,
    double baseline, {
    Rect? shaderRect,
    double? split,
  }) {
    final style = _resolve();
    if (style != null) {
      paintToBaselineWith(
        canvas,
        points,
        baseline,
        style,
        shaderRect: shaderRect,
        split: split,
      );
    }
  }

  /// [upper] 从左到右、[lower] 从右到左围成的带; 两条线的点数与横坐标不要求对齐, 任一条为空时不画。
  void paintBand(
    Canvas canvas,
    List<Offset> upper,
    List<Offset> lower, {
    Rect? shaderRect,
    double? split,
  }) {
    final style = _resolve();
    if (style != null) {
      paintBandWith(
        canvas,
        upper,
        lower,
        style,
        shaderRect: shaderRect,
        split: split,
      );
    }
  }

  /// 闭合多边形, 少于 2 个点时不画; 边始终是直线, 不受 smoothness 影响。
  void paintPolygon(
    Canvas canvas,
    List<Offset> points, {
    Rect? shaderRect,
    double? split,
  }) {
    final style = _resolve();
    if (style != null) {
      paintPolygonWith(
        canvas,
        points,
        style,
        shaderRect: shaderRect,
        split: split,
      );
    }
  }

  /// 用 [style] 画 [paintToBaseline] 的区域。
  void paintToBaselineWith(
    Canvas canvas,
    List<Offset> points,
    double baseline,
    AreaStyle style, {
    Rect? shaderRect,
    double? split,
  }) {
    if (points.length < 2) return;
    _path.reset();
    _addEdge(points, style.smoothness);
    _path
      ..lineTo(points.last.dx, baseline)
      ..lineTo(points.first.dx, baseline)
      ..close();
    _fill(canvas, style, shaderRect, split);
  }

  /// 用 [style] 画 [paintBand] 的带。
  void paintBandWith(
    Canvas canvas,
    List<Offset> upper,
    List<Offset> lower,
    AreaStyle style, {
    Rect? shaderRect,
    double? split,
  }) {
    if (upper.isEmpty || lower.isEmpty) return;
    _path.reset();
    _addEdge(upper, style.smoothness);
    if (style.smoothness == 0) {
      for (var i = lower.length - 1; i >= 0; i--) {
        _path.lineTo(lower[i].dx, lower[i].dy);
      }
    } else {
      SmoothCurve.addTo(
        _path,
        lower,
        style.smoothness,
        connect: true,
        reverse: true,
      );
    }
    _path.close();
    _fill(canvas, style, shaderRect, split);
  }

  /// 用 [style] 画 [paintPolygon] 的多边形。
  void paintPolygonWith(
    Canvas canvas,
    List<Offset> points,
    AreaStyle style, {
    Rect? shaderRect,
    double? split,
  }) {
    if (points.length < 2) return;
    _path
      ..reset()
      ..addPolygon(points, true);
    _fill(canvas, style, shaderRect, split);
  }

  /// 以 moveTo 首点起笔的边沿: 折线或平滑曲线。
  void _addEdge(List<Offset> points, double smoothness) {
    if (smoothness == 0) {
      _path.addPolygon(points, false);
    } else {
      SmoothCurve.addTo(_path, points, smoothness);
    }
  }

  AreaStyle? _resolve() {
    assert(_source.hasResolver, 'AreaPainter needs a style function; use the ...With methods instead.');
    return _source.value;
  }

  void _fill(Canvas canvas, AreaStyle style, Rect? shaderRect, double? split) {
    final applied = _applied;
    if (!identical(style, applied)) {
      _applied = style;
      // 值相等也换成新实例: 调用方之后持续传它时走 identical 快路径。
      if (style != applied) _shading.update(style.color, style.gradient, style.belowColor, style.belowGradient);
    }
    _shading.apply(_paint, canvas, shaderRect, split);
    canvas.drawPath(_path, _paint);
  }

  /// 样式过期, 下次绘制重新取值; 清空 Path, Paint 与 shader 留到取值后比较。
  @override
  void reset() {
    _source.invalidate();
    _path.reset();
  }

  /// 丢弃 shader 与已用的样式; 之后仍可继续使用。
  @override
  void dispose() {
    _source.invalidate();
    _applied = null;
    _shading.reset();
    _path.reset();
  }
}
