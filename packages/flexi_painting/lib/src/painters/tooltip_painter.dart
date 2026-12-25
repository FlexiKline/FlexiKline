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

import 'package:flutter/foundation.dart' show immutable, listEquals, visibleForTesting;
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show MainAxisAlignment;

import '../borders/anchored_border.dart';
import '../foundation/paint_resource.dart';
import '../geometry/placement.dart';
import 'decoration_painter.dart';
import 'label_style.dart';
import 'style_source.dart';
import 'text_layout_cache.dart';

/// tooltip 的一行; 行样式为 null 时沿用列样式。
typedef TooltipRow = ({String label, TextStyle? labelStyle, String value, TextStyle? valueStyle});

/// tooltip 卡片的外观: 列基础文本样式、两列间距、行间距、行内排布、装饰与内边距。不可变, 按值比较。
@immutable
final class TooltipStyle {
  const TooltipStyle({
    this.text = const TextStyle(),
    this.spacing = 0,
    this.rowSpacing = 0,
    this.alignment = MainAxisAlignment.spaceBetween,
    this.decoration,
    this.padding = EdgeInsets.zero,
  });

  /// 两列的基础文本样式; 每行自带的 label / value 样式在其上合并。
  final TextStyle text;

  /// 两列间的最小间距, 小于 0 按 0 计。
  final double spacing;

  /// 相邻两行间的间距, 小于 0 按 0 计; 逐行命中区不含间距。
  final double rowSpacing;

  /// 定宽与行内排布, 语义见 [TooltipPainter]。
  final MainAxisAlignment alignment;

  /// 卡片的背景与边框; 为 null 时不画。形状为 AnchoredBorder 时外延参与摆放。
  final ShapeDecoration? decoration;

  final EdgeInsets padding;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TooltipStyle &&
          text == other.text &&
          spacing == other.spacing &&
          rowSpacing == other.rowSpacing &&
          alignment == other.alignment &&
          decoration == other.decoration &&
          padding == other.padding;

  @override
  int get hashCode => Object.hash(text, spacing, rowSpacing, alignment, decoration, padding);

  /// 派生变体。参数为 null 表示沿用原值, 因此不能借此清除 [decoration]。
  TooltipStyle copyWith({
    TextStyle? text,
    double? spacing,
    double? rowSpacing,
    MainAxisAlignment? alignment,
    ShapeDecoration? decoration,
    EdgeInsets? padding,
  }) => TooltipStyle(
    text: text ?? this.text,
    spacing: spacing ?? this.spacing,
    rowSpacing: rowSpacing ?? this.rowSpacing,
    alignment: alignment ?? this.alignment,
    decoration: decoration ?? this.decoration,
    padding: padding ?? this.padding,
  );
}

/// 两列 tooltip 卡片: 返回卡片与逐行命中区。
///
/// 定宽与行内排布借用 Flutter 的 [MainAxisAlignment]:
/// - start / end / center: label+spacing+value 整体左对齐 / 右对齐 / 居中, 按最宽一行定宽;
/// - spaceBetween(默认): 按最宽一行定宽, label 贴左缘、value 贴右缘 —— 最宽 label 与最宽
///   value 往往不在同一行, 两端对齐时余量摊进中缝;
/// - spaceAround(借用, 行为已变): 两列定宽, 卡片宽 = 最宽 label + spacing + 最宽 value,
///   两列严格对齐;
/// - spaceEvenly(借用): 两列定宽同 spaceAround, label 列右对齐、value 列左对齐, 两列向中缝靠拢;
///   内容区有余量时平分到两侧。
/// spacing 始终保底为两列间的最小间距。
///
/// 两列各一个 [TextLayoutCache], 列样式只取基础文本样式(value 列右对齐, spaceEvenly 下左对齐); 每行自带的样式进 key 与子 span, 切行不清缓存。
/// value 列容量是 label 列的两倍: 在相邻两条数据间来回切换时, 两组值都留在池里。
///
/// 样式由构造时的 style 在首次绘制时取值, [reset] 后的下一次绘制重新取值; 整卡样式随数据逐帧变化时用 [paintWith]。
/// 按方向变化的颜色放在每行的样式里, 不需要换整卡样式。
final class TooltipPainter implements PaintResource {
  TooltipPainter({TooltipStyle Function()? style}) : _source = StyleSource(style);

