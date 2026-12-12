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

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recording_canvas.dart';

const _black = Color(0xFF000000);
const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

/// 栅格化 [draw] 画出的 40x40 图, 返回读取某像素 RGBA 的函数。
Future<Color Function(int x, int y)> _rasterize(void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = recorder.endRecording().toImageSync(40, 40);
  addTearDown(image.dispose);
  final bytes = (await image.toByteData())!;
  return (x, y) {
    final i = (y * 40 + x) * 4;
    return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
  };
}

void main() {
  late ClippedCanvas canvas;

  setUp(() => canvas = ClippedCanvas());

  /// 用固定样式构造的实例, 调用 [paint] 时用它。
  LinePainter painterOf(LineStyle style) => LinePainter(style: () => style);

  group('实线', () {
    final line = painterOf(const LineStyle.solid(color: _black));

    test('两个点走 drawLine, Paint 按样式设置', () {
      line.paint(canvas, const [Offset(1, 2), Offset(3, 4)]);
      final [from, to, used as Paint] = canvas.invocations.single.positionalArguments;
      expect(canvas.invocations.single.memberName, #drawLine);
      expect([from, to], [const Offset(1, 2), const Offset(3, 4)]);
      expect([used.color, used.strokeWidth, used.style, used.shader], [_black, 1, PaintingStyle.stroke, isNull]);
    });

    test('多于两个点或 close 时走 drawPath, 跨调用复用同一个 Path', () {
      line
        ..paint(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)])
        ..paint(canvas, const [Offset(20, 20), Offset(30, 20)], close: true);
      expect(canvas.pathBounds, const [Rect.fromLTRB(0, 0, 10, 10), Rect.fromLTRB(20, 20, 30, 20)]);
      expect(canvas.rawPaths.first, same(canvas.rawPaths.last));
    });

    test('复用 Path 时栅格化后两条线都在', () async {
      final wide = painterOf(const LineStyle.solid(color: _black, width: 2));
      final pixel = await _rasterize(
        (c) => wide
          ..paint(c, const [Offset(0, 10), Offset(20, 10), Offset(20, 15)])
          ..paint(c, const [Offset(0, 30), Offset(20, 30), Offset(20, 35)]),
      );
      expect(pixel(5, 10).a, greaterThan(0));
      expect(pixel(5, 30).a, greaterThan(0));
    });

    test('点数不足时不画', () {
      line
        ..paint(canvas, const [])
        ..paint(canvas, const [Offset(1, 1)]);
      expect(canvas.invocations, isEmpty);
    });
  });

  group('虚线', () {
    test('一次 drawRawPoints(lines), dashes 默认 [5, 3], 端点取样式', () {
      painterOf(const LineStyle.dashed(color: _black)).paint(canvas, const [Offset(0, 50), Offset(16, 50)]);
      final (mode, points, used) = canvas.rawPoints.single;
      expect(mode, ui.PointMode.lines);
      expect(points, [0, 50, 5, 50, 8, 50, 13, 50]);
      expect(used.strokeCap, StrokeCap.butt);
    });

    test('bounds 为空时取裁剪区并按线宽外扩', () {
      painterOf(
        const LineStyle.dashed(color: _black, width: 4),
      ).paint(canvas, const [Offset(-1e6, 50), Offset(1e6, 50)]);
      final points = canvas.rawPoints.single.$2;
      final xs = [for (var i = 0; i < points.length; i += 2) points[i]];
      expect(xs.every((x) => x >= -4 - 5 && x <= 104 + 5), isTrue);
      expect(xs.any((x) => x < 0), isTrue, reason: '外扩区内的段也要画, 线宽的一半才不会在边缘被截掉');
    });

    test('传入 bounds 时只用 bounds, 不读裁剪区', () {
      painterOf(const LineStyle.dashed(color: _black)).paint(
        canvas,
        const [Offset(0, 50), Offset(1000, 50)],
        bounds: const Rect.fromLTRB(500, 0, 520, 100),
      );
      final points = canvas.rawPoints.single.$2;
      expect(points.first, greaterThanOrEqualTo(490));
      expect(points[points.length - 2], lessThanOrEqualTo(530));
    });

    test('复用缓冲时栅格化后两条线都在', () async {
      final line = painterOf(const LineStyle.dashed(color: _black, width: 2));
      final pixel = await _rasterize(
        (c) => line
          ..paint(c, const [Offset(0, 10), Offset(40, 10)])
          ..paint(c, const [Offset(0, 30), Offset(40, 30)]),
      );
      expect(pixel(2, 10).a, greaterThan(0));
      expect(pixel(2, 30).a, greaterThan(0));
      expect(pixel(6, 10).a, 0, reason: '空段处无像素');
    });
  });

  group('点线', () {
    test('一次 drawRawPoints(points), spacing 为空时取线宽的 3 倍, 固定圆点', () {
      painterOf(const LineStyle.dotted(color: _black, width: 2)).paint(canvas, const [Offset(0, 50), Offset(12, 50)]);
      final (mode, points, used) = canvas.rawPoints.single;
      expect(mode, ui.PointMode.points);
      expect(points, [0, 50, 6, 50, 12, 50]);
      expect(used.strokeCap, StrokeCap.round);
    });

    test('线宽为 0 时按 1 计, 不会因间距为 0 而不画', () {
      painterOf(const LineStyle.dotted(color: _black, width: 0)).paint(canvas, const [Offset(0, 50), Offset(6, 50)]);
      expect(canvas.rawPoints.single.$2, [0, 50, 3, 50, 6, 50]);
    });

    test('传入 spacing 与 close', () {
      painterOf(
        const LineStyle.dotted(color: _black, spacing: 10),
      ).paint(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], close: true);
      // 周长约 34.1, 点在 0、10、20、30 处, 闭合时首点不在末尾重复。
      final diagonal = closeTo(10 - 10 / math.sqrt2, 1e-4);
      expect(canvas.rawPoints.single.$2, [0, 0, 10, 0, 10, 10, diagonal, diagonal]);
    });
  });

  group('样式取值', () {
    test('取值函数只在首次绘制时调用, reset 后的下一次绘制再调用一次', () {
      var calls = 0;
      final line = LinePainter(
        style: () {
          calls++;
          return const LineStyle.solid(color: _black);
        },
      );
      expect(calls, 0, reason: '构造时不取值');
      line
        ..paint(canvas, const [Offset(0, 0), Offset(1, 1)])
        ..paint(canvas, const [Offset(0, 0), Offset(1, 1)]);
      expect(calls, 1);
      line
        ..reset()
        ..paint(canvas, const [Offset(0, 0), Offset(1, 1)]);
      expect(calls, 2);
    });

    test('取到 null 时不画, reset 后取到样式再画', () {
      LineStyle? style;
      final line = LinePainter(style: () => style);
      line.paint(canvas, const [Offset(0, 0), Offset(1, 1)]);
      expect(canvas.invocations, isEmpty);
      style = const LineStyle.solid(color: _black);
      line.paint(canvas, const [Offset(0, 0), Offset(1, 1)]);
      expect(canvas.invocations, isEmpty, reason: 'null 也缓存到 reset');
      line
        ..reset()
        ..paint(canvas, const [Offset(0, 0), Offset(1, 1)]);
      expect(canvas.countOf(#drawLine), 1);
    });

    test('reset 后取到等值样式时 shader 不重建, 样式变化时重建', () {
      var gradient = const LinearGradient(colors: [_red, _blue]);
      final line = LinePainter(style: () => LineStyle.solid(gradient: gradient));
      Shader? shaderOf() {
        line.paint(canvas, const [Offset(0, 0), Offset(1, 1)], shaderRect: const Rect.fromLTRB(0, 0, 40, 40));
        return (canvas.invocations.last.positionalArguments[2] as Paint).shader;
      }

      final first = shaderOf();
      line.reset();
      expect(shaderOf(), same(first));
      gradient = const LinearGradient(colors: [_blue, _red]);
      line.reset();
      expect(shaderOf(), isNot(same(first)));
    });

    test('paintWith 按值比较, 等值的新实例不重建 shader', () {
      final line = LinePainter();
      Shader? shaderOf(LineStyle style) {
        line.paintWith(
          canvas,
          const [Offset(0, 0), Offset(1, 1)],
          style,
          shaderRect: const Rect.fromLTRB(0, 0, 40, 40),
        );
        return (canvas.invocations.last.positionalArguments[2] as Paint).shader;
      }

      // 不用 const: 每次都是新实例, 只能按值命中。
      LineStyle styleOf(Color color) => LineStyle.solid(gradient: LinearGradient(colors: [color, _blue]));
      final first = shaderOf(styleOf(_red));
      expect(shaderOf(styleOf(_red)), same(first));
      expect(shaderOf(styleOf(_black)), isNot(same(first)));
    });

    test('没有取值函数时 paint 断言失败', () {
      expect(() => LinePainter().paint(canvas, const [Offset(0, 0), Offset(1, 1)]), throwsAssertionError);
    });
  });

  group('着色', () {
    test('渐变描边铺在 shaderRect 上', () async {
      final line = painterOf(const LineStyle.solid(gradient: LinearGradient(colors: [_red, _blue]), width: 4));
      final pixel = await _rasterize(
        (c) => line.paint(c, const [Offset(0, 20), Offset(40, 20)], shaderRect: const Rect.fromLTRB(0, 0, 40, 40)),
      );
      expect(pixel(1, 20).r, greaterThan(pixel(1, 20).b));
      expect(pixel(38, 20).b, greaterThan(pixel(38, 20).r));
    });

    test('传 split 时分界线上方用上方着色, 下方用下方着色; 不传时不分色', () async {
      final line = painterOf(const LineStyle.solid(color: _red, belowColor: _blue, width: 2));
      const points = [Offset(10, 0), Offset(10, 40)];
      final split = await _rasterize(
        (c) => line.paint(
          c,
          points,
          split: 20,
          shaderRect: const Rect.fromLTRB(0, 0, 40, 40),
        ),
      );
      expect(split(10, 18), _red);
      expect(split(10, 22), _blue);
      line.reset();
      final plain = await _rasterize((c) => line.paint(c, points));
      expect(plain(10, 22), _red);
    });
  });

  group('paintSegments', () {
    const grid = [Offset(0, 10), Offset(100, 10), Offset(0, 20), Offset(100, 20), Offset(5, 5)];

    test('实线: 全部线段一次 drawRawPoints(lines), 落单的末点被忽略', () {
      painterOf(const LineStyle.solid(color: _black)).paintSegments(canvas, grid);
      final (mode, points, used) = canvas.rawPoints.single;
      expect(canvas.invocations, hasLength(1));
      expect(mode, ui.PointMode.lines);
      expect(points, [0, 10, 100, 10, 0, 20, 100, 20]);
      expect(used.color, _black);
    });

    test('虚线: 每条线段的相位从起点重新开始, 一次提交', () {
      painterOf(
        const LineStyle.dashed(color: _black, dashes: [4, 4]),
      ).paintSegments(canvas, const [Offset(0, 10), Offset(10, 10), Offset(2, 20), Offset(12, 20)]);
      expect(canvas.rawPoints.single.$2, [0, 10, 4, 10, 8, 10, 10, 10, 2, 20, 6, 20, 10, 20, 12, 20]);
    });

    test('点线: 每条线段起点必有一个点, 一次提交', () {
      painterOf(
        const LineStyle.dotted(color: _black, spacing: 5),
      ).paintSegments(canvas, const [Offset(0, 10), Offset(10, 10), Offset(3, 20), Offset(8, 20)]);
      final (mode, points, _) = canvas.rawPoints.single;
      expect(mode, ui.PointMode.points);
      expect(points, [0, 10, 5, 10, 10, 10, 3, 20, 8, 20]);
    });

    test('虚线只切 bounds 内的部分', () {
      painterOf(const LineStyle.dashed(color: _black)).paintSegments(
        canvas,
        const [Offset(-1e6, 10), Offset(1e6, 10), Offset(-1e6, 20), Offset(1e6, 20)],
        bounds: const Rect.fromLTRB(0, 0, 16, 30),
      );
      final points = canvas.rawPoints.single.$2;
      final xs = [for (var i = 0; i < points.length; i += 2) points[i]];
      expect(xs.every((x) => x >= -1 - 5 && x <= 17 + 5), isTrue);
    });

    test('少于 2 个点不画; 没有取值函数时断言失败, paintSegmentsWith 可用', () {
      painterOf(const LineStyle.solid(color: _black)).paintSegments(canvas, const [Offset(1, 1)]);
      expect(canvas.invocations, isEmpty);
      final line = LinePainter();
      expect(() => line.paintSegments(canvas, grid), throwsAssertionError);
      line.paintSegmentsWith(canvas, grid, const LineStyle.solid(color: _black));
      expect(canvas.rawPoints, hasLength(1));
    });

    test('栅格化后两条网格线都在, 线段之间无像素', () async {
      final line = painterOf(const LineStyle.solid(color: _black, width: 2));
      final pixel = await _rasterize(
        (c) => line.paintSegments(c, const [Offset(0, 10), Offset(40, 10), Offset(0, 30), Offset(40, 30)]),
      );
      expect([pixel(20, 10).a, pixel(20, 30).a], everyElement(greaterThan(0)));
      expect(pixel(20, 20).a, 0);
    });
  });

  group('生命周期', () {
    test('reset 与 dispose 后仍可继续画', () {
      final dash = painterOf(const LineStyle.dashed(color: _black));
      final dotted = painterOf(const LineStyle.dotted(color: _black));
      dash
        ..paint(canvas, const [Offset(0, 50), Offset(16, 50)])
        ..reset()
        ..paint(canvas, const [Offset(0, 50), Offset(16, 50)])
        ..dispose()
        ..paint(canvas, const [Offset(0, 50), Offset(16, 50)]);
      dotted.paint(canvas, const [Offset(0, 50), Offset(6, 50)]);
      expect(canvas.rawPoints.map((r) => r.$2.length), [8, 8, 8, 6]);
    });
  });

  group('LineStyle', () {
    test('按值比较, dashes 按内容比较', () {
      // ignore: prefer_const_constructors
      final a = LineStyle.dashed(color: _black, dashes: [4, 2]);
      // ignore: prefer_const_constructors
      final b = LineStyle.dashed(color: _black, dashes: [4, 2]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const LineStyle.dashed(color: _black, dashes: [4, 3])));
    });

    test('线型不同即不等', () {
      expect(const LineStyle.solid(color: _black), isNot(const LineStyle.dashed(color: _black)));
      expect(const LineStyle.dashed(color: _black), isNot(const LineStyle.dotted(color: _black)));
    });

    test('pattern 对应构造', () {
      expect(
        [
          const LineStyle.solid(color: _black).pattern,
          const LineStyle.dashed(color: _black).pattern,
          const LineStyle.dotted(color: _black).pattern,
        ],
        [LinePattern.solid, LinePattern.dashed, LinePattern.dotted],
      );
    });

    test('按 pattern 构造时忽略与线型无关的参数, 与命名构造相等', () {
      const dashes = [4.0, 2.0];
      expect(
        const LineStyle(
          pattern: LinePattern.solid,
          color: _black,
          dashes: dashes,
          spacing: 3,
        ),
        const LineStyle.solid(color: _black),
      );
      expect(const LineStyle(pattern: LinePattern.dashed, color: _black), const LineStyle.dashed(color: _black));
      expect(
        const LineStyle(
          pattern: LinePattern.dashed,
          color: _black,
          join: StrokeJoin.round,
          dashes: dashes,
        ),
        const LineStyle.dashed(color: _black, dashes: dashes),
      );
      expect(
        const LineStyle(
          pattern: LinePattern.dotted,
          color: _black,
          cap: StrokeCap.square,
          dashes: dashes,
          spacing: 3,
        ),
        const LineStyle.dotted(color: _black, spacing: 3),
      );
    });

    test('点线固定为圆点端点', () {
      expect(const LineStyle.dotted(color: _black).cap, StrokeCap.round);
    });

    test('color 与 gradient 都为空时断言失败', () {
      expect(LineStyle.solid, throwsAssertionError);
      expect(LineStyle.dashed, throwsAssertionError);
      expect(LineStyle.dotted, throwsAssertionError);
    });

    group('copyWith', () {
      const base = LineStyle.dashed(
        color: _black,
        gradient: LinearGradient(colors: [_black, _red]),
        belowColor: _red,
        belowGradient: LinearGradient(colors: [_red, _black]),
        width: 2,
        dashes: [4, 2],
        cap: StrokeCap.square,
        smoothness: 0.5,
      );

      test('不传参: 新实例, 相等且哈希相同', () {
        final copy = base.copyWith();
        expect(identical(copy, base), isFalse);
        expect(copy, base);
        expect(copy.hashCode, base.hashCode);
      });

      test('只改传入的字段', () {
        final fields = <String, (LineStyle, Object? Function(LineStyle))>{
          'color': (base.copyWith(color: _blue), (s) => s.color),
          'gradient': (base.copyWith(gradient: const LinearGradient(colors: [_blue, _blue])), (s) => s.gradient),
          'belowColor': (base.copyWith(belowColor: _blue), (s) => s.belowColor),
          'belowGradient': (
            base.copyWith(belowGradient: const LinearGradient(colors: [_blue, _blue])),
            (s) => s.belowGradient,
          ),
          'width': (base.copyWith(width: 3), (s) => s.width),
          'dashes': (base.copyWith(dashes: [1, 1]), (s) => s.dashes),
          'cap': (base.copyWith(cap: StrokeCap.round), (s) => s.cap),
          'smoothness': (base.copyWith(smoothness: 0.2), (s) => s.smoothness),
        };
        for (final MapEntry(key: name, value: (copy, read)) in fields.entries) {
          expect(read(copy), isNot(read(base)), reason: '$name 应被覆盖');
          expect(copy, isNot(base), reason: name);
        }
        expect(base.copyWith(width: 3).dashes, base.dashes);
        expect(base.copyWith(width: 3).cap, base.cap);
      });

      test('换线型时经主构造重新归一', () {
        const solid = LineStyle.solid(color: _black, join: StrokeJoin.round);
        expect(solid.copyWith(pattern: LinePattern.dashed), const LineStyle.dashed(color: _black));
        expect(base.copyWith(pattern: LinePattern.solid).dashes, isNull);
        expect(
          solid.copyWith(pattern: LinePattern.dotted, spacing: 4),
          const LineStyle.dotted(color: _black, spacing: 4),
        );
        expect(solid.copyWith(join: StrokeJoin.bevel).join, StrokeJoin.bevel);
      });
    });
  });

  group('平滑', () {
    const zigzag = [Offset(0, 20), Offset(8, 60), Offset(16, 10), Offset(24, 50)];

    test('smoothness 为 0 时走折线路径, 与不传时绘制相同', () {
      final plain = painterOf(const LineStyle.solid(color: _black));
      final zero = painterOf(const LineStyle.solid(color: _black, smoothness: 0));
      plain.paint(canvas, zigzag);
      zero.paint(canvas, zigzag);
      final [a, b] = canvas.pathBounds;
      expect(a, b);
      expect(a, const Rect.fromLTRB(0, 10, 24, 60));
    });

    test('实线: 一次 drawPath, 曲线经过各点且不越过点列范围', () {
      painterOf(const LineStyle.solid(color: _black, smoothness: 0.8)).paint(canvas, zigzag);
      expect(canvas.countOf(#drawPath), 1);
      final path = canvas.rawPaths.single;
      final bounds = path.getBounds();
      expect(bounds.top, greaterThanOrEqualTo(10 - 1e-3));
      expect(bounds.bottom, lessThanOrEqualTo(60 + 1e-3));
      // 与折线不同: 第一段的中点不在两点连线的中点上。
      final metric = path.computeMetrics().single;
      final mid = SmoothCurve.pointAt(zigzag, 0, 0.5, 0.8);
      expect(mid, isNot(Offset.lerp(zigzag[0], zigzag[1], 0.5)));
      final onPath = [
        for (var d = 0.0; d <= metric.length; d += 0.25) metric.getTangentForOffset(d)!.position,
      ].map((p) => (p - mid).distance).reduce(math.min);
      expect(onPath, lessThan(0.5));
    });

    test('虚线与点线沿曲线走, 点落在曲线附近', () {
      for (final style in const [
        LineStyle.dashed(color: _black, smoothness: 0.8),
        LineStyle.dotted(color: _black, smoothness: 0.8),
      ]) {
        canvas.clear();
        painterOf(style).paint(canvas, zigzag);
        final (_, points, _) = canvas.rawPoints.single;
        final curve = [
          for (var i = 0; i < zigzag.length - 1; i++)
            for (var k = 0; k <= 200; k++) SmoothCurve.pointAt(zigzag, i, k / 200, 0.8),
        ];
        for (var k = 0; k + 1 < points.length; k += 2) {
          final p = Offset(points[k], points[k + 1]);
          final nearest = curve.map((q) => (q - p).distance).reduce(math.min);
          expect(nearest, lessThan(0.5), reason: '${style.pattern} point $p');
        }
      }
    });

    test('坐标外推到百万像素的平滑虚线与点线: 只切可见部分, 与线长无关', () {
      // 大周期上画的线切到 1 分钟后坐标外推; 两点直线开平滑后仍是直线, 不应按全长切点。
      const far = [Offset(-1e6, 50), Offset(1e6, 50)];
      painterOf(const LineStyle.dashed(color: _black, smoothness: 0.8)).paint(canvas, far);
      painterOf(const LineStyle.dotted(color: _black, smoothness: 0.8)).paint(canvas, far);
      final [(_, dashes, _), (_, dots, _)] = canvas.rawPoints;
      // 裁剪区宽 100: 虚线 [5, 3] 可见约 13 段, 每段 4 个 float; 点线点距 3, 约 34 个点, 每点 2 个 float。
      expect(dashes.length, lessThan(80));
      expect(dots.length, lessThan(100));
    });

    test('smoothness 参与相等比较, 取值超出 [0, 1] 时断言失败', () {
      expect(
        const LineStyle.solid(color: _black, smoothness: 0.3),
        const LineStyle.solid(color: _black, smoothness: 0.3),
      );
      expect(const LineStyle.solid(color: _black, smoothness: 0.3), isNot(const LineStyle.solid(color: _black)));
      expect(
        const LineStyle(pattern: LinePattern.dotted, color: _black, smoothness: 0.3),
        const LineStyle.dotted(color: _black, smoothness: 0.3),
      );
      expect(() => LineStyle.solid(color: _black, smoothness: 1.5), throwsAssertionError);
    });
  });
}
