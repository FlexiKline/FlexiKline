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

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';
import '../geometry/smooth_curve.dart';
import 'point_buffer.dart';
import 'shading.dart';
import 'style_source.dart';

/// 线型。
enum LinePattern { solid, dashed, dotted }

const _defaultDashes = <double>[5, 3];

/// 线的样式: 实线、虚线或点线; 不可变, 按值比较。
///
/// 着色: [color] 与 [gradient] 至少一个不为空, [gradient] 不为空时覆盖 [color], 铺在绘制时的参照矩形上。
/// [belowColor] / [belowGradient] 是分界线下方的着色, 只在绘制时传了 split 才生效(涨跌分色);
/// 分色时线型不变, 只换颜色, 且两侧的渐变只能是 [LinearGradient]。
@immutable
final class LineStyle {
  /// 按 [pattern] 构造, 用于线型来自配置的场景; 与线型无关的参数被忽略, 不参与比较:
  /// [dashes] 只用于虚线(为空时取 `[5, 3]`), [spacing] 只用于点线, [join] 只用于实线, 点线固定为圆点端点。
  /// [smoothness] 对三种线型都有效, 见 [SmoothCurve]。
  const LineStyle({
    required this.pattern,
    this.color,
    this.gradient,
    this.belowColor,
    this.belowGradient,
    this.width = 1,
    List<double>? dashes,
    double? spacing,
    StrokeCap cap = StrokeCap.butt,
    StrokeJoin join = StrokeJoin.miter,
    this.smoothness = 0,
  }) : dashes = pattern == LinePattern.dashed ? dashes ?? _defaultDashes : null,
       spacing = pattern == LinePattern.dotted ? spacing : null,
       cap = pattern == LinePattern.dotted ? StrokeCap.round : cap,
       join = pattern == LinePattern.solid ? join : StrokeJoin.miter,
       assert(color != null || gradient != null),
       assert(smoothness >= 0 && smoothness <= 1);

  const LineStyle.solid({
    Color? color,
    Gradient? gradient,
    Color? belowColor,
    Gradient? belowGradient,
    double width = 1,
    StrokeCap cap = StrokeCap.butt,
    StrokeJoin join = StrokeJoin.miter,
    double smoothness = 0,
  }) : this(
         pattern: LinePattern.solid,
         color: color,
         gradient: gradient,
         belowColor: belowColor,
         belowGradient: belowGradient,
         width: width,
         cap: cap,
         join: join,
         smoothness: smoothness,
       );

  /// 跨转角的虚线段拆成两段, 转角处没有 join。
  const LineStyle.dashed({
    Color? color,
    Gradient? gradient,
    Color? belowColor,
    Gradient? belowGradient,
    double width = 1,
    List<double> dashes = _defaultDashes,
    StrokeCap cap = StrokeCap.butt,
    double smoothness = 0,
  }) : this(
         pattern: LinePattern.dashed,
         color: color,
         gradient: gradient,
         belowColor: belowColor,
         belowGradient: belowGradient,
         width: width,
         dashes: dashes,
         cap: cap,
         smoothness: smoothness,
       );

  /// 点的直径为 [width], 固定为圆点。
  const LineStyle.dotted({
    Color? color,
    Gradient? gradient,
    Color? belowColor,
    Gradient? belowGradient,
    double width = 1,
    double? spacing,
    double smoothness = 0,
  }) : this(
         pattern: LinePattern.dotted,
         color: color,
         gradient: gradient,
         belowColor: belowColor,
         belowGradient: belowGradient,
         width: width,
         spacing: spacing,
         smoothness: smoothness,
       );

  final LinePattern pattern;

  final Color? color;
  final Gradient? gradient;
  final Color? belowColor;
  final Gradient? belowGradient;
  final double width;
  final StrokeCap cap;
  final StrokeJoin join;

  /// 虚线的实段与空段交替长度; 实线与点线为 null。
  ///
  /// 构造时不复制(保持 const): 传入后不要再修改该列表, 否则比较结果与 [LinePainter] 缓存的样式都会失效。
  final List<double>? dashes;

  /// 点线相邻圆心的距离, 为空时取线宽的 3 倍(线宽小于 1 按 1 计); 实线与虚线为 null。
  final double? spacing;

  /// 点与点之间的平滑程度, 取 [0, 1]; 0 为折线。曲线经过每个点, 且不越过相邻点的 y 范围, 见 [SmoothCurve]。
  final double smoothness;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LineStyle &&
          pattern == other.pattern &&
          color == other.color &&
          gradient == other.gradient &&
          belowColor == other.belowColor &&
          belowGradient == other.belowGradient &&
          width == other.width &&
          cap == other.cap &&
          join == other.join &&
          listEquals(dashes, other.dashes) &&
          spacing == other.spacing &&
          smoothness == other.smoothness;