  final StyleSource<TooltipStyle> _source;
  TextLayoutCache _labels = TextLayoutCache(capacity: 16);
  TextLayoutCache _values = TextLayoutCache(capacity: 32);
  final DecorationPainter _decoration = DecorationPainter();

  /// 本帧各行的 painter; 跨帧复用列表本身, 不复用内容。
  final List<TextPainter> _labelRows = [];
  final List<TextPainter> _valueRows = [];

  /// 上一次的排版结果; 行内容、样式与约束都相同时整卡复用, 不逐行查缓存。
  ///
  /// 只有本类会对两个池调 layout, 因此复用期间 [_labelRows] / [_valueRows] 里的 painter 不会被淘汰。
  _Measured? _measured;

  /// 全部实例累计的整卡排版次数, 复用上一次排版时不增; 只在 debug 下累加, 供计数测试断言。
  @visibleForTesting
  static int debugMeasureCount = 0;

  TextStyle? _text;
  LabelStyle? _labelStyle;
  LabelStyle? _valueStyle;
  LabelStyle? _valueStartStyle;

  /// 用构造时的 style 画卡片, 返回卡片矩形 bounds(含 padding, 不含 AnchoredBorder 的外延)与各行矩形(横向撑满卡片);
  /// 摆放与夹取同 LabelPainter.paint。
  ///
  /// [minContentWidth] / [maxContentWidth] 指内容区宽度, 不含 padding; 超出 [maxContentWidth] 时压缩 value 列。
  /// [infos] 与样式按值与上一次相同且约束不变时, 直接复用上一次的排版。
  ({Rect bounds, List<Rect> rows}) paint(
    Canvas canvas,
    List<TooltipRow> infos, {
    required Offset anchor,
    Alignment align = Alignment.topLeft,
    Rect? bounds,
    double? minContentWidth,
    double maxContentWidth = double.infinity,
  }) {
    assert(_source.hasResolver, 'TooltipPainter.paint needs a style function; use paintWith instead.');
    return paintWith(
      canvas,
      infos,
      _source.value!,
      anchor: anchor,
      align: align,
      bounds: bounds,
      minContentWidth: minContentWidth,
      maxContentWidth: maxContentWidth,
    );
  }

  /// 用 [style] 画卡片; 其余参数与返回值同 [paint]。跨帧传同一 decoration 实例时复用其 BoxPainter。
  ({Rect bounds, List<Rect> rows}) paintWith(
    Canvas canvas,
    List<TooltipRow> infos,
    TooltipStyle style, {
    required Offset anchor,
    Alignment align = Alignment.topLeft,
    Rect? bounds,
    double? minContentWidth,
    double maxContentWidth = double.infinity,
  }) {
    final TooltipStyle(:alignment, :decoration, :padding) = style;
    if (infos.isEmpty) return (bounds: Rect.zero, rows: const <Rect>[]);
    final measured = _layout(infos, style, minContentWidth, maxContentWidth);
    final (:key, rows: _, :labelWidth, :valueWidth, :contentWidth, :contentHeight) = measured;
    final gap = key.gap;
    final labels = _labelRows;
    final values = _valueRows;

    final size = Size(contentWidth + padding.horizontal, contentHeight + padding.vertical);
    final card = placeBody(size, outsetsOf(decoration?.shape), anchor, align, bounds);

    _decoration.paintBackground(canvas, decoration, card, anchor);

    final rows = <Rect>[];
    var top = card.top + padding.top;
    final left = card.left + padding.left;
    final width = card.width - padding.horizontal;
    // spaceEvenly 的中缝位置(label 列右缘): 余量平分到两侧; 压缩后余量为负, 中缝贴最宽 label。
    final seam = labelWidth + math.max(0.0, width - labelWidth - valueWidth - gap) / 2;
    for (var i = 0; i < infos.length; i++) {
      final label = labels[i];
      final value = values[i];
      final height = math.max(label.height, value.height);
      // 行内垂直居中; 水平按 alignment 分配余量, gap 始终保底在中缝。
      final (labelDx, valueDx) = _rowOffsets(alignment, gap, width - label.width - value.width, label.width, seam);
      label.paint(canvas, Offset(left + labelDx, top + (height - label.height) / 2));
      value.paint(canvas, Offset(left + valueDx, top + (height - value.height) / 2));
      rows.add(Rect.fromLTRB(card.left, top, card.right, top + height));
      top += height + key.rowGap;
    }
    _decoration.paintBorder(canvas, card);
    return (bounds: card, rows: rows);
  }

