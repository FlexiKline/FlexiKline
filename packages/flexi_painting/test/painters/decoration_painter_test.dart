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

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flexi_painting/src/painters/decoration_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../painting_doubles.dart';
import '../recording_canvas.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _rounded = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4)));
const _bubble = BubbleBorder(borderRadius: BorderRadius.all(Radius.circular(4)), arrowSize: Size(10, 6));

void main() {
  const body = Rect.fromLTWH(10, 20, 40, 18);

  late DecorationPainter painter;
  late RecordingCanvas canvas;

  setUp(() {
    resetBoxCounts();
    painter = DecorationPainter();
    canvas = RecordingCanvas();
  });

  tearDown(() => painter.dispose());

  group('BoxPainter 缓存', () {
    test('同一 decoration 实例跨帧只 createBoxPainter 一次, body 平移不重建', () {
      final decoration = probeDecoration();
      for (var i = 0; i < 3; i++) {
        painter.paintBackground(canvas, decoration, body.shift(Offset(i * 10, 0)), Offset.zero);
      }
      expect(boxCounts, (created: 1, disposed: 0));
      expect(canvas.rrectBounds, [body, body.shift(const Offset(10, 0)), body.shift(const Offset(20, 0))]);
    });

    test('非圆角矩形的形状随 body 平移时, BoxPainter 复用同一条轮廓路径', () {
      final raw = _RawPaths();
      const decoration = ShapeDecoration(color: _red, shape: _bubble);
      for (var i = 0; i < 3; i++) {
        final moved = body.shift(Offset(0, i * 10.0));
        painter.paintBackground(raw, decoration, moved, moved.bottomCenter);
      }
      expect(raw.paths, hasLength(3));
      expect(raw.paths.every((p) => identical(p, raw.paths.first)), isTrue, reason: '平移不让 BoxPainter 的 rect 缓存失效');
    });

    test('值相等的另一个实例换进来不重建', () {
      final a = probeDecoration();
      final b = probeDecoration();
      expect(identical(a, b), isFalse);
      expect(a, b);
      painter.paintBackground(canvas, a, body, Offset.zero);
      painter.paintBackground(canvas, b, body, Offset.zero);
      painter.paintBackground(canvas, b, body, Offset.zero);
      expect(boxCounts, (created: 1, disposed: 0));
    });

    test('decoration 值不等时释放旧的再建新的, 用新颜色绘制', () {
      final red = probeDecoration();
      final blue = probeDecoration(color: _blue);
      painter.paintBackground(canvas, red, body, Offset.zero);
      canvas.clear();
      painter.paintBackground(canvas, blue, body, Offset.zero);
      expect(boxCounts, (created: 2, disposed: 1));
      final paint = canvas.invocations.firstWhere((i) => i.memberName == #drawRRect).positionalArguments[1] as Paint;
      expect(paint.color, _blue);
    });

    test('decoration 为 null: 释放旧 BoxPainter、不画、返回 null; 再传原 decoration 时重建', () {
      final decoration = probeDecoration();
      painter.paintBackground(canvas, decoration, body, Offset.zero);
      canvas.clear();
      expect(painter.paintBackground(canvas, null, body, Offset.zero), isNull);
      painter.paintBorder(canvas, body);
      expect(boxCounts.disposed, 1);
      expect(canvas.invocations, isEmpty);

      painter.paintBackground(canvas, decoration, body, Offset.zero);
      expect(boxCounts.created, 2);
    });

    test('AnchoredBorder: 相对锚点不变时复用, 变化时重建', () {
      final probe = ProbeBorder();
      final decoration = ShapeDecoration(color: _red, shape: probe);
      const first = Rect.fromLTWH(81, 76, 38, 18);
      painter.paintBackground(canvas, decoration, first, const Offset(100, 100));
      // body 与 anchor 同步平移: 相对锚点恒为 (19, 24)。
      painter.paintBackground(canvas, decoration, first.shift(const Offset(50, -20)), const Offset(150, 80));
      expect(probe.anchors, [const Offset(19, 24)]);

      // body 被夹到左边界, 锚点相对位置变了。
      painter.paintBackground(canvas, decoration, const Rect.fromLTWH(0, 76, 38, 18), const Offset(2, 100));
      expect(probe.anchors, [const Offset(19, 24), const Offset(2, 24)]);
    });

    test('reset 与 dispose 各自释放 BoxPainter; reset 后可继续使用', () {
      final decoration = probeDecoration();
      painter.paintBackground(canvas, decoration, body, Offset.zero);
      painter.reset();
      expect(boxCounts, (created: 1, disposed: 1));
      painter.paintBackground(canvas, decoration, body, Offset.zero);
      expect(boxCounts.created, 2);

      final local = DecorationPainter();
      local.paintBackground(canvas, probeDecoration(), body, Offset.zero);
      local.dispose();
      expect(boxCounts, (created: 3, disposed: 2));
    });
  });

  group('背景与边框分开画', () {
    const side = BorderSide(color: _blue, width: 2);

    test('paintBackground 只画填充, paintBorder 再画边框', () {
      const decoration = ShapeDecoration(
        color: _red,
        shape: RoundedRectangleBorder(side: side, borderRadius: BorderRadius.all(Radius.circular(4))),
      );
      painter.paintBackground(canvas, decoration, body, Offset.zero);
      expect(canvas.invocations.map((i) => i.memberName), [#drawRRect]);
      painter.paintBorder(canvas, body);
      // 内侧边框画成内外两层圆角矩形之间的环。
      expect(canvas.invocations.map((i) => i.memberName), [#drawRRect, #drawDRRect]);
      final border = canvas.invocations.last.positionalArguments[2] as Paint;
      expect(border.color, _blue);
      // 边框不透明: 纯色填充内缩半个边框宽, 与整体画 ShapeDecoration 时一致。
      expect(canvas.rrectBounds.single, body.deflate(1));
    });

    test('阴影也画在背景里, 早于边框', () {
      const decoration = ShapeDecoration(
        color: _red,
        shadows: [BoxShadow(color: _blue, spreadRadius: 2)],
        shape: CircleBorder(side: side),
      );
      painter.paintBackground(canvas, decoration, body, Offset.zero);
      final background = canvas.invocations.length;
      painter.paintBorder(canvas, body);
      expect(canvas.invocations.map((i) => i.memberName).take(background), everyElement(isNot(#drawPath)));
      expect(canvas.invocations.skip(background).map((i) => i.memberName), [#drawCircle]);
    });

    test('BubbleBorder: 边框用与背景同一个已对准的形状', () {
      const decoration = ShapeDecoration(
        color: _red,
        shape: BubbleBorder(side: side, arrowSize: Size(10, 6)),
      );
      const anchor = Offset(30, 44);
      painter.paintBackground(canvas, decoration, body, anchor);
      canvas.clear();
      painter.paintBorder(canvas, body);
      // 边框描在轮廓内侧, 与对准后的形状单独描边得到同一条路径。
      final expected = RecordingCanvas();
      const BubbleBorder(side: side, arrowSize: Size(10, 6)).anchorTo(anchor - body.topLeft).paint(expected, body);
      expect(canvas.pathBounds.single, expected.pathBounds.single);
    });

    test('没有画过背景时 paintBorder 不画', () {
      painter.paintBorder(canvas, body);
      expect(canvas.invocations, isEmpty);
    });
  });

  group('返回形状', () {
    test('非 AnchoredBorder: 原样返回 decoration.shape', () {
      const decoration = ShapeDecoration(color: _red, shape: _rounded);
      expect(identical(painter.paintBackground(canvas, decoration, body, Offset.zero), decoration.shape), isTrue);
    });

    test('BubbleBorder: 返回 anchorTo(anchor - body.topLeft) 之后的形状, 跨帧复用时仍返回它', () {
      const decoration = ShapeDecoration(color: _red, shape: _bubble);
      const anchor = Offset(30, 44);
      final shape = painter.paintBackground(canvas, decoration, body, anchor);
      expect(shape, _bubble.anchorTo(anchor - body.topLeft));
      expect(painter.paintBackground(canvas, decoration, body, anchor), shape);
    });
  });

  test('纯色圆角矩形落在 body 上', () {
    painter.paintBackground(canvas, const ShapeDecoration(color: _red, shape: _rounded), body, Offset.zero);
    expect(canvas.rrectBounds.single, body);
  });

  test('BorderRadiusDirectional 按 ltr 解析, 不断言', () {
    const decoration = ShapeDecoration(
      color: _red,
      shape: RoundedRectangleBorder(
        side: BorderSide(width: 1),
        borderRadius: BorderRadiusDirectional.only(topStart: Radius.circular(4)),
      ),
    );
    expect(() => painter.paintBackground(canvas, decoration, body, Offset.zero), returnsNormally);
    expect((canvas.invocations.first.positionalArguments[0] as RRect).tlRadius, const Radius.circular(4));
  });
}

/// 原样记下 drawPath 收到的 Path 实例, 不做坐标换算, 用于判断 BoxPainter 是否复用缓存的路径。
class _RawPaths implements Canvas {
  final paths = <Path>[];

  @override
  void drawPath(Path path, Paint paint) => paths.add(path);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