  @override
  int get hashCode => Object.hash(
    pattern,
    color,
    gradient,
    belowColor,
    belowGradient,
    width,
    cap,
    join,
    dashes == null ? null : Object.hashAll(dashes!),
    spacing,
    smoothness,
  );

  /// 派生变体, 经主构造按线型重新归一。参数为 null 表示沿用原值, 因此不能借此清除可空字段。
  ///
  /// 沿用的是已归一的值: 实线或点线换成虚线时 [dashes] 取默认值; 点线换成其他线型时 [cap] 仍是圆头,
  /// 需要时一并传入。
  LineStyle copyWith({
    LinePattern? pattern,
    Color? color,
    Gradient? gradient,
    Color? belowColor,
    Gradient? belowGradient,
    double? width,
    List<double>? dashes,
    double? spacing,
    StrokeCap? cap,
    StrokeJoin? join,
    double? smoothness,
  }) => LineStyle(
    pattern: pattern ?? this.pattern,
    color: color ?? this.color,
    gradient: gradient ?? this.gradient,
    belowColor: belowColor ?? this.belowColor,
    belowGradient: belowGradient ?? this.belowGradient,
    width: width ?? this.width,
    dashes: dashes ?? this.dashes,
    spacing: spacing ?? this.spacing,
    cap: cap ?? this.cap,
    join: join ?? this.join,
    smoothness: smoothness ?? this.smoothness,
  );
}

/// 画折线、平滑曲线或一组独立线段, 跨帧持有 Paint、shader、坐标缓冲与 Path, 稳态零分配;
/// 平滑的虚线与点线除外, 每帧按曲线切出新的点。
///
/// [paint] 画一条连续折线, 实线转角有 join, 样式的 smoothness 大于 0 时画经过各点的平滑曲线; [paintSegments] 画互不相连的线段(网格线、十字线、中间留空的价格线),
/// 全部线段一次提交。
///
/// 样式由构造时的 style 在首次绘制时取值, [reset] 后的下一次绘制重新取值; 取到 null 时不画,
/// 取到的样式与上次相等时继续复用 Paint 与 shader。样式随数据逐帧变化时用 `...With` 系列;
/// 一个实例只走其中一种, 交替使用会让缓存反复重建。
///
/// 虚线和点线只计算 bounds 内的部分, 坐标远在画布外时耗时也只随可见长度增长; bounds 为空时取当前裁剪区,
/// 两种情况都按线宽外扩, 避免边缘的线段被截掉一半。渐变与分色铺在 shaderRect 上, 为空时依次取 bounds、裁剪区。
final class LinePainter implements PaintResource {
  LinePainter({LineStyle? Function()? style}) : _source = StyleSource(style);

  final StyleSource<LineStyle> _source;
  final _paint = Paint()..style = PaintingStyle.stroke;
  final _shading = Shading();
  final _points = PointBuffer();
  final _path = Path();

  /// [paintSegments] 逐段切虚线、点线时复用的两点列表, 不为每条线段分配。
  final _pair = [Offset.zero, Offset.zero];

  /// 已写进 [_paint] 的样式。
  LineStyle? _applied;

  /// 用构造时的 style 沿 [points] 画一条折线或平滑曲线; [close] 时末点以直线接回首点, 传 [split] 时按样式的下方着色分色。
  void paint(
    Canvas canvas,
    List<Offset> points, {
    bool close = false,
    Rect? bounds,
    Rect? shaderRect,
    double? split,
  }) {
    assert(_source.hasResolver, 'LinePainter.paint needs a style function; use paintWith instead.');
    final style = _source.value;
    if (style != null) _paintLine(canvas, points, style, close, bounds, shaderRect, split);
  }

  /// 用 [style] 沿 [points] 画线, 与上次相等时复用 Paint 与 shader; 其余参数同 [paint]。
  void paintWith(
    Canvas canvas,
    List<Offset> points,
    LineStyle style, {
    bool close = false,
    Rect? bounds,
    Rect? shaderRect,
    double? split,
  }) => _paintLine(canvas, points, style, close, bounds, shaderRect, split);

  /// 用构造时的 style 画一组独立线段: [points] 两两一组, 每组一条线段, 末尾落单的点被忽略; 其余参数同 [paint]。
  ///
  /// 线段之间没有 join, 虚线与点线的相位在每条线段起点重新开始。
  void paintSegments(
    Canvas canvas,
    List<Offset> points, {
    Rect? bounds,
    Rect? shaderRect,
    double? split,
  }) {
    assert(_source.hasResolver, 'LinePainter.paintSegments needs a style function; use paintSegmentsWith instead.');
    final style = _source.value;
    if (style != null) _paintSegments(canvas, points, style, bounds, shaderRect, split);
  }