  /// 卡片外框尺寸(含 padding 与 AnchoredBorder 的外延), 用于绘制前决定摆放。
  ///
  /// 排版结果与 [paintWith] 共用: 随后以相同的 infos、样式与约束调用时直接复用。
  Size measureWith(
    List<TooltipRow> infos,
    TooltipStyle style, {
    double? minContentWidth,
    double maxContentWidth = double.infinity,
  }) {
    if (infos.isEmpty) return Size.zero;
    final measured = _layout(infos, style, minContentWidth, maxContentWidth);
    final size = Size(measured.contentWidth, measured.contentHeight);
    return outsetsOf(style.decoration?.shape).inflateSize(style.padding.inflateSize(size));
  }

  _Measured _layout(List<TooltipRow> infos, TooltipStyle style, double? minContentWidth, double maxContentWidth) {
    final key = (
      style: style.text,
      gap: math.max(0.0, style.spacing),
      rowGap: math.max(0.0, style.rowSpacing),
      alignment: style.alignment,
      minContentWidth: minContentWidth,
      maxContentWidth: maxContentWidth,
    );
    final last = _measured;
    // 按值比较: String 与 TextStyle 的 == 都先判 identical, 调用方每帧新建等值的列表也能命中。
    if (last != null && last.key == key && listEquals(last.rows, infos)) return last;
    return _measured = _measure(infos, key);
  }

  /// 排版各行并定出内容区尺寸, 本帧各行的 painter 留在 [_labelRows] / [_valueRows]。
  _Measured _measure(List<TooltipRow> infos, _MeasureKey key) {
    assert(() {
      debugMeasureCount++;
      return true;
    }());
    final (:style, :gap, :rowGap, :alignment, :minContentWidth, :maxContentWidth) = key;
    _configure(style, infos.length, alignment == MainAxisAlignment.spaceEvenly);

    final labels = _labelRows..clear();
    final values = _valueRows..clear();
    double widest = 0;
    double labelWidth = 0;
    double valueWidth = 0;
    for (var i = 0; i < infos.length; i++) {
      final info = infos[i];
      final label = _labels.layout(
        (info.label, info.labelStyle),
        build: () => _span(info.label, info.labelStyle),
      );
      // 行号进 key: value 相同的两行压缩约束可能不同, 不能共用 painter。
      final value = _values.layout(
        (i, info.value, info.valueStyle),
        build: () => _span(info.value, info.valueStyle),
      );
      labels.add(label);
      values.add(value);
      widest = math.max(widest, label.width + gap + value.width);
      labelWidth = math.max(labelWidth, label.width);
      valueWidth = math.max(valueWidth, value.width);
    }

    // 两列定宽: 卡片宽 = 最宽 label + gap + 最宽 value; 其余按最宽一行。
    final byColumns = alignment == MainAxisAlignment.spaceAround || alignment == MainAxisAlignment.spaceEvenly;
    var contentWidth = math.max(byColumns ? labelWidth + gap + valueWidth : widest, minContentWidth ?? 0);
    if (maxContentWidth.isFinite && contentWidth > maxContentWidth && maxContentWidth > labelWidth + gap) {
      contentWidth = maxContentWidth;
      // 压缩 value 列: byColumns 按列最大宽一刀切; 否则逐行扣除各自 label 与 gap 的剩余空间。
      for (var i = 0; i < infos.length; i++) {
        final valueMaxWidth = maxContentWidth - gap - (byColumns ? labelWidth : labels[i].width);
        if (values[i].width <= valueMaxWidth) continue;
        final info = infos[i];
        values[i] = _values.layout((i, info.value, info.valueStyle), maxWidth: valueMaxWidth);
      }
    }

    double contentHeight = (infos.length - 1) * rowGap;
    for (var i = 0; i < infos.length; i++) {
      contentHeight += math.max(labels[i].height, values[i].height);
    }
    return (
      key: key,
      // 存副本: 调用方之后原地改列表, 下一帧比较的仍是这次排版的内容。
      rows: List.unmodifiable(infos),
      labelWidth: labelWidth,
      valueWidth: valueWidth,
      contentWidth: contentWidth,
      contentHeight: contentHeight,
    );
  }

