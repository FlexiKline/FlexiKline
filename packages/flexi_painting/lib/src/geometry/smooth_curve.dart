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
import 'dart:ui';

/// 依次经过各点的平滑曲线, 点的 x 须递增。
///
/// 第 i 段是 `p[i]` 到 `p[i+1]` 的三次 Bézier, 控制点为 `p[i] + t[i]` 与 `p[i+1] - t[i+1]`;
/// 切向 `t[i] = (p[i+1] - p[i-1]) / 2 * smoothness`, 端点缺的邻点取自身。切向限幅后两个控制点落在
/// 该段两端点围成的矩形内, 所以曲线不越过相邻点的 y 范围, 峰顶与谷底为水平切线; smoothness 取 [0, 1],
/// 为 0 时是折线。切向的 x 只由各点的 x 决定, x 相同的两条线每段的 x(t) 也相同, [crossingAt] 依赖这一点。
abstract final class SmoothCurve {
  /// 曲线换成直线或折线时允许的最大偏差, 单位为画布坐标下的像素: [addTo] 据此判定近似直线, 也是 [flatten] 的默认值。
  static const defaultTolerance = 0.5;

  /// 单段切分的上限: 弯曲程度极大的段(如 y 跨度达数万像素)切到上限后, 偏差可能超过 tolerance。
  static const _maxPieces = 256;

  /// 交点二分的次数。每次把区间对半缩小, 24 次后参数误差约 2⁻²⁴, 与 float32 的尾数精度同量级,
  /// 再多迭代在坐标精度内没有可见作用。
  static const _crossingIterations = 24;

  /// [alignX] 把相差不超过它的两个 x 视为同一个, 单位为画布坐标下的像素。
  static const _alignEpsilon = 1e-6;

