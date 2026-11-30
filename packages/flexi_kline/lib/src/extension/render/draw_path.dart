import 'dart:ui';

import '../../config/line_config/line_config.dart';
import '../../constant.dart';
import '../style_ext.dart';
import 'types.dart';

/// Came from [flutter_path_drawing](https://github.com/dnfield/flutter_path_drawing) library.
/// Creates a new path that is drawn from the segments of `source`.
///
/// Dash intervals are controled by the `dashArray` - see [CircularIntervalList]
/// for examples.
///
/// `dashOffset` specifies an initial starting point for the dashing.
///
/// 给定 [bounds] 时只切与其相交的部分, 耗时随可见长度而非全长增长, 虚线相位不变。
///
/// Passing a `source` that is an empty path will return an empty path.
Path dashPath(
  Path source, {
  required CircularIntervalList<double> dashArray,
  DashOffset? dashOffset,
  Rect? bounds,
}) {
  final dest = Path();
  final cycle = dashArray._phaseCycle;
  if (!cycle.isFinite || cycle <= 0) return dest;

  for (final metric in source.computeMetrics()) {
    final length = metric.length;
    if (!length.isFinite) continue;
    final ranges = bounds == null ? [(0.0, length)] : _visibleRanges(metric, bounds, cycle);
    double distance = dashOffset?._calculate(length) ?? 0;
    bool draw = true;
    for (final (from, to) in ranges) {
      // 整周期跳过不可见部分, 间隔下标与 draw 不变。
      if (distance < from) distance += ((from - distance) / cycle).floor() * cycle;
      while (distance < to) {
        final len = dashArray.next;
        if (draw && distance + len > from) {
          dest.addPath(metric.extractPath(distance, distance + len), Offset.zero);
        }
        distance += len;
        draw = !draw;
      }
    }
    // 走完尾段, 让下一条轮廓的起始相位与不裁剪时一致。
    if (distance < length) distance += ((length - distance) / cycle).floor() * cycle;
    while (distance < length) {
      distance += dashArray.next;
    }
  }

  return dest;
}

/// 非直线轮廓探测可见性的最小块长。
const _visibleChunkLength = 512.0;

/// [metric] 落在 [bounds] 内的长度区间, 按起点升序且互不重叠。
List<(double, double)> _visibleRanges(PathMetric metric, Rect bounds, double cycle) {
  final length = metric.length;
  final start = metric.getTangentForOffset(0)?.position;
  final end = metric.getTangentForOffset(length)?.position;
  if (start == null || end == null) return [(0, length)];

  final delta = end - start;
  if ((delta.distance - length).abs() <= 0.5 + length * 1e-6) {
    final range = _clipSegment(start, delta, length, bounds);
    return range == null ? const [] : [range];
  }

  // 非直线轮廓按块取包围盒探测: 不相交时步长翻倍, 相交时折半, 屏幕外的长段只需对数次探测。
  final base = cycle * (_visibleChunkLength / cycle).ceil();
  if (length <= base) return [(0, length)];
  final ranges = <(double, double)>[];
  double from = 0, step = base;
  bool grow = true;
  while (from < length) {
    final to = from + step < length ? from + step : length;
    if (!metric.extractPath(from, to).getBounds().overlaps(bounds)) {
      from = to;
      if (grow) step *= 2;
    } else if (step > base) {
      step /= 2;
      grow = false;
    } else {
      if (ranges.isNotEmpty && ranges.last.$2 == from) {
        ranges[ranges.length - 1] = (ranges.last.$1, to);
      } else {
        ranges.add((from, to));
      }
      from = to;
      grow = true;
    }
  }
  return ranges;
}

/// Liang-Barsky: 线段 `start + t * delta` (t 属于 [0, 1]) 与 [bounds] 相交的长度区间, 不相交返回 null。
(double, double)? _clipSegment(Offset start, Offset delta, double length, Rect bounds) {
  double t0 = 0, t1 = 1;
  for (final (p, q) in [
    (-delta.dx, start.dx - bounds.left),
    (delta.dx, bounds.right - start.dx),
    (-delta.dy, start.dy - bounds.top),
    (delta.dy, bounds.bottom - start.dy),
  ]) {
    if (p == 0) {
      if (q < 0) return null;
      continue;
    }
    final t = q / p;
    if (p < 0) {
      if (t > t1) return null;
      if (t > t0) t0 = t;
    } else {
      if (t < t0) return null;
      if (t < t1) t1 = t;
    }
  }
  return (t0 * length, t1 * length);
}

enum _DashOffsetType { absolute, percentage }