  /// 行内 label / value 的横轴偏移: [free] 是内容区扣除两列后的余量(不小于 [gap]),
  /// 扣除保底 [gap] 后的剩余余量按 [alignment] 分配。
  ///
  /// spaceAround 借用为两列定宽, 行内按 spaceBetween 两端对齐; spaceEvenly 的 label 右缘贴 [seam],
  /// value 左缘距 [seam] 一个 [gap]。
  static (double, double) _rowOffsets(
    MainAxisAlignment alignment,
    double gap,
    double free,
    double labelWidth,
    double seam,
  ) {
    final rest = math.max(0.0, free - gap);
    final after = labelWidth + gap; // start 基准: value 紧跟 label。
    return switch (alignment) {
      MainAxisAlignment.start => (0.0, after),
      MainAxisAlignment.end => (rest, rest + after),
      MainAxisAlignment.center => (rest / 2, rest / 2 + after),
      MainAxisAlignment.spaceEvenly => (seam - labelWidth, seam + gap),
      // spaceBetween 及借用的 spaceAround: 两端对齐。
      _ => (0.0, rest + after),
    };
  }

  /// 同步列样式, 并保证容量不小于行数: 否则同一帧后面的行会淘汰前面行仍要绘制的 painter。
  void _configure(TextStyle style, int rows, bool valueAtStart) {
    if (style != _text) {
      _text = style;
      _labelStyle = LabelStyle(text: style);
      _valueStyle = LabelStyle(text: style, textAlign: TextAlign.end);
      _valueStartStyle = LabelStyle(text: style);
    }
    if (rows > _labels.capacity) {
      _labels.dispose();
      _labels = TextLayoutCache(capacity: rows);
    }
    if (rows * 2 > _values.capacity) {
      _values.dispose();
      _values = TextLayoutCache(capacity: rows * 2);
    }
    _labels.configure(_labelStyle!);
    _values.configure(valueAtStart ? _valueStartStyle! : _valueStyle!);
  }

  /// 行样式为 null 时直接用文本, 由列样式的根 span 决定外观。
  static Object _span(String text, TextStyle? style) => style == null ? text : TextSpan(text: text, style: style);

  void _clearRows() {
    _measured = null;
    _labelRows.clear();
    _valueRows.clear();
  }

  /// 样式过期, 下次绘制重新取值; 同时丢弃两列的排版缓存与装饰的 BoxPainter。
  @override
  void reset() {
    _source.invalidate();
    _clearRows();
    _labels.reset();
    _values.reset();
    _decoration.reset();
  }

  @override
  void dispose() {
    _source.invalidate();
    _clearRows();
    _labels.dispose();
    _values.dispose();
    _decoration.dispose();
  }
}

/// 行内容之外决定排版结果的输入, 按记录的 == 比较。
typedef _MeasureKey = ({
  TextStyle style,
  double gap,
  double rowGap,
  MainAxisAlignment alignment,
  double? minContentWidth,
  double maxContentWidth,
});

typedef _Measured = ({
  _MeasureKey key,
  List<TooltipRow> rows,
  double labelWidth,
  double valueWidth,
  double contentWidth,
  double contentHeight,
});
