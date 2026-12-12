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

import '../painting_doubles.dart';
import '../recording_canvas.dart';

const _red = Color(0xFFFF0000);
const _rounded = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4)));
const _bubble = BubbleBorder(borderRadius: BorderRadius.all(Radius.circular(4)), arrowSize: Size(10, 6));

/// 记录 == 调用次数的 TextStyle; 用来区分 identical 快路径与深比较。
class _CountingTextStyle extends TextStyle {
  const _CountingTextStyle(this.compares) : super(fontSize: 10);

  /// 只用第 0 个元素计数。
  final List<int> compares;

  @override
  bool operator ==(Object other) {
    compares[0]++;
    return super == other;
  }

  // hash_and_equals 要求与 == 成对覆写; 哈希语义不变。
  @override
  // ignore: unnecessary_overrides
  int get hashCode => super.hashCode;
}

void main() {
  const red = _red;
  const blue = Color(0xFF0000FF);
  const rounded = _rounded;
  const arrowSize = Size(10, 6);

  // FlutterTest 字体: 每个字形宽高都等于字号。
  const style = LabelStyle(
    text: TextStyle(fontSize: 10),
    padding: EdgeInsets.all(4),
    decoration: ShapeDecoration(color: red, shape: rounded),
  );
  const bubbleStyle = LabelStyle(
    text: TextStyle(fontSize: 10),
    padding: EdgeInsets.all(4),
    decoration: ShapeDecoration(
      color: red,
      shape: BubbleBorder(
        borderRadius: BorderRadius.all(Radius.circular(4)),
        direction: AxisDirection.down,
        arrowSize: arrowSize,
      ),
    ),
  );

  late LabelPainter label;
  late RecordingCanvas canvas;
  var builds = 0;

  Object Function() counted(Object content) => () {
    builds++;
    return content;
  };

  List<Symbol> calls() => canvas.invocations.map((i) => i.memberName).toList();

  setUp(() {
    resetBoxCounts();
    label = LabelPainter();
    canvas = RecordingCanvas();
    builds = 0;
  });

  tearDown(() => label.dispose());

  group('摆放', () {
    test('body = 文本尺寸 + padding, 落在 anchor 的对齐点上', () {
      final body = label.paintWith(
        canvas,
        'abc',
        style,
        anchor: const Offset(10, 20),
      );
      expect(body, const Rect.fromLTWH(10, 20, 38, 18));
      expect(canvas.paragraphOffsets.single, const Offset(14, 24));
    });

    test('带 BubbleBorder 时 body 不含箭头外延', () {
      const anchor = Offset(100, 100);
      final body = label.paintWith(
        canvas,
        'abc',
        bubbleStyle,
        anchor: anchor,
        align: Alignment.bottomCenter,
      );
      expect(body.size, const Size(38, 18));
      expect(body.bottom + arrowSize.height, anchor.dy);
      expect(body.center.dx, anchor.dx);
      // 箭头路径伸到 anchor。
      expect(canvas.pathBounds.single.bottom, anchor.dy);
    });

    test('带 BubbleBorder 时外延参与 bounds 夹取', () {
      const bounds = Rect.fromLTWH(0, 0, 200, 100);
      final body = label.paintWith(
        canvas,
        'abc',
        bubbleStyle,
        anchor: const Offset(100, 150),
        align: Alignment.bottomCenter,
        bounds: bounds,
      );
      expect(body.bottom + arrowSize.height, lessThanOrEqualTo(bounds.bottom));
      expect(canvas.pathBounds.single.bottom, lessThanOrEqualTo(bounds.bottom));
    });

    test('bounds 限制可用宽度', () {
      const bounds = Rect.fromLTWH(0, 0, 40, 100);
      final body = label.paintWith(
        canvas,
        'abcdefghij',
        style,
        anchor: Offset.zero,
        bounds: bounds,
      );
      expect(body.width, lessThanOrEqualTo(bounds.width));
    });

    test('minWidth 撑开容器(含 padding)', () {
      final body = label.paintWith(
        canvas,
        'a',
        style,
        anchor: Offset.zero,
        minWidth: 100,
      );
      expect(body.width, 100);
    });
  });

  group('measure', () {
    test('外框 = 文本 + padding + 箭头外延, 与 paint 的 body 一致', () {
      expect(label.measureWith('abc', style), const Size(38, 18));
      final size = label.measureWith('abc', bubbleStyle);
      expect(size, const Size(38, 18 + 6));
      final body = label.paintWith(
        canvas,
        'abc',
        bubbleStyle,
        anchor: Offset.zero,
      );
      expect(body.size, const Size(38, 18));
    });

    test('bounds 与 minWidth 和 paint 同样参与排版约束', () {
      const bounds = Rect.fromLTWH(0, 0, 40, 100);
      expect(label.measureWith('abcdefghij', style, bounds: bounds).width, lessThanOrEqualTo(40));
      expect(label.measureWith('a', style, minWidth: 100).width, 100);
    });

    test('随后同参 paint 命中排版缓存, 不再 build', () {
      label.measureWith(
        'k',
        bubbleStyle,
        build: counted('abc'),
        bounds: const Rect.fromLTWH(0, 0, 200, 100),
      );
      label.paintWith(
        canvas,
        'k',
        bubbleStyle,
        build: counted('abc'),
        anchor: Offset.zero,
        bounds: const Rect.fromLTWH(0, 0, 200, 100),
      );
      expect(builds, 1);
    });
  });

  group('构造时的样式', () {
    test('style 只在首次绘制时取值, 之后 paint 与 measure 都不再取', () {
      var resolves = 0;
      final local = LabelPainter(
        style: () {
          resolves++;
          return style;
        },
      );
      addTearDown(local.dispose);

      final body = local.paint(canvas, 'abc', anchor: const Offset(10, 20));
      expect(local.measure('abc'), const Size(38, 18));
      local.paint(canvas, 'abc', anchor: Offset.zero);

      expect(body, const Rect.fromLTWH(10, 20, 38, 18));
      expect(resolves, 1);
    });

    test('reset 后下一次绘制重新取值, 用上新样式', () {
      var current = style;
      var resolves = 0;
      final local = LabelPainter(
        style: () {
          resolves++;
          return current;
        },
      );
      addTearDown(local.dispose);

      local.paint(canvas, 'abc', anchor: Offset.zero);
      current = style.copyWith(text: const TextStyle(fontSize: 12));
      expect(local.paint(canvas, 'abc', anchor: Offset.zero).size, const Size(38, 18), reason: 'reset 前沿用旧样式');

      local.reset();
      expect(local.paint(canvas, 'abc', anchor: Offset.zero).size, const Size(36 + 8, 12 + 8));
      expect(resolves, 2);
    });

    test('没有 style 时 paint 与 measure 断言失败', () {
      expect(() => label.paint(canvas, 'abc', anchor: Offset.zero), throwsAssertionError);
      expect(() => label.measure('abc'), throwsAssertionError);
    });
  });

  group('缓存', () {
    test('同一 style 实例连续 paint 走快路径, 不重复 build', () {
      label.paintWith(
        canvas,
        'k',
        style,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      label.paintWith(
        canvas,
        'k',
        style,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      expect(builds, 1);
    });

    test('只换背景色时不 build, 装饰已更新', () {
      label.paintWith(
        canvas,
        'k',
        style,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      final recolored = style.copyWith(
        decoration: const ShapeDecoration(color: blue, shape: rounded),
      );
      canvas.clear();
      label.paintWith(
        canvas,
        'k',
        recolored,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      expect(builds, 1);
      final paint = canvas.invocations.firstWhere((i) => i.memberName == #drawRRect).positionalArguments[1] as Paint;
      expect(paint.color, blue);
    });

    test('排版字段变化时重新 build', () {
      label.paintWith(
        canvas,
        'k',
        style,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      final bigger = style.copyWith(text: const TextStyle(fontSize: 12));
      final body = label.paintWith(
        canvas,
        'k',
        bigger,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      expect(builds, 2);
      expect(body.size, const Size(36 + 8, 12 + 8));
    });

    test('AnchoredBorder 锚点变化时箭头跟随', () {
      label.paintWith(
        canvas,
        'abc',
        bubbleStyle,
        anchor: const Offset(100, 100),
        align: Alignment.bottomCenter,
      );
      label.paintWith(
        canvas,
        'abc',
        bubbleStyle,
        anchor: const Offset(150, 80),
        align: Alignment.bottomCenter,
      );
      final [first, second] = canvas.pathBounds;
      expect(first.bottom, 100);
      expect(second.bottom, 80);
      expect(second.center.dx - first.center.dx, 50);
    });

    test('值相等的新实例替换旧实例: 不清排版缓存、不重建装饰, 之后走 identical 快路径', () {
      final compares = [0];
      final decoration = probeDecoration();
      LabelStyle make() =>
          LabelStyle(text: _CountingTextStyle(compares), padding: const EdgeInsets.all(4), decoration: decoration);
      final a = make();
      final b = make();
      expect(identical(a, b), isFalse);
      expect(a, b);

      label.paintWith(
        canvas,
        'k',
        a,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      label.paintWith(
        canvas,
        'k',
        b,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      expect(builds, 1);
      expect(boxCounts, (created: 1, disposed: 0));

      // b 已成为当前实例: 继续传 b 不再深比较。
      compares[0] = 0;
      for (var i = 0; i < 3; i++) {
        label.paintWith(
          canvas,
          'k',
          b,
          build: counted('abc'),
          anchor: Offset.zero,
        );
      }
      expect(compares[0], 0);
      expect(builds, 1);
      expect(boxCounts.created, 1);
    });

    test('标签整体平移且未被夹取时 BoxPainter 复用, 不再 anchorTo, 箭头跟着平移', () {
      final probe = ProbeBorder();
      final probed = LabelStyle(
        text: const TextStyle(fontSize: 10),
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(color: red, shape: probe),
      );
      label.paintWith(
        canvas,
        'abc',
        probed,
        anchor: const Offset(100, 100),
        align: Alignment.bottomCenter,
      );
      label.paintWith(
        canvas,
        'abc',
        probed,
        anchor: const Offset(150, 80),
        align: Alignment.bottomCenter,
      );
      // body 38 x 18, 箭头高 6: anchor 相对 body 左上角恒为 (19, 24)。
      expect(probe.anchors, [const Offset(19, 24)]);
      final [first, second] = canvas.pathBounds;
      expect(second, first.shift(const Offset(50, -20)));
    });

    test('贴边夹取后重新 anchorTo, 箭头夹在安全区内', () {
      final probe = ProbeBorder();
      final probed = LabelStyle(
        text: const TextStyle(fontSize: 10),
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(color: red, shape: probe),
      );
      const bounds = Rect.fromLTWH(0, 0, 200, 100);
      label.paintWith(
        canvas,
        'abc',
        probed,
        anchor: const Offset(100, 50),
        align: Alignment.bottomCenter,
      );
      final body = label.paintWith(
        canvas,
        'abc',
        probed,
        anchor: const Offset(2, 50),
        align: Alignment.bottomCenter,
        bounds: bounds,
      );
      expect(body.left, bounds.left);
      expect(probe.anchors, [const Offset(19, 24), const Offset(2, 24)]);

      final path = canvas.invocations.lastWhere((i) => i.memberName == #drawPath).positionalArguments[0] as Path;
      const safe = 4 + 5.0; // 圆角 + 半个根宽
      expect(path.contains(Offset(body.left + safe, body.bottom + arrowSize.height - 0.5)), isTrue);
      expect(path.contains(Offset(2, body.bottom + arrowSize.height - 0.5)), isFalse);
    });

    test('阴影的箭头随阴影一起偏移', () {
      const shift = Offset(3, 2);
      const shadowed = LabelStyle(
        text: TextStyle(fontSize: 10),
        padding: EdgeInsets.all(4),
        decoration: ShapeDecoration(
          color: red,
          shadows: [BoxShadow(offset: shift)],
          shape: _bubble,
        ),
      );
      const anchor = Offset(100, 100);
      label.paintWith(
        canvas,
        'abc',
        shadowed,
        anchor: anchor,
        align: Alignment.bottomCenter,
      );
      final [shadow, fill] = [
        for (final i in canvas.invocations.where((i) => i.memberName == #drawPath)) i.positionalArguments[0] as Path,
      ];
      const nearTip = Offset(0, -0.5);
      expect(fill.contains(anchor + nearTip), isTrue);
      expect(shadow.contains(anchor + shift + nearTip), isTrue);
      expect(shadow.contains(anchor + nearTip), isFalse);
    });

    test('reset 释放 BoxPainter, 之后同 key 重新 build 并重建装饰', () {
      final decoration = probeDecoration();
      final probed = LabelStyle(text: const TextStyle(fontSize: 10), decoration: decoration);
      label.paintWith(
        canvas,
        'k',
        probed,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      label.reset();
      expect(boxCounts.disposed, 1);
      label.paintWith(
        canvas,
        'k',
        probed,
        build: counted('abc'),
        anchor: Offset.zero,
      );
      expect(builds, 2);
      expect(boxCounts.created, 2);
    });

    test('dispose 释放 TextPainter 的段落与装饰的 BoxPainter', () {
      // TextPainter 本身的释放由 TextLayoutCache 的 debugDisposed 用例覆盖; 这里经段落间接观测。
      final decoration = probeDecoration();
      final probed = LabelStyle(text: const TextStyle(fontSize: 10), decoration: decoration);
      final local = LabelPainter(capacity: 2);
      local.paintWith(canvas, 'a', probed, anchor: Offset.zero);
      local.paintWith(canvas, 'b', probed, anchor: Offset.zero);
      final paragraphs = [
        for (final i in canvas.invocations.where((i) => i.memberName == #drawParagraph))
          i.positionalArguments[0] as ui.Paragraph,
      ];
      expect(paragraphs, hasLength(2));
      expect(paragraphs.any((p) => p.debugDisposed), isFalse);

      local.dispose();
      expect(paragraphs.every((p) => p.debugDisposed), isTrue);
      expect(boxCounts, (created: 1, disposed: 1));
    });
  });

  group('capHeight', () {
    const capStyle = LabelStyle(
      text: TextStyle(fontSize: 10),
      padding: EdgeInsets.fromLTRB(4, 6, 4, 2),
      capHeight: 0.7,
    );

    Offset paragraphOffset() =>
        canvas.invocations.lastWhere((i) => i.memberName == #drawParagraph).positionalArguments[1] as Offset;

    test('null 时文字画在 padding 左上角', () {
      final body = label.paintWith(canvas, 'S', style, anchor: Offset.zero);
      expect(paragraphOffset(), body.topLeft + const Offset(4, 4));
    });

    test('基线以上 capHeight 那一段在内容区竖直居中, body 与尺寸不变', () {
      final body = label.paintWith(canvas, 'S', capStyle, anchor: const Offset(10, 10));
      final reference = TextPainter(
        text: const TextSpan(text: 'S', style: TextStyle(fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      final baseline = reference.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      reference.dispose();

      final offset = paragraphOffset();
      final content = capStyle.padding.deflateRect(body);
      expect(offset.dx, content.left);
      // 大写字母占基线以上 0.7 * 10 = 7。
      expect(offset.dy + baseline - 7 / 2, moreOrLessEquals(content.center.dy));
      expect(label.measureWith('S', capStyle), body.size);
      expect(body.size, label.measureWith('S', capStyle.copyWith(capHeight: 0.5)));
    });

    test('行内图片随文字一起平移', () {
      final image = solidImage(4, 4);
      RawImageSpan span() => RawImageSpan(image, const Size(10, 10));
      final body = label.paintWith(canvas, 'img', capStyle, build: span, anchor: Offset.zero);
      final shift = paragraphOffset().dy - (body.top + capStyle.padding.top);
      expect(shift, isNot(0));

      final plain = RecordingCanvas();
      final other = LabelPainter();
      other.paintWith(
        plain,
        'img',
        LabelStyle(text: capStyle.text, padding: capStyle.padding),
        build: span,
        anchor: Offset.zero,
      );
      expect(canvas.imageDstRects.single, plain.imageDstRects.single.shift(Offset(0, shift)));
      other.dispose();
      image.dispose();
    });
  });

  group('绘制指令序列', () {
    test('纯色圆角矩形: drawRRect + drawParagraph', () {
      final body = label.paintWith(canvas, 'abc', style, anchor: Offset.zero);
      expect(calls(), [#drawRRect, #drawParagraph]);
      expect(canvas.rrectBounds.single, body);
    });

    test('带边框: 填充 → 文字 → 边框, 边框压在文字之上', () {
      label.paintWith(
        canvas,
        'abc',
        const LabelStyle(
          text: TextStyle(fontSize: 10),
          padding: EdgeInsets.all(4),
          decoration: ShapeDecoration(
            color: red,
            shape: RoundedRectangleBorder(
              side: BorderSide(width: 2),
              borderRadius: BorderRadius.all(Radius.circular(4)),
            ),
          ),
        ),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawRRect, #drawParagraph, #drawDRRect]);
    });

    test('无装饰: 只有 drawParagraph', () {
      label.paintWith(
        canvas,
        'abc',
        const LabelStyle(text: TextStyle(fontSize: 10)),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawParagraph]);
    });

    test('带图片: drawRRect + drawParagraph + drawImageRect, 目标框尺寸等于 RawImageSpan.size', () {
      final image = solidImage(4, 4);
      const size = Size(12, 12);
      final body = label.paintWith(
        canvas,
        'img',
        style,
        build: () => TextSpan(
          children: [
            RawImageSpan(image, size),
            const TextSpan(text: 'ab'),
          ],
        ),
        anchor: const Offset(10, 10),
      );
      expect(calls(), [#drawRRect, #drawParagraph, #drawImageRect]);
      final dst = canvas.imageDstRects.single;
      expect(dst.size, size);
      expect(dst.topLeft.dx, body.left + 4);
      expect(body.deflate(4).contains(dst.center), isTrue);
      final paint = canvas.invocations.last.positionalArguments[3] as Paint;
      expect(paint.filterQuality, FilterQuality.low);
      image.dispose();
    });

    test('drawImageRect 的采样质量取自 RawImageSpan.filterQuality', () {
      final image = solidImage(4, 4);
      label.paintWith(
        canvas,
        'img-medium',
        style,
        build: () => RawImageSpan(image, const Size(12, 12), filterQuality: FilterQuality.medium),
        anchor: Offset.zero,
      );
      expect(calls().last, #drawImageRect);
      final paint = canvas.invocations.last.positionalArguments[3] as Paint;
      expect(paint.filterQuality, FilterQuality.medium);
      image.dispose();
    });

    test('RawImageSpan 带 shape: 裁成圆形再画边框, 裁切不泄漏给后续绘制', () {
      final image = solidImage(4, 4);
      const ring = CircleBorder(side: BorderSide(color: Color(0xFFFFFFFF), width: 2));
      label.paintWith(
        canvas,
        'img-circle',
        style,
        build: () => RawImageSpan(image, const Size(12, 12), shape: ring),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawRRect, #drawParagraph, #save, #clipRRect, #drawImageRect, #restore, #drawCircle]);
      final dst = canvas.imageDstRects.single;
      final clip = canvas.invocations.firstWhere((i) => i.memberName == #clipRRect).positionalArguments[0] as RRect;
      // 正圆内轮廓: 边框整线宽内收。
      expect(clip.outerRect, Rect.fromCircle(center: dst.center, radius: 6 - 2));
      expect(clip.tlRadiusX, 4);
      image.dispose();
    });

    test('RawImageSpan 带其他 shape: 按内轮廓 clipPath', () {
      final image = solidImage(4, 4);
      const star = StarBorder(side: BorderSide(color: Color(0xFFFFFFFF), width: 2));
      label.paintWith(
        canvas,
        'img-star',
        style,
        build: () => RawImageSpan(image, const Size(12, 12), shape: star),
        anchor: Offset.zero,
      );
      final sequence = calls();
      final clipAt = sequence.indexOf(#clipPath);
      expect(sequence.sublist(clipAt - 1, clipAt + 3), [#save, #clipPath, #drawImageRect, #restore]);
      final dst = canvas.imageDstRects.single;
      final clip = canvas.invocations[clipAt].positionalArguments[0] as Path;
      expect(clip.getBounds(), star.getInnerPath(dst).getBounds());
      image.dispose();
    });

    test('RawImageSpan 没有 shape 时不 save, 不裁切', () {
      final image = solidImage(4, 4);
      label.paintWith(
        canvas,
        'img-plain',
        style,
        build: () => RawImageSpan(image, const Size(12, 12)),
        anchor: Offset.zero,
      );
      expect(calls(), isNot(contains(#save)));
      expect(calls(), isNot(contains(#clipRRect)));
      image.dispose();
    });

    test('截断掉 RawImageSpan 后占位框少于 span: 不越界, 只画剩下的', () {
      final image = solidImage(4, 4);
      const size = Size(10, 10);
      const truncated = LabelStyle(text: TextStyle(fontSize: 10, overflow: TextOverflow.ellipsis), maxLines: 1);
      label.paintWith(
        canvas,
        'img',
        truncated,
        build: () => TextSpan(
          children: [
            RawImageSpan(image, size),
            const TextSpan(text: 'abcdefghij'),
            RawImageSpan(image, size),
          ],
        ),
        anchor: Offset.zero,
        bounds: const Rect.fromLTWH(0, 0, 50, 100),
      );
      expect(calls(), [#drawParagraph, #drawImageRect]);
      expect(canvas.imageDstRects.single, Offset.zero & size);
      image.dispose();
    });
  });
}