  /// 把曲线追加到 [path]: [connect] 为 false 时先 moveTo 首点, 否则 lineTo 首点;
  /// [reverse] 时从末点画到首点, 与正向是同一条曲线。
  ///
  /// 控制点离弦不超过 [defaultTolerance] 的段用 lineTo: 点很密或近乎直线时省去引擎的曲线细分, 偏差不超过半像素。
  static void addTo(
    Path path,
    List<Offset> points,
    double smoothness, {
    bool connect = false,
    bool reverse = false,
  }) {
    final n = points.length;
    if (n == 0) return;
    final first = reverse ? points[n - 1] : points[0];
    connect ? path.lineTo(first.dx, first.dy) : path.moveTo(first.dx, first.dy);
    // 每个点的切向被相邻两段共用, 沿走向滚动保留上一个点的切向, 每点只算一次。
    final step = reverse ? -1 : 1;
    var from = reverse ? n - 1 : 0;
    var fromTx = _tx(points, from, smoothness), fromTy = _ty(points, from, smoothness);
    for (var k = 1; k < n; k++) {
      final to = from + step;
      final toTx = _tx(points, to, smoothness), toTy = _ty(points, to, smoothness);
      final a = points[from], b = points[to];
      final c1 = Offset(a.dx + step * fromTx, a.dy + step * fromTy);
      final c2 = Offset(b.dx - step * toTx, b.dy - step * toTy);
      if (_isFlat(a, c1, c2, b, defaultTolerance)) {
        path.lineTo(b.dx, b.dy);
      } else {
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, b.dx, b.dy);
      }
      from = to;
      fromTx = toTx;
      fromTy = toTy;
    }
  }

  /// 把曲线切成与它的偏差不超过 [tolerance] 像素的折线; smoothness 为 0 时原样返回 [points]。
  ///
  /// 每段的分段数按弯曲程度取(Wang 公式), 与段长无关: 近似直线的段只输出端点, 坐标外推到很远的线
  /// 切点数也不会随长度增长; 每段最多切 256 份, 到上限时偏差不再保证在 [tolerance] 内。
  static List<Offset> flatten(List<Offset> points, double smoothness, {double tolerance = defaultTolerance}) {
    assert(tolerance > 0);
    if (points.isEmpty || smoothness == 0) return points;
    final out = [points[0]];
    var aTx = _tx(points, 0, smoothness), aTy = _ty(points, 0, smoothness);
    for (var i = 0; i < points.length - 1; i++) {
      final bTx = _tx(points, i + 1, smoothness), bTy = _ty(points, i + 1, smoothness);
      final a = points[i], b = points[i + 1];
      final c1 = Offset(a.dx + aTx, a.dy + aTy);
      final c2 = Offset(b.dx - bTx, b.dy - bTy);
      final pieces = _pieces(a, c1, c2, b, tolerance);
      for (var k = 1; k < pieces; k++) {
        final t = k / pieces;
        out.add(Offset(_bezier(a.dx, c1.dx, c2.dx, b.dx, t), _bezier(a.dy, c1.dy, c2.dy, b.dy, t)));
      }
      out.add(b);
      aTx = bTx;
      aTy = bTy;
    }
    return out;
  }

  /// 三次 Bézier 段切成折线所需的份数: 控制点离弦不超过 [tolerance] 时为 1,
  /// 否则按 Wang 公式 `ceil(sqrt(3 / 4 * M / tolerance))`, M 为两个二阶差分中较大的长度。
  static int _pieces(Offset p0, Offset p1, Offset p2, Offset p3, double tolerance) {
    if (_isFlat(p0, p1, p2, p3, tolerance)) return 1;
    final m = math.max((p0 - p1 * 2 + p2).distance, (p1 - p2 * 2 + p3).distance);
    return math.min(math.max(1, math.sqrt(0.75 * m / tolerance).ceil()), _maxPieces);
  }

  /// [a] 与 [b] 的第 [i] 段(`i` 到 `i + 1`)在段内交叉时返回交点参数 t(0～1), 否则 null。
  ///
  /// 两条线须点数相同、每个点的 x 相同, 并用同一个 [smoothness] 画出; 交点经 [pointAt] 换成坐标,
  /// 精确落在两条曲线上。只认两端差值异号的交叉: 只碰一下又分开(相切)不算, 段内交叉两次不报;
  /// 恰在第 i 个点相遇时, 由该点之前最近的非零差值判断是否穿越, 只在第 i 段报 t = 0, 不在第 i - 1 段重复报。
  /// 首点之前没有数据, 无从判断, 两线在首点相遇不报: 点列须从要检测区间的前一个点开始。
  static double? crossingAt(List<Offset> a, List<Offset> b, int i, double smoothness) {
    assert(a.length == b.length, 'crossingAt needs two lines of the same length.');
    assert(i >= 0 && i + 1 < a.length);
    assert(() {
      // 切向还用到两侧的邻点, 这四个点的 x 都须相同, 否则两线的 x(t) 不同, 求出的交点不准。
      for (var k = math.max(i - 1, 0); k <= math.min(i + 2, a.length - 1); k++) {
        if (a[k].dx != b[k].dx) return false;
      }
      return true;
    }(), 'crossingAt needs the same x at every point.');
    final d0 = a[i].dy - b[i].dy;
    final d3 = a[i + 1].dy - b[i + 1].dy;
    if (d3 == 0) return null;
    if (d0 == 0) {
      for (var j = i - 1; j >= 0; j--) {
        final d = a[j].dy - b[j].dy;
        if (d != 0) return (d < 0) != (d3 < 0) ? 0 : null;
      }
      return null;
    }
    if ((d0 < 0) == (d3 < 0)) return null;
    if (smoothness == 0) return d0 / (d0 - d3);

    // 两条曲线该段的 x(t) 相同, 差值 y 本身是一条一维三次 Bézier, 端点异号, 二分求根。
    final d1 = d0 + _ty(a, i, smoothness) - _ty(b, i, smoothness);
    final d2 = d3 - _ty(a, i + 1, smoothness) + _ty(b, i + 1, smoothness);
    var lo = 0.0, hi = 1.0;
    final negativeAtLo = d0 < 0;
    for (var k = 0; k < _crossingIterations; k++) {
      final mid = (lo + hi) / 2;
      final value = _bezier(d0, d1, d2, d3, mid);
      if (value == 0) return mid;
      if ((value < 0) == negativeAtLo) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  /// 只保留 [a] 与 [b] 中 x 相同的点, 返回的两条线点数相同、每个点的 x 相同, 可直接交给 [crossingAt]。
  ///
  /// 两条线的 x 都须递增; 相差不超过 [_alignEpsilon] 的 x 视为相同, 返回的两个点都取 [a] 的 x。
  /// 点保持原坐标, 不插值, 所以与 smoothness 无关; 没有相同 x 时返回两个空列表。
  ///
  /// 去掉的点会改变相邻点的切向: 要让 [crossingAt] 的交点落在画出的线上, 须画返回的点列。
  static ({List<Offset> a, List<Offset> b}) alignX(List<Offset> a, List<Offset> b) {
    assert(_isIncreasingX(a) && _isIncreasingX(b), 'alignX needs strictly increasing x on both lines.');
    final alignedA = <Offset>[], alignedB = <Offset>[];
    var i = 0, j = 0;
    while (i < a.length && j < b.length) {
      final diff = a[i].dx - b[j].dx;
      if (diff.abs() <= _alignEpsilon) {
        alignedA.add(a[i]);
        alignedB.add(Offset(a[i].dx, b[j].dy));
        i++;
        j++;
      } else if (diff < 0) {
        i++;
      } else {
        j++;
      }
    }
    return (a: alignedA, b: alignedB);
  }

  static bool _isIncreasingX(List<Offset> points) {
    for (var i = 1; i < points.length; i++) {
      if (points[i].dx <= points[i - 1].dx) return false;
    }
    return true;
  }

  /// [points] 第 [i] 段在参数 [t] 处的点; smoothness 为 0 时在两点间线性插值。
  static Offset pointAt(List<Offset> points, int i, double t, double smoothness) {
    assert(i >= 0 && i + 1 < points.length);
    final a = points[i], b = points[i + 1];
    if (smoothness == 0) return Offset.lerp(a, b, t)!;
    return Offset(
      _bezier(a.dx, a.dx + _tx(points, i, smoothness), b.dx - _tx(points, i + 1, smoothness), b.dx, t),
      _bezier(a.dy, a.dy + _ty(points, i, smoothness), b.dy - _ty(points, i + 1, smoothness), b.dy, t),
    );
  }

  /// 两个控制点到弦所在直线的距离都不超过 [tolerance]: 曲线落在控制点凸包内, 与弦的偏差也不超过它。
  ///
  /// 控制点的 x 夹在两端之间(切向限幅保证), 只量离弦的垂直距离即可。
  static bool _isFlat(Offset p0, Offset p1, Offset p2, Offset p3, double tolerance) {
    final chord = p3 - p0;
    final length = chord.distance;
    if (length == 0) return (p1 - p0).distance <= tolerance && (p2 - p0).distance <= tolerance;
    // 叉积除以弦长即点到弦所在直线的距离。
    double offChord(Offset p) => ((p - p0).dx * chord.dy - (p - p0).dy * chord.dx).abs() / length;
    return offChord(p1) <= tolerance && offChord(p2) <= tolerance;
  }

  static double _bezier(double p0, double p1, double p2, double p3, double t) {
    final u = 1 - t;
    return u * u * u * p0 + 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t * p3;
  }

  /// 第 [i] 点切向的 x: 不超过左右两段中较短的 x 跨度。
  static double _tx(List<Offset> points, int i, double smoothness) {
    if (smoothness == 0) return 0;
    final n = points.length;
    final x = points[i].dx;
    final left = i > 0 ? x - points[i - 1].dx : null;
    final right = i < n - 1 ? points[i + 1].dx - x : null;
    final t = ((right ?? 0) + (left ?? 0)) / 2 * smoothness;
    final limit = math.min(left?.abs() ?? double.infinity, right?.abs() ?? double.infinity);
    return t.clamp(-limit, limit);
  }

  /// 第 [i] 点切向的 y: 峰谷点为 0, 其余不超过左右两段中较小的 y 跨度; 端点只受存在的一侧约束。
  static double _ty(List<Offset> points, int i, double smoothness) {
    if (smoothness == 0) return 0;
    final n = points.length;
    final y = points[i].dy;
    final left = i > 0 ? y - points[i - 1].dy : null;
    final right = i < n - 1 ? points[i + 1].dy - y : null;
    if (left != null && right != null && left * right <= 0) return 0;
    final t = ((right ?? 0) + (left ?? 0)) / 2 * smoothness;
    final limit = math.min(left?.abs() ?? double.infinity, right?.abs() ?? double.infinity);
    return t.clamp(-limit, limit);
  }
}
