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

/// [TooltipPainter] 的摆放、两列排版、逐行命中区与跨帧缓存。
library;

import 'dart:ui' show Paragraph;

import 'package:flexi_painting/src/borders/bubble_border.dart';
import 'package:flexi_painting/src/painters/tooltip_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show MainAxisAlignment;
import 'package:flutter_test/flutter_test.dart';

import '../recording_canvas.dart';

const _style = TextStyle(fontSize: 10, height: 1.2);
const _padding = EdgeInsets.all(4);
const _decoration = ShapeDecoration(
  color: Color(0xFFF2F2F2),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
);

TooltipRow _row(String label, String value, {TextStyle? valueStyle}) =>
    (label: label, labelStyle: null, value: value, valueStyle: valueStyle);

List<Paragraph> _paragraphs(RecordingCanvas canvas) => [
  for (final i in canvas.invocations)
    if (i.memberName == #drawParagraph) i.positionalArguments[0] as Paragraph,
];

double _maxWidth(Iterable<Paragraph> paragraphs) =>
    paragraphs.map((e) => e.longestLine).reduce((a, b) => a > b ? a : b);

/// 最宽一行: label + spacing + value; p 中偶数下标为 label、奇数为 value。
double _widestRow(List<Paragraph> p) => [
  for (var i = 0; i < p.length; i += 2) p[i].longestLine + 8 + p[i + 1].longestLine,
].reduce((a, b) => a > b ? a : b);

/// 两列各取最大宽再相加: 最宽 label + spacing + 最宽 value。
double _columnSum(List<Paragraph> p) =>
    _maxWidth([for (var i = 0; i < p.length; i += 2) p[i]]) +
    8 +
    _maxWidth([for (var i = 1; i < p.length; i += 2) p[i]]);

void main() {
  late TooltipPainter painter;
  setUp(() => painter = TooltipPainter());
  tearDown(() => painter.dispose());

  ({Rect bounds, List<Rect> rows}) paint(
    RecordingCanvas canvas,
    List<TooltipRow> rows, {
    Offset anchor = const Offset(10, 10),
    Alignment align = Alignment.topLeft,
    MainAxisAlignment alignment = MainAxisAlignment.spaceBetween,
    double rowSpacing = 0,
    Rect? bounds,
    double? minContentWidth,
    double maxContentWidth = double.infinity,
    ShapeDecoration? decoration = _decoration,
  }) => painter.paintWith(
    canvas,
    rows,
    TooltipStyle(
      text: _style,
      spacing: 8,
      rowSpacing: rowSpacing,
      alignment: alignment,
      decoration: decoration,
      padding: _padding,
    ),
    anchor: anchor,
    align: align,
    bounds: bounds,
    minContentWidth: minContentWidth,
    maxContentWidth: maxContentWidth,
  );

  test('卡片宽为最宽一行 label + spacing + value + padding, 各行横向撑满卡片', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('Open', '1.00'), _row('Close', '123.45')]);

    final p = _paragraphs(canvas);
    expect(p, hasLength(4));
    expect(card.bounds.width, closeTo(_widestRow(p) + _padding.horizontal, 0.01));
    expect(card.bounds.topLeft, const Offset(10, 10));
    expect(card.rows, hasLength(2));
    for (final row in card.rows) {
      expect(row.left, card.bounds.left);
      expect(row.right, card.bounds.right);
    }
    expect(card.rows.first.top, card.bounds.top + _padding.top);
    expect(card.rows.last.bottom, card.bounds.bottom - _padding.bottom);
    // 背景走 RoundedRectangleBorder 的 drawRRect 快路径, 大小即卡片。
    expect(canvas.rrectBounds.single, card.bounds);
  });

  group('measureWith', () {
    const style = TooltipStyle(text: _style, spacing: 8, decoration: _decoration, padding: _padding);
    final rows = [_row('Open', '1.00'), _row('Close', '123.45')];

    test('无外延时等于绘制出的卡片尺寸, 且绘制复用测量时的排版', () {
      TooltipPainter.debugMeasureCount = 0;
      final size = painter.measureWith(rows, style);
      final card = painter.paintWith(RecordingCanvas(), [...rows], style, anchor: Offset.zero);

      expect(size, card.bounds.size);
      expect(TooltipPainter.debugMeasureCount, 1);
    });

    test('AnchoredBorder 的外延计入尺寸', () {
      const arrow = Size(10, 6);
      const bubble = TooltipStyle(
        text: _style,
        spacing: 8,
        decoration: ShapeDecoration(
          color: Color(0xFFF2F2F2),
          shape: BubbleBorder(arrowSize: arrow),
        ),
        padding: _padding,
      );
      final size = painter.measureWith(rows, bubble);
      final card = painter.paintWith(RecordingCanvas(), rows, bubble, anchor: Offset.zero);

      expect(size, Size(card.bounds.width, card.bounds.height + arrow.height));
    });

    test('没有行时为 Size.zero', () {
      expect(painter.measureWith(const [], style), Size.zero);
    });
  });

  test('卡片宽由最宽一行决定而非两列最大宽相加, 每行两列净距不小于 spacing', () {
    final canvas = RecordingCanvas();
    // 最宽 label 行与最宽 value 行分属两行: 两列各取最大再相加会明显过宽。
    final card = paint(canvas, [_row('LongLabel', '1'), _row('L', '123456')]);

    final p = _paragraphs(canvas);
    expect(card.bounds.width, closeTo(_widestRow(p) + _padding.horizontal, 0.01));
    expect(_columnSum(p), greaterThan(_widestRow(p)));

    // 行内间距: label 右缘到 value 左缘不小于 spacing; label 左对齐、value 右对齐不变。
    for (var i = 0; i < 2; i++) {
      final labelRight = canvas.paragraphOffsets[i * 2].dx + p[i * 2].longestLine;
      final valueLeft = canvas.paragraphOffsets[i * 2 + 1].dx;
      expect(valueLeft - labelRight, greaterThanOrEqualTo(8 - 0.01));
    }
  });

  test('spaceAround(借用): 按最宽 label + spacing + 最宽 value 定宽, 两端对齐', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('LongLabel', '1'), _row('L', '123456')], alignment: MainAxisAlignment.spaceAround);

    final p = _paragraphs(canvas);
    expect(card.bounds.width, closeTo(_columnSum(p) + _padding.horizontal, 0.01));
    // value 仍右对齐到卡片内容区右边。
    for (var i = 0; i < 2; i++) {
      final valueRight = canvas.paragraphOffsets[i * 2 + 1].dx + p[i * 2 + 1].longestLine;
      expect(valueRight, closeTo(card.bounds.right - _padding.right, 0.01));
    }
  });

  test('spaceEvenly(借用): 两列定宽, label 列右对齐、value 列左对齐, 中缝恰为 spacing', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('LongLabel', '1'), _row('L', '123456')], alignment: MainAxisAlignment.spaceEvenly);

    final p = _paragraphs(canvas);
    expect(card.bounds.width, closeTo(_columnSum(p) + _padding.horizontal, 0.01));
    final seam = card.bounds.left + _padding.left + _maxWidth([p[0], p[2]]);
    for (var i = 0; i < 2; i++) {
      expect(canvas.paragraphOffsets[i * 2].dx + p[i * 2].longestLine, closeTo(seam, 0.01));
      expect(canvas.paragraphOffsets[i * 2 + 1].dx, closeTo(seam + 8, 0.01));
    }
  });

  test('spaceEvenly: minContentWidth 撑宽时余量平分到两侧', () {
    final canvas = RecordingCanvas();
    final card = paint(
      canvas,
      [_row('LongLabel', '1'), _row('L', '123456')],
      alignment: MainAxisAlignment.spaceEvenly,
      minContentWidth: 200,
    );

    final p = _paragraphs(canvas);
    final contentLeft = card.bounds.left + _padding.left;
    final contentRight = card.bounds.right - _padding.right;
    final labelLeft = canvas.paragraphOffsets[0].dx;
    final valueRight = canvas.paragraphOffsets[3].dx + p[3].longestLine;
    expect(labelLeft - contentLeft, greaterThan(0));
    expect(labelLeft - contentLeft, closeTo(contentRight - valueRight, 0.01));
  });

  test('spaceEvenly: maxContentWidth 只压缩 value 列, label 列右缘仍对齐', () {
    final canvas = RecordingCanvas();
    final card = paint(
      canvas,
      [_row('LongLabel', '1'), _row('A', 'a very long value text that overflows')],
      alignment: MainAxisAlignment.spaceEvenly,
      maxContentWidth: 120,
    );

    final p = _paragraphs(canvas);
    expect(card.bounds.width, closeTo(120 + _padding.horizontal, 0.01));
    final seam = card.bounds.left + _padding.left + p[0].longestLine;
    expect(canvas.paragraphOffsets[2].dx + p[2].longestLine, closeTo(seam, 0.01));
    expect(canvas.paragraphOffsets[3].dx, closeTo(seam + 8, 0.01));
    expect(p[3].width, lessThanOrEqualTo(120 - 8 - p[0].longestLine + 0.01));
  });

  test('同一帧两行的 value 文本与样式相同时, 各自按自己的宽度压缩', () {
    const value = 'same value text here, long enough to be compressed';
    final canvas = RecordingCanvas();
    paint(
      canvas,
      [_row('Long label', value), _row('a', value)],
      maxContentWidth: 120,
    );

    final p = _paragraphs(canvas);
    // Ahem 测试字体每字符宽 10: 首行 value 上限 12, 第二行上限 102。
    expect(p[1].longestLine, lessThanOrEqualTo(12 + 0.01));
    // 第二行不能复用首行 12px 的 painter。
    expect(p[3].longestLine, greaterThan(60));
    expect(p[3].longestLine, lessThanOrEqualTo(102 + 0.01));
  });

  test('value 换行后各行的起点: spaceEvenly 左对齐, 其余右对齐', () {
    double minLineLeft(MainAxisAlignment alignment) {
      final canvas = RecordingCanvas();
      final p = TooltipPainter();
      addTearDown(p.dispose);
      p.paintWith(
        canvas,
        [_row('A', 'aaaa bb cccccc d')],
        TooltipStyle(text: _style, spacing: 8, alignment: alignment),
        anchor: Offset.zero,
        maxContentWidth: 60,
      );
      final lines = _paragraphs(canvas)[1].computeLineMetrics();
      expect(lines.length, greaterThan(1));
      return lines.map((e) => e.left).reduce((a, b) => a < b ? a : b);
    }

    expect(minLineLeft(MainAxisAlignment.spaceEvenly), 0);
    expect(minLineLeft(MainAxisAlignment.spaceBetween), greaterThan(0));
  });

  test('start: label+spacing+value 整体左对齐, 余量留尾部', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('LongLabel', '1'), _row('L', '123456')], alignment: MainAxisAlignment.start);

    final p = _paragraphs(canvas);
    for (var i = 0; i < 2; i++) {
      final labelDx = canvas.paragraphOffsets[i * 2].dx;
      final valueDx = canvas.paragraphOffsets[i * 2 + 1].dx;
      // label 贴内容区左缘; value 紧跟 label 右缘 + spacing。
      expect(labelDx, closeTo(card.bounds.left + _padding.left, 0.01));
      expect(valueDx, closeTo(labelDx + p[i * 2].longestLine + 8, 0.01));
    }
  });

  test('end: label+spacing+value 整体右对齐, value 贴内容区右缘', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('LongLabel', '1'), _row('L', '123456')], alignment: MainAxisAlignment.end);

    final p = _paragraphs(canvas);
    for (var i = 0; i < 2; i++) {
      final labelDx = canvas.paragraphOffsets[i * 2].dx;
      final valueDx = canvas.paragraphOffsets[i * 2 + 1].dx;
      // value 贴内容区右缘; label 右缘与 value 左缘净距恰为 spacing。
      expect(valueDx + p[i * 2 + 1].longestLine, closeTo(card.bounds.right - _padding.right, 0.01));
      expect(valueDx - (labelDx + p[i * 2].longestLine), closeTo(8, 0.01));
    }
  });

  test('center: label+spacing+value 整体居中, 中缝保底 spacing', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('LongLabel', '1'), _row('L', '123456')], alignment: MainAxisAlignment.center);

    final p = _paragraphs(canvas);
    for (var i = 0; i < 2; i++) {
      final labelDx = canvas.paragraphOffsets[i * 2].dx;
      final valueDx = canvas.paragraphOffsets[i * 2 + 1].dx;
      final valueRight = valueDx + p[i * 2 + 1].longestLine;
      // 中缝保底 spacing; 两侧余量对称: 内容区左缘到 label 左缘 == value 右缘到内容区右缘。
      expect(valueDx - (labelDx + p[i * 2].longestLine), greaterThanOrEqualTo(8 - 0.01));
      expect(
        labelDx - (card.bounds.left + _padding.left),
        closeTo(card.bounds.right - _padding.right - valueRight, 0.01),
      );
    }
  });

  test('value 列右对齐到卡片内容区右边', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, [_row('A', '1'), _row('B', '123456')]);
    final values = [canvas.paragraphOffsets[1], canvas.paragraphOffsets[3]];
    final paragraphs = _paragraphs(canvas);
    for (final (i, offset) in values.indexed) {
      final right = offset.dx + paragraphs[i * 2 + 1].longestLine;
      expect(right, closeTo(card.bounds.right - _padding.right, 0.01));
    }
  });

  test('topRight 对齐并夹取进 bounds', () {
    final canvas = RecordingCanvas();
    const bounds = Rect.fromLTWH(0, 0, 300, 200);
    final card = paint(
      canvas,
      [_row('A', '1')],
      anchor: const Offset(400, -20),
      align: Alignment.topRight,
      bounds: bounds,
    );
    expect(card.bounds.right, bounds.right);
    expect(card.bounds.top, bounds.top);
  });

  group('AnchoredBorder 外延参与摆放', () {
    const arrow = Size(10, 6);
    const bubble = ShapeDecoration(
      color: Color(0xFFF2F2F2),
      shape: BubbleBorder(direction: AxisDirection.down, arrowSize: arrow),
    );

    test('箭头尖端落在锚点上, 卡片不含箭头', () {
      const anchor = Offset(100, 100);
      final card = paint(
        RecordingCanvas(),
        [_row('A', '1')],
        anchor: anchor,
        align: Alignment.bottomCenter,
        decoration: bubble,
      );
      expect(card.bounds.bottom, anchor.dy - arrow.height);
      expect(card.bounds.center.dx, anchor.dx);
    });

    test('夹取时把箭头一起留在 bounds 内', () {
      const bounds = Rect.fromLTWH(0, 0, 300, 200);
      final card = paint(
        RecordingCanvas(),
        [_row('A', '1')],
        anchor: const Offset(100, 300),
        align: Alignment.bottomCenter,
        bounds: bounds,
        decoration: bubble,
      );
      expect(card.bounds.bottom + arrow.height, bounds.bottom);
    });
  });

  test('minContentWidth 撑开, maxContentWidth 只压缩 value 列', () {
    final rows = [_row('A', '1')];
    final wide = paint(RecordingCanvas(), rows, minContentWidth: 200);
    expect(wide.bounds.width, 200 + _padding.horizontal);

    final long = [_row('A', '1234567890123456789012345678901234567890')];
    final natural = paint(RecordingCanvas(), long).bounds.width;
    final clipped = paint(RecordingCanvas(), long, maxContentWidth: 80);
    expect(natural, greaterThan(80 + _padding.horizontal));
    expect(clipped.bounds.width, 80 + _padding.horizontal);
  });

  test('第二帧内容不变时复用同一组 Paragraph(不重建、不重排)', () {
    final rows = [
      _row('Open', '1.00'),
      _row('Chg', '+0.5', valueStyle: _style.copyWith(color: const Color(0xFF00FF00))),
    ];
    final first = RecordingCanvas();
    paint(first, rows);
    final second = RecordingCanvas();
    paint(second, rows);
    final a = _paragraphs(first);
    final b = _paragraphs(second);
    expect(b, hasLength(a.length));
    for (var i = 0; i < a.length; i++) {
      expect(identical(a[i], b[i]), isTrue, reason: 'row painter $i was rebuilt');
    }
  });

  test('行样式进 key: 只换某行颜色不影响其它行的缓存', () {
    const green = TextStyle(color: Color(0xFF00FF00));
    const red = TextStyle(color: Color(0xFFFF0000));
    final first = RecordingCanvas();
    paint(first, [_row('Open', '1.00'), _row('Chg', '+0.5', valueStyle: green)]);
    final second = RecordingCanvas();
    paint(second, [_row('Open', '1.00'), _row('Chg', '+0.5', valueStyle: red)]);
    final a = _paragraphs(first);
    final b = _paragraphs(second);
    expect(identical(a[0], b[0]) && identical(a[1], b[1]), isTrue, reason: '未变的行应命中');
    expect(identical(a[3], b[3]), isFalse, reason: '换色的 value 应重建');
  });

  test('行数超过默认容量时扩容: 同一帧前面的行不被后面的行淘汰', () {
    final rows = [for (var i = 0; i < 20; i++) _row('L$i', 'V$i')];
    final first = RecordingCanvas();
    paint(first, rows);
    final paragraphs = _paragraphs(first);
    expect(paragraphs.toSet(), hasLength(40), reason: '每行各自的 label / value paragraph');

    final second = RecordingCanvas();
    paint(second, rows);
    expect(_paragraphs(second), orderedEquals(paragraphs));
  });

  test('decoration 为 null 时只画文字, 不画背景', () {
    final canvas = RecordingCanvas();
    paint(canvas, [_row('A', '1')], decoration: null);
    expect(canvas.rrectBounds, isEmpty);
    expect(_paragraphs(canvas), hasLength(2));
  });

  test('decoration 带边框与阴影时按卡片矩形绘制', () {
    final canvas = RecordingCanvas();
    final card = paint(
      canvas,
      [_row('A', '1')],
      decoration: const ShapeDecoration(
        color: Color(0xFFF2F2F2),
        shadows: [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Color(0xFF888888)),
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
    );
    // 阴影与填充各一次 drawRRect, 边框一次 drawDRRect; 填充缩进半个边框宽。
    expect(canvas.rrectBounds, hasLength(2));
    expect(canvas.rrectBounds.last, card.bounds.deflate(0.5));
    expect(canvas.invocations.where((i) => i.memberName == #drawDRRect), hasLength(1));
    // 边框最后画, 压在各行文字之上。
    expect(canvas.invocations.last.memberName, #drawDRRect);
  });

  group('整卡复用', () {
    test('按值比较: 每帧新建的等值列表复用排版, 原地改内容后重新排版', () {
      TooltipPainter.debugMeasureCount = 0;
      final rows = [_row('Open', '1.0'), _row('Close', '2.0')];
      final first = paint(RecordingCanvas(), rows);
      expect(paint(RecordingCanvas(), [...rows]).bounds, first.bounds);
      expect(TooltipPainter.debugMeasureCount, 1, reason: '等值的新列表复用上一次排版');

      rows[1] = _row('Close', '22222.0');
      expect(paint(RecordingCanvas(), rows).bounds.width, greaterThan(first.bounds.width));
      expect(TooltipPainter.debugMeasureCount, 2);
    });

    test('reset 后同一个列表重新排版, 不画已释放的 painter', () {
      final rows = [_row('Open', '1.0')];
      paint(RecordingCanvas(), rows);
      painter.reset();

      final canvas = RecordingCanvas();
      paint(canvas, rows);
      expect(_paragraphs(canvas), hasLength(2));
    });

    test('约束变化时重排: maxContentWidth 收窄后压缩 value 列', () {
      final rows = [_row('Open', '1234567890.12345')];
      final wide = paint(RecordingCanvas(), rows);
      final narrow = paint(RecordingCanvas(), rows, maxContentWidth: wide.bounds.width / 2);
      expect(narrow.bounds.width, lessThan(wide.bounds.width));
    });
  });

  group('rowSpacing', () {
    final rows = [_row('Open', '1.00'), _row('High', '2.00'), _row('Close', '3.00')];

    test('相邻行 top 差 = 行高 + rowSpacing, 卡片高 = 各行高之和 + 行间隙 + 上下 padding', () {
      final plain = paint(RecordingCanvas(), rows);
      final card = paint(RecordingCanvas(), rows, rowSpacing: 4);

      expect(card.rows, hasLength(3));
      for (var i = 0; i < 2; i++) {
        expect(card.rows[i + 1].top - card.rows[i].top, closeTo(card.rows[i].height + 4, 0.001));
      }
      expect(card.bounds.height, closeTo(plain.bounds.height + 8, 0.001));
      expect(card.rows.first.top, card.bounds.top + _padding.top);
      expect(card.rows.last.bottom, closeTo(card.bounds.bottom - _padding.bottom, 0.001));
    });

    test('命中区保持行自身高度, 间隙不属于任何一行', () {
      final plain = paint(RecordingCanvas(), rows);
      final card = paint(RecordingCanvas(), rows, rowSpacing: 4);

      for (var i = 0; i < 3; i++) {
        expect(card.rows[i].height, closeTo(plain.rows[i].height, 0.001));
      }
      final gap = Offset(card.bounds.center.dx, (card.rows[0].bottom + card.rows[1].top) / 2);
      expect(card.rows.any((row) => row.contains(gap)), isFalse);
    });

    test('文字随行下移 rowSpacing', () {
      final plain = RecordingCanvas();
      final spaced = RecordingCanvas();
      paint(plain, rows);
      paint(spaced, rows, rowSpacing: 4);

      double dy(RecordingCanvas c, int i) =>
          c.invocations.where((e) => e.memberName == #drawParagraph).toList()[i].positionalArguments[1].dy as double;
      // 每行依次绘制 label 与 value。
      for (var row = 0; row < 3; row++) {
        expect(dy(spaced, row * 2) - dy(plain, row * 2), closeTo(row * 4, 0.001));
        expect(dy(spaced, row * 2 + 1) - dy(plain, row * 2 + 1), closeTo(row * 4, 0.001));
      }
    });

    test('单行不加间距, 空列表为 Size.zero', () {
      final single = [_row('Open', '1.00')];
      expect(paint(RecordingCanvas(), single, rowSpacing: 4).bounds.size, paint(RecordingCanvas(), single).bounds.size);

      const style = TooltipStyle(text: _style, rowSpacing: 4, padding: _padding);
      expect(painter.measureWith(single, style), painter.measureWith(single, style.copyWith(rowSpacing: 0)));
      expect(painter.measureWith(const [], style), Size.zero);
    });

    test('measureWith 的尺寸等于 paintWith 绘制出的卡片尺寸', () {
      const style = TooltipStyle(text: _style, spacing: 8, rowSpacing: 4, decoration: _decoration, padding: _padding);
      TooltipPainter.debugMeasureCount = 0;
      final size = painter.measureWith(rows, style);
      final card = painter.paintWith(RecordingCanvas(), [...rows], style, anchor: Offset.zero);

      expect(size, card.bounds.size);
      expect(size.height, closeTo(painter.measureWith(rows, style.copyWith(rowSpacing: 0)).height + 8, 0.001));
      expect(TooltipPainter.debugMeasureCount, 2, reason: 'rowSpacing 变化时重排, 相同时复用');
    });

    test('负值按 0 计, 与 0 共用排版', () {
      TooltipPainter.debugMeasureCount = 0;
      final zero = paint(RecordingCanvas(), rows);
      final negative = paint(RecordingCanvas(), rows, rowSpacing: -5);

      expect(negative.bounds, zero.bounds);
      expect(TooltipPainter.debugMeasureCount, 1);
    });
  });

  test('空列表不画任何东西', () {
    final canvas = RecordingCanvas();
    final card = paint(canvas, const []);
    expect(card.bounds, Rect.zero);
    expect(card.rows, isEmpty);
    expect(canvas.invocations, isEmpty);
  });

  group('构造时的样式', () {
    test('style 只在首次绘制时取值, reset 后下一次绘制重新取值', () {
      var current = const TooltipStyle(text: _style, spacing: 8, padding: _padding);
      var resolves = 0;
      final local = TooltipPainter(
        style: () {
          resolves++;
          return current;
        },
      );
      addTearDown(local.dispose);
      final rows = [_row('Open', '100')];

      final first = local.paint(RecordingCanvas(), rows, anchor: Offset.zero).bounds;
      current = const TooltipStyle(text: _style, spacing: 8, padding: EdgeInsets.all(10));
      expect(local.paint(RecordingCanvas(), rows, anchor: Offset.zero).bounds, first, reason: 'reset 前沿用旧样式');
      expect(resolves, 1);

      local.reset();
      final next = local.paint(RecordingCanvas(), rows, anchor: Offset.zero).bounds;
      expect(next.size, first.size + const Offset(12, 12));
      expect(resolves, 2);
    });

    test('没有 style 时 paint 断言失败', () {
      expect(() => painter.paint(RecordingCanvas(), [_row('a', 'b')], anchor: Offset.zero), throwsAssertionError);
    });
  });

  group('TooltipStyle', () {
    const base = TooltipStyle(
      text: _style,
      spacing: 8,
      decoration: _decoration,
      padding: _padding,
    );

    test('默认值', () {
      const style = TooltipStyle();
      expect(style.text, const TextStyle());
      expect(style.spacing, 0);
      expect(style.rowSpacing, 0);
      expect(style.alignment, MainAxisAlignment.spaceBetween);
      expect(style.decoration, isNull);
      expect(style.padding, EdgeInsets.zero);
    });

    final variants = <String, TooltipStyle>{
      'text': base.copyWith(text: const TextStyle(fontSize: 11)),
      'spacing': base.copyWith(spacing: 9),
      'rowSpacing': base.copyWith(rowSpacing: 2),
      'alignment': base.copyWith(alignment: MainAxisAlignment.start),
      'decoration': base.copyWith(decoration: const ShapeDecoration(shape: RoundedRectangleBorder())),
      'padding': base.copyWith(padding: EdgeInsets.zero),
    };
    for (final MapEntry(:key, :value) in variants.entries) {
      test('$key 变化时不等', () => expect(base == value, isFalse));
    }

    test('copyWith 不传参: 新实例, 相等且哈希相同', () {
      final copy = base.copyWith();
      expect(identical(copy, base), isFalse);
      expect(copy, base);
      expect(copy.hashCode, base.hashCode);
    });
  });
}
