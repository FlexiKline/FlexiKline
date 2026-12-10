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
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';
import '../geometry/segment_clip.dart';

/// 同一画笔的点 / 线段批次, 每帧攒坐标、一次 drawRawPoints 画完。
///
/// 缓冲只增不减, 由持有者跨帧复用: 稳态零分配。
final class PointBuffer implements PaintResource {
  Float32List _data = Float32List(256);
  int _length = 0;

  bool get isEmpty => _length == 0;

  void add(double x, double y) {
    if (_length + 2 > _data.length) _grow();
    _data[_length++] = x;
    _data[_length++] = y;
  }

  /// 一条线段 = 两个点; 配合 [ui.PointMode.lines]。
  void addSegment(double x1, double y1, double x2, double y2) {
    add(x1, y1);
    add(x2, y2);
  }

  /// 沿折线 [points] 按 [dashes] 交替写入实段与空段, 每个实段是一条线段; 配合 [ui.PointMode.lines]。
  ///
  /// 只写与 [bounds] 相交的实段, 耗时随可见长度而非全长增长; 相位跨边延续, [close] 时末点接回首点。
  /// 跨转角的实段拆成两条线段, 转角处没有 join。
  /// [dashes] 为空、含负数或非有限值、总长不为正时不写入; 含非有限坐标的边被跳过。
  void addDashLine(
    List<Offset> points,
    List<double> dashes,
    Rect bounds, {
    bool close = false,
  }) {
    if (points.length < 2 || dashes.isEmpty || dashes.any((d) => !(d >= 0 && d.isFinite))) return;
    // 条目数为奇数时实空每轮翻转, 两轮后才回到起点。
    final count = dashes.length.isEven ? dashes.length : dashes.length * 2;
    final cycle = dashes.fold(0.0, (a, b) => a + b) * (count ~/ dashes.length);
    if (!(cycle > 0 && cycle.isFinite)) return;

    double phase = 0;
    _forEachEdge(points, close, (start, delta, length, _) {
      final range = clipSegment(start, delta, length, bounds);
      if (range != null) {
        final (from, to) = range;
        final ux = delta.dx / length, uy = delta.dy / length;
        // 从覆盖 from 的那一轮起点开始, 屏幕外的部分整轮跳过。
        double pos = from - (phase + from) % cycle;
        for (int i = 0; pos < to; i = (i + 1) % count) {
          final end = pos + dashes[i % dashes.length];
          if (i.isEven && end > from) {
            final lo = math.max(pos, 0.0), hi = math.min(end, length);
            if (hi > lo) addSegment(start.dx + ux * lo, start.dy + uy * lo, start.dx + ux * hi, start.dy + uy * hi);
          }
          pos = end;
        }
      }
      phase = (phase + length) % cycle;
    });
  }

  /// 沿折线 [points] 每隔 [spacing] 写入一个点, 首点必有一个; 配合 [ui.PointMode.points]。
  ///
  /// 只写 [bounds] 内的点, 相位跨边延续, [close] 时末点接回首点。
  /// [spacing] 不为正或非有限时不写入; 含非有限坐标的边被跳过。
  void addDottedLine(
    List<Offset> points,
    double spacing,
    Rect bounds, {
    bool close = false,
  }) {
    if (points.length < 2 || !(spacing > 0 && spacing.isFinite)) return;

    double phase = 0;
    _forEachEdge(points, close, (start, delta, length, last) {
      final range = clipSegment(start, delta, length, bounds);
      if (range != null) {
        final (from, to) = range;
        final ux = delta.dx / length, uy = delta.dy / length;
        double d = (spacing - phase) % spacing;
        if (d < from) d += ((from - d) / spacing).ceil() * spacing;
        // 每条边只取 [0, length), 端点留给下一条边; 不闭合时最后一条边包含末点。
        final withEnd = last && !close;
        for (; d <= to && (d < length || withEnd); d += spacing) {
          add(start.dx + ux * d, start.dy + uy * d);
        }
      }
      phase = (phase + length) % spacing;
    });
  }

  /// 遍历折线的每条有效边: 跳过零长度与含非有限坐标的边; last 标记最后一条有效边。
  static void _forEachEdge(
    List<Offset> points,
    bool close,
    void Function(Offset start, Offset delta, double length, bool last) visit,
  ) {
    final edges = close ? points.length : points.length - 1;
    bool valid(int i) {
      final length = (points[(i + 1) % points.length] - points[i]).distance;
      return length > 0 && length.isFinite && points[i].isFinite;
    }

    var lastValid = edges - 1;
    while (lastValid >= 0 && !valid(lastValid)) {
      lastValid--;
    }
    for (int i = 0; i <= lastValid; i++) {
      if (!valid(i)) continue;
      final start = points[i];
      final delta = points[(i + 1) % points.length] - start;
      visit(start, delta, delta.distance, i == lastValid);
    }
  }

  /// 画完即清空, 下一帧从头攒。
  void flush(Canvas canvas, ui.PointMode mode, Paint paint) {
    if (_length == 0) return;
    canvas.drawRawPoints(mode, Float32List.sublistView(_data, 0, _length), paint);
    _length = 0;
  }

  @override
  void reset() => _length = 0;

  /// 归还缓冲内存; 之后若再 add 会按最小容量重新分配。
  @override
  void dispose() {
    _length = 0;
    _data = Float32List(0);
  }

  void _grow() => _data = Float32List(math.max(256, _data.length * 2))..setAll(0, _data);
}