  /// 用 [style] 画 [paintSegments] 的线段, 与上次相等时复用 Paint 与 shader。
  void paintSegmentsWith(
    Canvas canvas,
    List<Offset> points,
    LineStyle style, {
    Rect? bounds,
    Rect? shaderRect,
    double? split,
  }) => _paintSegments(canvas, points, style, bounds, shaderRect, split);

  void _paintSegments(
    Canvas canvas,
    List<Offset> points,
    LineStyle style,
    Rect? bounds,
    Rect? shaderRect,
    double? split,
  ) {
    if (points.length < 2) return;
    _prepare(canvas, style, shaderRect ?? bounds, split);
    switch (style.pattern) {
      case LinePattern.solid:
        for (var i = 0; i + 1 < points.length; i += 2) {
          final a = points[i], b = points[i + 1];
          _points.addSegment(a.dx, a.dy, b.dx, b.dy);
        }
        _points.flush(canvas, ui.PointMode.lines, _paint);
      case LinePattern.dashed:
        final visible = _visible(canvas, bounds, style.width);
        for (var i = 0; i + 1 < points.length; i += 2) {
          _pair[0] = points[i];
          _pair[1] = points[i + 1];
          _points.addDashLine(_pair, style.dashes!, visible);
        }
        _points.flush(canvas, ui.PointMode.lines, _paint);
      case LinePattern.dotted:
        final visible = _visible(canvas, bounds, style.width);
        final step = _dotSpacing(style);
        for (var i = 0; i + 1 < points.length; i += 2) {
          _pair[0] = points[i];
          _pair[1] = points[i + 1];
          _points.addDottedLine(_pair, step, visible);
        }
        _points.flush(canvas, ui.PointMode.points, _paint);
    }
  }

  void _paintLine(
    Canvas canvas,
    List<Offset> points,
    LineStyle style,
    bool close,
    Rect? bounds,
    Rect? shaderRect,
    double? split,
  ) {
    if (points.length < 2) return;
    _prepare(canvas, style, shaderRect ?? bounds, split);
    switch (style.pattern) {
      case LinePattern.solid:
        final smoothness = style.smoothness;
        if (points.length == 2 && !close) {
          canvas.drawLine(points[0], points[1], _paint);
        } else if (smoothness == 0) {
          _path
            ..reset()
            ..addPolygon(points, close);
          canvas.drawPath(_path, _paint);
        } else {
          _path.reset();
          SmoothCurve.addTo(_path, points, smoothness);
          if (close) _path.close();
          canvas.drawPath(_path, _paint);
        }
      case LinePattern.dashed:
        final vertices = SmoothCurve.flatten(points, style.smoothness);
        _points.addDashLine(
          vertices,
          style.dashes!,
          _visible(canvas, bounds, style.width),
          close: close,
        );
        _points.flush(canvas, ui.PointMode.lines, _paint);
      case LinePattern.dotted:
        final vertices = SmoothCurve.flatten(points, style.smoothness);
        _points.addDottedLine(
          vertices,
          _dotSpacing(style),
          _visible(canvas, bounds, style.width),
          close: close,
        );
        _points.flush(canvas, ui.PointMode.points, _paint);
    }
  }

  /// 样式变化时更新 Paint 与着色, 再按参照矩形与分界线设置 shader。
  void _prepare(Canvas canvas, LineStyle style, Rect? shaderRect, double? split) {
    final applied = _applied;
    if (!identical(style, applied)) {
      _applied = style;
      // 值相等也换成新实例: 调用方之后持续传它时走 identical 快路径。
      if (style != applied) {
        _paint
          ..strokeWidth = style.width
          ..strokeCap = style.cap
          ..strokeJoin = style.join;
        _shading.update(style.color, style.gradient, style.belowColor, style.belowGradient);
      }
    }
    _shading.apply(_paint, canvas, shaderRect, split);
  }

  static double _dotSpacing(LineStyle style) => style.spacing ?? math.max(style.width, 1.0) * 3;

  static Rect _visible(Canvas canvas, Rect? bounds, double width) =>
      (bounds ?? canvas.getLocalClipBounds()).inflate(width);

  /// 样式过期, 下次 [paint] 重新取值; 清空缓冲与 Path, Paint 与 shader 留到取值后比较。
  @override
  void reset() {
    _source.invalidate();
    _points.reset();
    _path.reset();
  }

  /// 归还缓冲内存并丢弃 shader; 之后仍可继续使用, 会按最小容量重新分配。
  @override
  void dispose() {
    _source.invalidate();
    _applied = null;
    _shading.reset();
    _points.dispose();
    _path.reset();
  }
}
