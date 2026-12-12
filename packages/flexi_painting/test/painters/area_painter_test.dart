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

import 'dart:ui' as ui;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recording_canvas.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _rect = Rect.fromLTRB(0, 0, 40, 40);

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

  AreaPainter painterOf(AreaStyle style) => AreaPainter(style: () => style);

  group('几何', () {
    final area = painterOf(const AreaStyle(color: _red));

    test('paintToBaseline: 末点落到基准线, 沿基准线回到首点下方', () {
      area.paintToBaseline(canvas, const [Offset(0, 10), Offset(10, 0), Offset(20, 5)], 30);
      expect(canvas.pathBounds.single, const Rect.fromLTRB(0, 0, 20, 30));
      final path = canvas.invocations.single.positionalArguments[0] as Path;
      expect(path.contains(const Offset(10, 25)), isTrue);
      expect(path.contains(const Offset(10, 31)), isFalse);
    });

    test('paintBand: upper 从左到右, lower 从右到左', () {
      area.paintBand(canvas, const [Offset(0, 0), Offset(10, 0), Offset(20, 0)], const [Offset(0, 10), Offset(20, 10)]);
      final path = canvas.invocations.single.positionalArguments[0] as Path;
      expect(path.getBounds(), const Rect.fromLTRB(0, 0, 20, 10));
      // 正向遍历 lower 会自交成两个三角形, (2, 5) 落在两者之外。
      expect(path.contains(const Offset(2, 5)), isTrue);
    });

    test('paintPolygon 闭合', () {
      area.paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)]);
      final path = canvas.invocations.single.positionalArguments[0] as Path;
      expect(path.contains(const Offset(8, 2)), isTrue);
    });

    test('跨调用复用同一个 Path, Paint 为填充', () {
      area
        ..paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)])
        ..paintToBaseline(canvas, const [Offset(0, 0), Offset(10, 0)], 5);
      expect(canvas.rawPaths.first, same(canvas.rawPaths.last));
      final paint = canvas.invocations.last.positionalArguments[1] as Paint;
      expect([paint.style, paint.color], [PaintingStyle.fill, _red]);
    });

    test('点数不足时不画', () {
      area
        ..paintToBaseline(canvas, const [Offset(1, 1)], 5)
        ..paintPolygon(canvas, const [Offset(1, 1)])
        ..paintBand(canvas, const [], const [Offset(1, 1)])
        ..paintBand(canvas, const [Offset(1, 1)], const []);
      expect(canvas.invocations, isEmpty);
    });
  });

  group('样式取值', () {
    test('取到 null 时不画; reset 后重新取值', () {
      AreaStyle? style;
      var calls = 0;
      final area = AreaPainter(
        style: () {
          calls++;
          return style;
        },
      );
      area.paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)]);
      expect([canvas.invocations.length, calls], [0, 1]);
      style = const AreaStyle(color: _red);
      area
        ..reset()
        ..paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)])
        ..paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)]);
      expect([canvas.countOf(#drawPath), calls], [2, 2]);
    });

    test('reset 后取到等值样式时 shader 不重建', () {
      final area = AreaPainter(
        style: () => const AreaStyle(gradient: LinearGradient(colors: [_red, _blue])),
      );
      Shader? shaderOf() {
        area.paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], shaderRect: _rect);
        return (canvas.invocations.last.positionalArguments[1] as Paint).shader;
      }

      final first = shaderOf();
      expect(first, isNotNull);
      area.reset();
      expect(shaderOf(), same(first));
    });

    test('shaderRect 变化时重建 shader', () {
      final area = painterOf(const AreaStyle(gradient: LinearGradient(colors: [_red, _blue])));
      Shader? shaderOf(Rect rect) {
        area.paintPolygon(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], shaderRect: rect);
        return (canvas.invocations.last.positionalArguments[1] as Paint).shader;
      }

      final first = shaderOf(_rect);
      expect(shaderOf(_rect), same(first));
      expect(shaderOf(const Rect.fromLTRB(0, 0, 80, 40)), isNot(same(first)));
    });

    test('没有取值函数时断言失败, ...With 可用', () {
      final area = AreaPainter();
      expect(() => area.paintPolygon(canvas, const [Offset(0, 0), Offset(1, 1)]), throwsAssertionError);
      area.paintPolygonWith(canvas, const [Offset(0, 0), Offset(1, 1)], const AreaStyle(color: _red));
      expect(canvas.countOf(#drawPath), 1);
    });

    test('color 与 gradient 都为空时断言失败', () {
      expect(AreaStyle.new, throwsAssertionError);
    });
  });

  group('分色', () {
    /// 铺满 40x40 的区域, 分界线在 y = [split]。
    Future<Color Function(int, int)> paintSplit(AreaStyle style, double split) {
      final area = painterOf(style);
      return _rasterize(
        (c) => area.paintPolygon(
          c,
          const [Offset(0, 0), Offset(40, 0), Offset(40, 40), Offset(0, 40)],
          shaderRect: _rect,
          split: split,
        ),
      );
    }

    test('纯色: 分界线上下一像素分别是上方色与下方色', () async {
      final pixel = await paintSplit(const AreaStyle(color: _red, belowColor: _blue), 20);
      expect(pixel(5, 19), _red);
      expect(pixel(5, 20), _blue);
    });

    test('渐变: 各自铺在分界线两侧, 离分界越远越不透明', () async {
      final pixel = await paintSplit(
        AreaStyle(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [_red.withAlpha(0), _red],
          ),
          belowGradient: LinearGradient(colors: [_blue.withAlpha(0), _blue]),
        ),
        20,
      );
      expect(pixel(5, 2).a, greaterThan(pixel(5, 17).a), reason: '上方 begin 在下方, 方向要反过来');
      expect(pixel(5, 38).a, greaterThan(pixel(5, 23).a));
      expect(pixel(5, 2).r, greaterThan(pixel(5, 2).b));
      expect(pixel(5, 38).b, greaterThan(pixel(5, 38).r));
    });

    test('分界线在参照矩形之外时只剩一侧', () async {
      final above = await paintSplit(const AreaStyle(color: _red, belowColor: _blue), -10);
      expect([above(5, 1), above(5, 38)], [_blue, _blue]);
      final below = await paintSplit(const AreaStyle(color: _red, belowColor: _blue), 60);
      expect([below(5, 1), below(5, 38)], [_red, _red]);
    });

    test('不传 split 时忽略下方着色', () async {
      final area = painterOf(const AreaStyle(color: _red, belowColor: _blue));
      final pixel = await _rasterize(
        (c) => area.paintPolygon(c, const [Offset(0, 0), Offset(40, 0), Offset(40, 40), Offset(0, 40)]),
      );
      expect(pixel(5, 38), _red);
    });

    test('分色时非 LinearGradient 断言失败', () {
      final area = painterOf(
        const AreaStyle(
          gradient: RadialGradient(colors: [_red, _blue]),
          belowColor: _blue,
        ),
      );
      expect(() => area.paintPolygon(canvas, const [Offset(0, 0), Offset(1, 1)], split: 1), throwsAssertionError);
    });
  });

  group('平滑', () {
    const upper = [Offset(0, 10), Offset(10, 30), Offset(20, 5), Offset(30, 25)];
    const lower = [Offset(0, 35), Offset(10, 38), Offset(20, 32), Offset(30, 39)];

    test('paintToBaseline: 边为曲线, 与同 smoothness 的 SmoothCurve 一致, 基准线闭合', () {
      AreaPainter(style: () => const AreaStyle(color: _red, smoothness: 0.6)).paintToBaseline(canvas, upper, 40);
      final path = canvas.rawPaths.single;
      expect(path.getBounds(), const Rect.fromLTRB(0, 5, 30, 40));
      final mid = SmoothCurve.pointAt(upper, 0, 0.5, 0.6);
      expect(mid, isNot(Offset.lerp(upper[0], upper[1], 0.5)));
      // 中点正下方在填充内, 正上方在填充外。
      expect(path.contains(mid + const Offset(0, 0.5)), isTrue);
      expect(path.contains(mid - const Offset(0, 0.5)), isFalse);
    });

    test('paintBand: 上下沿都是曲线并闭合', () {
      AreaPainter(style: () => const AreaStyle(color: _red, smoothness: 0.6)).paintBand(canvas, upper, lower);
      final path = canvas.rawPaths.single;
      for (var i = 0; i < 3; i++) {
        final top = SmoothCurve.pointAt(upper, i, 0.5, 0.6), bottom = SmoothCurve.pointAt(lower, i, 0.5, 0.6);
        expect(path.contains(Offset(top.dx, (top.dy + bottom.dy) / 2)), isTrue);
        expect(path.contains(top - const Offset(0, 0.5)), isFalse);
        expect(path.contains(bottom + const Offset(0, 0.5)), isFalse);
      }
    });

    test('paintPolygon 不受 smoothness 影响', () {
      AreaPainter(style: () => const AreaStyle(color: _red, smoothness: 1)).paintPolygon(canvas, upper);
      final mid = Offset.lerp(upper[0], upper[1], 0.5)!;
      final path = canvas.rawPaths.single;
      expect(path.contains(mid + const Offset(0.3, 0.5)), isTrue);
      expect(const AreaStyle(color: _red, smoothness: 0.5), isNot(const AreaStyle(color: _red)));
    });
  });

  group('AreaStyle.copyWith', () {
    const base = AreaStyle(
      color: _red,
      gradient: LinearGradient(colors: [_red, _blue]),
      belowColor: _blue,
      belowGradient: LinearGradient(colors: [_blue, _red]),
      smoothness: 0.5,
    );

    test('不传参: 新实例, 相等且哈希相同', () {
      final copy = base.copyWith();
      expect(identical(copy, base), isFalse);
      expect(copy, base);
      expect(copy.hashCode, base.hashCode);
    });

    test('只改传入的字段', () {
      const other = LinearGradient(colors: [_blue, _blue]);
      final fields = <String, (AreaStyle, Object? Function(AreaStyle))>{
        'color': (base.copyWith(color: _blue), (s) => s.color),
        'gradient': (base.copyWith(gradient: other), (s) => s.gradient),
        'belowColor': (base.copyWith(belowColor: _red), (s) => s.belowColor),
        'belowGradient': (base.copyWith(belowGradient: other), (s) => s.belowGradient),
        'smoothness': (base.copyWith(smoothness: 0.2), (s) => s.smoothness),
      };
      for (final MapEntry(key: name, value: (copy, read)) in fields.entries) {
        expect(read(copy), isNot(read(base)), reason: '$name 应被覆盖');
        expect(copy, isNot(base), reason: name);
      }
      expect(base.copyWith(smoothness: 0.2).color, base.color);
    });
  });
}