/// Specifies the starting position of a dash array on a path, either as a
/// percentage or absolute value.
///
/// The internal value will be guaranteed to not be null.
class DashOffset {
  /// Create a DashOffset that will be measured as a percentage of the length
  /// of the segment being dashed.
  ///
  /// `percentage` will be clamped between 0.0 and 1.0.
  DashOffset.percentage(double percentage)
    : _rawVal = percentage.clamp(0.0, 1.0),
      _dashOffsetType = _DashOffsetType.percentage;

  /// Create a DashOffset that will be measured in terms of absolute pixels
  /// along the length of a [Path] segment.
  const DashOffset.absolute(double start) : _rawVal = start, _dashOffsetType = _DashOffsetType.absolute;

  final double _rawVal;
  final _DashOffsetType _dashOffsetType;

  double _calculate(double length) {
    return _dashOffsetType == _DashOffsetType.absolute ? _rawVal : length * _rawVal;
  }
}

/// A circular array of dash offsets and lengths.
///
/// For example, the array `[5, 10]` would result in dashes 5 pixels long
/// followed by blank spaces 10 pixels long.  The array `[5, 10, 5]` would
/// result in a 5 pixel dash, a 10 pixel gap, a 5 pixel dash, a 5 pixel gap,
/// a 10 pixel dash, etc.
///
/// Note that this does not quite conform to an [Iterable<T>], because it does
/// not have a moveNext.
class CircularIntervalList<T> {
  CircularIntervalList(this._values);

  final List<T> _values;
  int _idx = 0;

  T get next {
    if (_idx >= _values.length) {
      _idx = 0;
    }
    return _values[_idx++];
  }
}

extension on CircularIntervalList<double> {
  /// 下标与 draw 同时回到原位所需的长度: 条目数为奇数时 draw 每轮翻转, 要走两轮。
  double get _phaseCycle {
    final sum = _values.fold(0.0, (a, b) => a + b);
    return _values.length.isEven ? sum : sum * 2;
  }
}

extension FlexiPathFraction on Path {
  /// 按**路径长度**截取前 [fraction] 比例的子路径, 用于线性生长动画。
  ///
  /// 按长度而非点数截取: 采样点疏密不均时(蜡烛缩放后尤其明显)按点数会让线段忽快忽慢, 按长度
  /// 则匀速生长, 且能画出「半条线段」。
  ///
  /// [fraction] 大于等于 1 时返回自身, 不做无谓的 metrics 遍历; 小于等于 0 时返回空路径。
  /// 截取方向即路径方向 —— 想让折线从左向右生长, 采样时就按 dx 递增的顺序收集点。
  Path takeFraction(double fraction) {
    if (fraction >= 1.0) return this;
    final result = Path();
    if (fraction <= 0) return result;
    for (final metric in computeMetrics()) {
      result.addPath(metric.extractPath(0, metric.length * fraction), Offset.zero);
    }
    return result;
  }
}

extension FlexiPathDraw on Canvas {
  /// 绘制虚线, 只切 [bounds] 内的部分; [bounds] 为画布局部坐标, 为空时取当前裁剪区。
  void drawDashPath(
    Path path,
    Paint paint, {
    List<double>? dashes,
    Rect? bounds,
  }) {
    if (paint.color.isInvalid) return;
    drawPath(
      dashPath(
        path,
        dashArray: CircularIntervalList<double>(dashes ?? <double>[5, 3]),
        bounds: (bounds ?? getLocalClipBounds()).inflate(paint.strokeWidth),
      ),
      paint,
    );
  }

  /// 绘制线(根据LineType)
  /// 推荐使用drawLineByConfig
  ///
  /// [bounds] 只作用于虚线和点线, 见 [drawDashPath]。
  void drawLineType(
    LineType type,
    Path path,
    Paint paint, {
    List<double>? dashes,
    Rect? bounds,
  }) {
    if (paint.color.isInvalid) return;
    if (type == LineType.dashed) {
      drawDashPath(path, paint, dashes: dashes, bounds: bounds);
    } else if (type == LineType.dotted) {
      // final paint = Paint.from(paint);
      paint.strokeJoin = StrokeJoin.round;
      paint.strokeCap = StrokeCap.round;
      paint.isAntiAlias = true;
      final width = paint.strokeWidth;
      drawDashPath(path, paint, dashes: [1, width * 2], bounds: bounds);
    } else {
      drawPath(path, paint);
    }
  }

  /// 绘制线(根据LineConfig)
  ///
  /// [bounds] 只作用于虚线和点线, 见 [drawDashPath]。
  void drawLineByConfig(
    Path path,
    LineConfig config, {
    Color? themeColor,
    Rect? bounds,
  }) {
    if (config.paint.color.isInvalid && themeColor.isInvalid) return;
    final linePaint = config.getLinePaint(themeColor ?? transparent);
    drawLineType(
      config.type,
      path,
      linePaint,
      dashes: config.dashes,
      bounds: bounds,
    );
  }
}
