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

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// x 每 8 递增的点列。
List<Offset> _line(List<double> ys) => [for (var i = 0; i < ys.length; i++) Offset(i * 8.0, ys[i])];

/// 沿曲线逐段采样的点。
List<Offset> _sample(List<Offset> points, double smoothness, {int steps = 32}) => [
  for (var i = 0; i < points.length - 1; i++)
    for (var k = 0; k <= steps; k++) SmoothCurve.pointAt(points, i, k / steps, smoothness),
];

/// 点 [p] 到线段 [a]-[b] 的距离。
double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.distanceSquared;
  if (lengthSquared == 0) return (p - a).distance;
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / lengthSquared).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

void main() {
  group('SmoothCurve.addTo', () {
    test('smoothness 为 0 时与 addPolygon 画出同一条折线', () {
      final points = _line([10, 30, 5, 40, 20]);
      final curve = Path();
      SmoothCurve.addTo(curve, points, 0);
      final polygon = Path()..addPolygon(points, false);

      expect(curve.getBounds(), polygon.getBounds());
      for (final p in _sample(points, 0)) {
        expect(curve.contains(p) == polygon.contains(p), isTrue);
      }
    });

    test('曲线不越过点列的 y 范围', () {
      final random = math.Random(7);
      for (var round = 0; round < 50; round++) {
        final ys = [for (var i = 0; i < 12; i++) random.nextDouble() * 100];
        final points = _line(ys);
        for (final smoothness in [0.35, 1.0]) {
          final path = Path();
          SmoothCurve.addTo(path, points, smoothness);
          final bounds = path.getBounds();
          // Path 以 float32 存坐标。
          expect(bounds.top, greaterThanOrEqualTo(ys.reduce(math.min) - 1e-3), reason: 'round $round');
          expect(bounds.bottom, lessThanOrEqualTo(ys.reduce(math.max) + 1e-3), reason: 'round $round');
        }
      }
    });

    test('每段都在两端点之间, 曲线经过每个点', () {
      final points = _line([10, 30, 5, 40, 20, 20, 60]);
      for (var i = 0; i < points.length - 1; i++) {
        final a = points[i], b = points[i + 1];
        expect(SmoothCurve.pointAt(points, i, 0, 0.5), a);
        expect(SmoothCurve.pointAt(points, i, 1, 0.5), b);
        for (var k = 1; k < 32; k++) {
          final p = SmoothCurve.pointAt(points, i, k / 32, 0.5);
          expect(p.dy, inInclusiveRange(math.min(a.dy, b.dy) - 1e-9, math.max(a.dy, b.dy) + 1e-9));
          expect(p.dx, inInclusiveRange(a.dx, b.dx));
        }
      }
    });

    test('峰顶与谷底是水平切线', () {
      final points = _line([10, 40, 10]);
      final near = SmoothCurve.pointAt(points, 0, 0.99, 1);
      final peak = points[1];
      // 水平切线: 接近峰顶时 dy 的变化远小于 dx 的变化。
      expect((peak.dy - near.dy).abs() / (peak.dx - near.dx).abs(), lessThan(0.05));
    });

    test('近似直线的段画成直线, 与曲线的偏差不超过半像素', () {
      // 前段点距 1px, 几乎每段都近似直线; 后段点距 24px 上下交替, 每段都明显弯曲。
      final points = [
        for (var i = 0; i < 30; i++) Offset(i.toDouble(), 10 + math.sin(i / 4) * 3),
        for (var i = 0; i < 8; i++) Offset(30.0 + 24 * (i + 1), i.isEven ? 60 : 10),
      ];
      final path = Path();
      SmoothCurve.addTo(path, points, 0.8);
      final metric = path.computeMetrics().single;
      final curve = _sample(points, 0.8, steps: 400);
      for (var d = 0.0; d <= metric.length; d += 0.5) {
        final p = metric.getTangentForOffset(d)!.position;
        var nearest = double.infinity;
        for (var k = 1; k < curve.length; k++) {
          nearest = math.min(nearest, _distanceToSegment(p, curve[k - 1], curve[k]));
        }
        expect(nearest, lessThanOrEqualTo(0.5 + 0.01), reason: 'at $p');
      }
    });

    test('reverse 与正向是同一条曲线', () {
      final points = _line([10, 30, 5, 40, 20]);
      final forward = Path();
      SmoothCurve.addTo(forward, points, 0.6);
      final backward = Path();
      SmoothCurve.addTo(backward, points, 0.6, reverse: true);

      final a = forward.computeMetrics().single, b = backward.computeMetrics().single;
      expect(b.length, closeTo(a.length, 1e-3));
      for (var k = 0; k <= 10; k++) {
        final distance = a.length * k / 10;
        final p = a.getTangentForOffset(distance)!.position;
        final q = b.getTangentForOffset(a.length - distance)!.position;
        expect((p - q).distance, lessThan(0.05));
      }
    });
  });

  group('SmoothCurve.flatten', () {
    test('smoothness 为 0 时原样返回点列, 不分配', () {
      final points = _line([10, 30, 5]);
      expect(SmoothCurve.flatten(points, 0), same(points));
    });

    test('切出的点在曲线上, 折线与曲线的偏差不超过 tolerance', () {
      final points = _line([10, 60, 5, 40]);
      for (final tolerance in [0.25, 0.5, 2.0]) {
        final out = SmoothCurve.flatten(points, 0.8, tolerance: tolerance);
        expect(out.first, points.first);
        expect(out.last, points.last);

        final curve = _sample(points, 0.8, steps: 400);
        for (final p in out) {
          expect(curve.map((q) => (q - p).distance).reduce(math.min), lessThan(0.1));
        }
        for (final q in curve) {
          var nearest = double.infinity;
          for (var k = 1; k < out.length; k++) {
            nearest = math.min(nearest, _distanceToSegment(q, out[k - 1], out[k]));
          }
          expect(nearest, lessThanOrEqualTo(tolerance + 1e-6), reason: 'tolerance $tolerance at $q');
        }
      }
    });

    test('分段数与长度无关: 超长的直线段只输出端点, 外推的弯曲段有上限', () {
      // 坐标外推到百万像素(大周期画线切到 1 分钟)。
      const straight = [Offset(0, 0), Offset(1e6, 500)];
      expect(SmoothCurve.flatten(straight, 0.8), straight);

      const bent = [Offset(0, 0), Offset(1e6, 1e6), Offset(2e6, 0)];
      expect(SmoothCurve.flatten(bent, 0.8).length, lessThanOrEqualTo(2 * 256 + 1));
    });
  });

  group('SmoothCurve.crossingAt', () {
    test('直线时等于 d0 / (d0 - d1)', () {
      final a = _line([10, 30]), b = _line([20, 14]);
      final t = SmoothCurve.crossingAt(a, b, 0, 0)!;
      expect(t, closeTo(-10 / (-10 - 16), 1e-12));
      final p = SmoothCurve.pointAt(a, 0, t, 0);
      expect(p.dy, closeTo(SmoothCurve.pointAt(b, 0, t, 0).dy, 1e-9));
    });

    test('平滑时交点同时落在两条曲线上', () {
      final a = _line([10, 20, 60, 40, 50]), b = _line([50, 40, 30, 70, 20]);
      for (final smoothness in [0.35, 1.0]) {
        var count = 0;
        for (var i = 0; i < a.length - 1; i++) {
          final t = SmoothCurve.crossingAt(a, b, i, smoothness);
          if (t == null) continue;
          count++;
          final p = SmoothCurve.pointAt(a, i, t, smoothness);
          final q = SmoothCurve.pointAt(b, i, t, smoothness);
          expect((p - q).distance, lessThan(1e-3), reason: 'segment $i');
        }
        expect(count, 3);
      }
    });

    test('只碰一下不算交叉; 恰在点上穿越只在后一段报 t = 0', () {
      // 第 1 点相遇后分开回原侧: 相切。
      final touchA = _line([10, 20, 10]), touchB = _line([30, 20, 30]);
      expect(SmoothCurve.crossingAt(touchA, touchB, 0, 0.5), isNull);
      expect(SmoothCurve.crossingAt(touchA, touchB, 1, 0.5), isNull);

      // 第 1 点相遇后换边: 穿越。
      final crossA = _line([10, 20, 30]), crossB = _line([30, 20, 10]);
      expect(SmoothCurve.crossingAt(crossA, crossB, 0, 0.5), isNull);
      expect(SmoothCurve.crossingAt(crossA, crossB, 1, 0.5), 0);
    });

    test('点数或 x 不一致时断言', () {
      expect(() => SmoothCurve.crossingAt(_line([1, 2, 3]), _line([3, 2]), 0, 0), throwsAssertionError);
      final shifted = [const Offset(0, 3), const Offset(9, 1)];
      expect(() => SmoothCurve.crossingAt(_line([1, 2]), shifted, 0, 0), throwsAssertionError);
      // 切向用到的邻点 x 不同也断言。
      final neighbor = [
        ..._line([3, 2, 1]),
        const Offset(30, 0),
      ];
      expect(() => SmoothCurve.crossingAt(_line([1, 2, 3, 4]), neighbor, 1, 0.5), throwsAssertionError);
    });
  });
}
