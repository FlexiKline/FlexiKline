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

import '../foundation/paint_resource.dart';
import 'point_buffer.dart';

const _defaultDashes = <double>[5, 3];

/// 按线型沿折线画线, 跨帧持有坐标缓冲与 Path, 稳态零分配; 不修改传入的 [Paint]。
///
/// 虚线和点线只计算 `bounds` 内的部分, 坐标远在画布外时耗时也只随可见长度增长。`bounds` 为画布
/// 局部坐标, 为空时取当前裁剪区; 两种情况都按线宽外扩, 避免边缘的线段被截掉一半。
/// 同一画笔的多条虚线要合并成一次提交时, 直接用 [PointBuffer.addDashLine]。
final class LinePainter implements PaintResource {
  final _segments = PointBuffer();
  final _dots = PointBuffer();
  final _path = Path();

  /// 沿 [points] 画实线, 转角带 join; 多于两个点时走 drawPath, 描边还是填充由 [Paint.style] 决定。
  void paintSolid(Canvas canvas, List<Offset> points, Paint paint, {bool close = false}) {
    if (points.length < 2) return;
    if (points.length == 2 && !close) {
      canvas.drawLine(points[0], points[1], paint);
    } else {
      _path
        ..reset()
        ..addPolygon(points, close);
      canvas.drawPath(_path, paint);
    }
  }

  /// 沿 [points] 画虚线, [dashes] 为实段与空段的交替长度, 为空时取 `[5, 3]`。
  ///
  /// 全部实段一次 drawRawPoints 画完, 端点样式取 [Paint.strokeCap]; 跨转角的实段拆成两段,
  /// 转角处没有 join。
  void paintDash(
    Canvas canvas,
    List<Offset> points,
    Paint paint, {
    List<double>? dashes,
    bool close = false,
    Rect? bounds,
  }) {
    if (points.length < 2) return;
    _segments.addDashLine(points, dashes ?? _defaultDashes, _visible(canvas, bounds, paint), close: close);
    _segments.flush(canvas, ui.PointMode.lines, paint);
  }

  /// 沿 [points] 每隔 [spacing] 画一个点, [spacing] 为相邻圆心的距离, 为空时取线宽的 3 倍(线宽小于 1 按 1 计)。
  ///
  /// 点的直径为线宽, [Paint.strokeCap] 为 round 时是圆点, 否则是方点。
  void paintDotted(
    Canvas canvas,
    List<Offset> points,
    Paint paint, {
    double? spacing,
    bool close = false,
    Rect? bounds,
  }) {
    if (points.length < 2) return;
    final step = spacing ?? math.max(paint.strokeWidth, 1.0) * 3;
    _dots.addDottedLine(points, step, _visible(canvas, bounds, paint), close: close);
    _dots.flush(canvas, ui.PointMode.points, paint);
  }

  static Rect _visible(Canvas canvas, Rect? bounds, Paint paint) =>
      (bounds ?? canvas.getLocalClipBounds()).inflate(paint.strokeWidth);

  @override
  void reset() {
    _segments.reset();
    _dots.reset();
    _path.reset();
  }

  /// 归还缓冲内存; 之后仍可继续使用, 会按最小容量重新分配。
  @override
  void dispose() {
    _segments.dispose();
    _dots.dispose();
    _path.reset();
  }
}
