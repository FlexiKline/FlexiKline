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

ShapeDecoration _rounded(double radius, {BorderSide side = BorderSide.none}) => ShapeDecoration(
  color: _red,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: side),
);

/// 记录全部调用, 但在 drawImageRect 时抛出, 模拟图片绘制失败。
class _ThrowOnImageCanvas extends RecordingCanvas {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final result = super.noSuchMethod(invocation);
    if (invocation.memberName == #drawImageRect) throw StateError('drawImageRect failed');
    return result;
  }
}

void main() {
  // paintImage 在非 release 模式下访问 PaintingBinding / SchedulerBinding。
  TestWidgetsFlutterBinding.ensureInitialized();

  const arrowSize = Size(10, 6);
  const bubble = BubbleBorder(
    borderRadius: BorderRadius.all(Radius.circular(4)),
    direction: AxisDirection.down,
    arrowSize: arrowSize,
  );
  const bubbleStyle = ImageStyle(
    size: Size(10, 10),
    padding: EdgeInsets.all(2),
    decoration: ShapeDecoration(color: _red, shape: bubble),
  );

  late ImagePainter painter;
  late RecordingCanvas canvas;
  late ui.Image image;

  List<Symbol> calls() => canvas.invocations.map((i) => i.memberName).toList();

  /// 从第一次 save 起的调用; 跳过装饰本身的绘制指令(填充、边框)。
  List<Symbol> afterDecoration() => calls().skipWhile((c) => c != #save).toList();

  Object? argOf(Symbol member) => canvas.invocations.singleWhere((i) => i.memberName == member).positionalArguments[0];

  setUp(() {
    resetBoxCounts();
    painter = ImagePainter();
    canvas = RecordingCanvas();
    image = solidImage(4, 4);
  });

  tearDown(() {
    painter.dispose();
    image.dispose();
  });

  group('摆放', () {
    const style = ImageStyle(size: Size(10, 10), padding: EdgeInsets.all(2));

    test('body = size + padding, 落在 anchor 的对齐点上; 图片画进 padding 以内', () {
      final body = painter.paintWith(
        canvas,
        image,
        style,
        anchor: const Offset(50, 50),
        align: Alignment.center,
      );
      expect(body, const Rect.fromLTWH(43, 43, 14, 14));
      expect(canvas.imageDstRects.single, style.padding.deflateRect(body));
    });

    test('九宫格对齐: body 的对齐点落在 anchor 上', () {
      const anchor = Offset(50, 50);
      for (final align in const [
        Alignment.topLeft,
        Alignment.topCenter,
        Alignment.topRight,
        Alignment.centerLeft,
        Alignment.center,
        Alignment.centerRight,
        Alignment.bottomLeft,
        Alignment.bottomCenter,
        Alignment.bottomRight,
      ]) {
        final body = painter.paintWith(
          canvas,
          image,
          style,
          anchor: anchor,
          align: align,
        );
        expect(body.size, const Size(14, 14), reason: '$align');
        expect(align.withinRect(body), anchor, reason: '$align');
      }
    });

    test('bounds 夹取', () {
      final body = painter.paintWith(
        canvas,
        image,
        style,
        anchor: Offset.zero,
        align: Alignment.bottomRight,
        bounds: const Rect.fromLTWH(0, 0, 100, 100),
      );
      expect(body, const Rect.fromLTWH(0, 0, 14, 14));
    });

    test('BubbleBorder: body 不含箭头外延', () {
      const anchor = Offset(100, 100);
      final body = painter.paintWith(
        canvas,
        image,
        bubbleStyle,
        anchor: anchor,
        align: Alignment.bottomCenter,
      );
      expect(body.size, const Size(14, 14));
      expect(body.bottom + arrowSize.height, anchor.dy);
      expect(body.center.dx, anchor.dx);
    });

    test('BubbleBorder: 外延参与 bounds 夹取', () {
      const bounds = Rect.fromLTWH(0, 0, 200, 100);
      final body = painter.paintWith(
        canvas,
        image,
        bubbleStyle,
        anchor: const Offset(100, 150),
        align: Alignment.bottomCenter,
        bounds: bounds,
      );
      expect(body.bottom + arrowSize.height, lessThanOrEqualTo(bounds.bottom));
      expect(canvas.pathBounds.first.bottom, lessThanOrEqualTo(bounds.bottom));
    });
  });

  group('裁切与指令序列', () {
    test('无 decoration: 只有 drawImageRect, 无 save / clip', () {
      painter.paintWith(
        canvas,
        image,
        const ImageStyle(size: Size(10, 10)),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawImageRect]);
    });

    test('圆角大于 padding: save → clipRRect → drawImageRect → restore', () {
      final body = painter.paintWith(
        canvas,
        image,
        ImageStyle(size: const Size(20, 20), padding: const EdgeInsets.all(2), decoration: _rounded(8)),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawRRect, #save, #clipRRect, #drawImageRect, #restore]);
      expect(argOf(#clipRRect), BorderRadius.circular(8).toRRect(body));
    });

    test('裁切后绘制抛异常: 仍 restore, save 栈平衡', () {
      final throwing = _ThrowOnImageCanvas();
      expect(
        () => painter.paintWith(
          throwing,
          image,
          ImageStyle(size: const Size(20, 20), padding: const EdgeInsets.all(2), decoration: _rounded(8)),
          anchor: Offset.zero,
        ),
        throwsStateError,
      );
      expect(throwing.invocations.map((i) => i.memberName).skipWhile((c) => c != #save).toList(), [
        #save,
        #clipRRect,
        #drawImageRect,
        #restore,
      ]);
    });

    test('padding 盖住圆角: 不裁切', () {
      painter.paintWith(
        canvas,
        image,
        ImageStyle(size: const Size(20, 20), padding: const EdgeInsets.all(4), decoration: _rounded(4)),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawRRect, #drawImageRect]);
    });

    test('圆角 + 边框内收超过 padding: 按 getInnerPath 同一个 RRect 裁切', () {
      const side = BorderSide(width: 2); // 默认 inside, strokeInset = 2。
      final body = painter.paintWith(
        canvas,
        image,
        ImageStyle(
          size: const Size(20, 20),
          padding: const EdgeInsets.all(4),
          decoration: _rounded(4, side: side),
        ),
        anchor: Offset.zero,
      );
      expect(afterDecoration(), [#save, #clipRRect, #drawImageRect, #restore, #drawDRRect]);
      final expected = BorderRadius.circular(4).toRRect(body).deflate(2);
      expect(argOf(#clipRRect), expected);
      // 与 Flutter 自己的内轮廓一致。
      final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: side);
      expect(shape.getInnerPath(body).getBounds(), expected.outerRect);
    });

    test('圆角 + 边框内收被 padding 盖住: 不裁切', () {
      painter.paintWith(
        canvas,
        image,
        ImageStyle(
          size: const Size(20, 20),
          padding: const EdgeInsets.all(6),
          decoration: _rounded(4, side: const BorderSide(width: 2)),
        ),
        anchor: Offset.zero,
      );
      expect(calls(), isNot(contains(#save)));
      expect(calls(), isNot(contains(#clipRRect)));
      expect(calls(), [#drawRRect, #drawImageRect, #drawDRRect]);
    });

    test('CircleBorder 带边框: 填充 → 裁切后的图片 → 边框, 边框压住图片的裁切边', () {
      const side = BorderSide(width: 3);
      final body = painter.paintWith(
        canvas,
        image,
        const ImageStyle(
          size: Size(20, 20),
          decoration: ShapeDecoration(
            color: _red,
            shape: CircleBorder(side: side),
          ),
        ),
        anchor: Offset.zero,
      );
      expect(calls(), [
        #save,
        #translate,
        #drawCircle,
        #restore,
        #save,
        #clipRRect,
        #drawImageRect,
        #restore,
        #drawCircle,
      ]);
      final fill = canvas.invocations.firstWhere((i) => i.memberName == #drawCircle);
      expect((fill.positionalArguments[2] as Paint).style, PaintingStyle.fill);
      final border = canvas.invocations.lastWhere((i) => i.memberName == #drawCircle);
      expect(border.positionalArguments[0], body.center);
      expect((border.positionalArguments[2] as Paint).style, PaintingStyle.stroke);
    });

    test('阴影与填充都画在图片之前, 只有边框在图片之后', () {
      painter.paintWith(
        canvas,
        image,
        ImageStyle(
          size: const Size(20, 20),
          decoration: ShapeDecoration(
            color: _red,
            shadows: const [BoxShadow(color: _red, spreadRadius: 4)],
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(width: 2)),
          ),
        ),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawRRect, #drawRRect, #save, #clipRRect, #drawImageRect, #restore, #drawDRRect]);
    });

    test('某一个角未被盖住时仍裁切', () {
      painter.paintWith(
        canvas,
        image,
        const ImageStyle(
          size: Size(20, 20),
          padding: EdgeInsets.fromLTRB(4, 4, 4, 2),
          decoration: ShapeDecoration(
            color: _red,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.only(bottomRight: Radius.circular(4))),
          ),
        ),
        anchor: Offset.zero,
      );
      expect(afterDecoration(), [#save, #clipRRect, #drawImageRect, #restore]);
    });

    test('clip: false 不裁切', () {
      painter.paintWith(
        canvas,
        image,
        ImageStyle(
          size: const Size(20, 20),
          padding: const EdgeInsets.all(2),
          decoration: _rounded(8),
          clip: false,
        ),
        anchor: Offset.zero,
      );
      expect(calls(), [#drawRRect, #drawImageRect]);
    });

    test('BubbleBorder: clipPath 用对准后的内轮廓, 含箭头', () {
      const anchor = Offset(100, 100);
      painter.paintWith(
        canvas,
        image,
        bubbleStyle,
        anchor: anchor,
        align: Alignment.bottomCenter,
      );
      // 背景平移画布后在原点绘制, 以便标签移动时复用 BoxPainter 的路径缓存。
      expect(calls(), [#save, #translate, #drawPath, #restore, #save, #clipPath, #drawImageRect, #restore]);
      final clip = argOf(#clipPath)! as Path;
      expect(clip.getBounds().bottom, anchor.dy);
      expect(clip.contains(anchor + const Offset(0, -0.5)), isTrue);
    });

    test('BubbleBorder 贴边夹取后: clipPath 与背景路径同一个已对准形状', () {
      final body = painter.paintWith(
        canvas,
        image,
        bubbleStyle,
        anchor: const Offset(2, 100),
        align: Alignment.bottomCenter,
        bounds: const Rect.fromLTWH(0, 0, 200, 200),
      );
      expect(body.left, 0);
      final clip = argOf(#clipPath)! as Path;
      expect(clip.getBounds(), canvas.pathBounds.single);
      // 箭头被夹进安全区, 不再指向 anchor.dx = 2。
      expect(clip.contains(Offset(2, body.bottom + arrowSize.height - 0.5)), isFalse);
    });

    test('style.size 为空: 不画图片, 装饰照画, 仍返回 body', () {
      final body = painter.paintWith(
        canvas,
        image,
        ImageStyle(size: Size.zero, padding: const EdgeInsets.all(4), decoration: _rounded(2)),
        anchor: Offset.zero,
      );
      expect(body, const Rect.fromLTWH(0, 0, 8, 8));
      expect(calls(), [#drawRRect]);
    });
  });

  group('图片绘制参数', () {
    test('fit: contain 按比例缩放并居中', () {
      final wide = solidImage(20, 10);
      painter.paintWith(
        canvas,
        wide,
        const ImageStyle(size: Size(10, 10), fit: BoxFit.contain),
        anchor: Offset.zero,
      );
      expect(canvas.imageDstRects.single, const Rect.fromLTWH(0, 2.5, 10, 5));
      wide.dispose();
    });

    test('默认 fill 拉伸铺满', () {
      final wide = solidImage(20, 10);
      painter.paintWith(
        canvas,
        wide,
        const ImageStyle(size: Size(10, 10)),
        anchor: Offset.zero,
      );
      expect(canvas.imageDstRects.single, Offset.zero & const Size(10, 10));
      wide.dispose();
    });

    test('opacity / filterQuality / colorFilter 透传, 开启抗锯齿', () {
      const filter = ColorFilter.mode(Color(0xFF00FF00), BlendMode.srcIn);
      painter.paintWith(
        canvas,
        image,
        const ImageStyle(
          size: Size(10, 10),
          opacity: 0.5,
          filterQuality: FilterQuality.low,
          colorFilter: filter,
        ),
        anchor: Offset.zero,
      );
      final paint = canvas.invocations.single.positionalArguments[3] as Paint;
      expect(paint.color.a, closeTo(0.5, 0.01));
      expect(paint.filterQuality, FilterQuality.low);
      expect(paint.isAntiAlias, isTrue);
      expect(paint.colorFilter, filter);
    });
  });

  group('BoxPainter 生命周期', () {
    test('同一 style 跨帧不重建; reset 释放后重建; dispose 释放', () {
      final style = ImageStyle(size: const Size(10, 10), decoration: probeDecoration());
      painter.paintWith(canvas, image, style, anchor: Offset.zero);
      painter.paintWith(canvas, image, style, anchor: const Offset(30, 40));
      expect(boxCounts, (created: 1, disposed: 0));

      painter.reset();
      expect(boxCounts.disposed, 1);
      painter.paintWith(canvas, image, style, anchor: Offset.zero);
      expect(boxCounts.created, 2);

      painter.dispose();
      expect(boxCounts.disposed, 2);
    });
  });

  group('构造时的样式', () {
    test('style 只在首次绘制时取值, reset 后下一次绘制重新取值', () {
      var current = const ImageStyle(size: Size(10, 10));
      var resolves = 0;
      final local = ImagePainter(
        style: () {
          resolves++;
          return current;
        },
      );
      addTearDown(local.dispose);

      expect(local.paint(canvas, image, anchor: Offset.zero).size, const Size(10, 10));
      current = const ImageStyle(size: Size(20, 20));
      expect(local.paint(canvas, image, anchor: Offset.zero).size, const Size(10, 10), reason: 'reset 前沿用旧样式');
      expect(resolves, 1);

      local.reset();
      expect(local.paint(canvas, image, anchor: Offset.zero).size, const Size(20, 20));
      expect(resolves, 2);
    });

    test('没有 style 时 paint 断言失败', () {
      expect(() => painter.paint(canvas, image, anchor: Offset.zero), throwsAssertionError);
    });
  });

  group('ImageStyle', () {
    const decoration = ShapeDecoration(color: Color(0xFF111111), shape: RoundedRectangleBorder());
    const colorFilter = ColorFilter.mode(Color(0xFF222222), BlendMode.srcIn);
    const base = ImageStyle(
      size: Size(16, 16),
      fit: BoxFit.contain,
      padding: EdgeInsets.all(2),
      decoration: decoration,
      clip: false,
      colorFilter: colorFilter,
      opacity: 0.8,
      filterQuality: FilterQuality.low,
    );

    test('默认值', () {
      const style = ImageStyle(size: Size(10, 10));
      expect(style.fit, BoxFit.fill);
      expect(style.padding, EdgeInsets.zero);
      expect(style.decoration, isNull);
      expect(style.clip, isTrue);
      expect(style.colorFilter, isNull);
      expect(style.opacity, 1);
      expect(style.filterQuality, FilterQuality.medium);
    });

    group('==', () {
      final variants = <String, ImageStyle>{
        'size': base.copyWith(size: const Size(16, 17)),
        'fit': base.copyWith(fit: BoxFit.cover),
        'padding': base.copyWith(padding: const EdgeInsets.all(3)),
        'decoration': base.copyWith(
          decoration: const ShapeDecoration(color: Color(0xFF333333), shape: RoundedRectangleBorder()),
        ),
        'clip': base.copyWith(clip: true),
        'colorFilter': base.copyWith(colorFilter: const ColorFilter.mode(Color(0xFF444444), BlendMode.srcIn)),
        'opacity': base.copyWith(opacity: 0.5),
        'filterQuality': base.copyWith(filterQuality: FilterQuality.high),
      };
      for (final MapEntry(:key, :value) in variants.entries) {
        test('$key 变化时不等', () => expect(base == value, isFalse));
      }

      test('等值的两个实例相等且哈希相同', () {
        // ignore: prefer_const_constructors
        final a = ImageStyle(size: const Size(16, 16), padding: const EdgeInsets.all(2), decoration: decoration);
        // ignore: prefer_const_constructors
        final b = ImageStyle(size: const Size(16, 16), padding: const EdgeInsets.all(2), decoration: decoration);
        expect(identical(a, b), isFalse);
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      });
    });

    group('copyWith', () {
      test('不传参: 新实例, 相等且哈希相同', () {
        final copy = base.copyWith();
        expect(identical(copy, base), isFalse);
        expect(copy, base);
        expect(copy.hashCode, base.hashCode);
      });

      test('只改传入的字段', () {
        final copy = base.copyWith(opacity: 0.5);
        expect(copy.opacity, 0.5);
        expect(copy.copyWith(opacity: base.opacity), base);
      });

      test('null 表示沿用原值, 不能借此清除 decoration / colorFilter', () {
        final copy = base.copyWith(decoration: null, colorFilter: null);
        expect(copy.decoration, decoration);
        expect(copy.colorFilter, colorFilter);
      });
    });
  });
}
