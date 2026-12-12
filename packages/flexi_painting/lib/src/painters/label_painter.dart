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

import 'package:flutter/painting.dart';

import '../borders/anchored_border.dart';
import '../borders/shape_clip.dart';
import '../foundation/paint_resource.dart';
import '../geometry/placement.dart';
import '../images/raw_image_span.dart';
import 'decoration_painter.dart';
import 'label_style.dart';
import 'style_source.dart';
import 'text_layout_cache.dart';

/// 带背景与边框的标签绘制器, 跨帧持有排版结果。
///
/// 样式由构造时的 style 在首次绘制或测量时取值, [reset] 后的下一次重新取值; 每帧只传 key 与 build,
/// 内容与样式都没变时不格式化、不排版、不分配。样式随数据逐帧变化时用 [paintWith] / [measureWith],
/// 按值比较, 只有排版字段变化才丢弃排版缓存。
final class LabelPainter implements PaintResource {
  LabelPainter({int capacity = 1, LabelStyle Function()? style})
    : _text = TextLayoutCache(capacity: capacity),
      _source = StyleSource(style);

  final TextLayoutCache _text;
  final StyleSource<LabelStyle> _source;
  final DecorationPainter _decoration = DecorationPainter();

  /// 行内图片共用的画笔, 采样质量按每个 [RawImageSpan.filterQuality] 设置。
  final Paint _imagePaint = Paint();

  LabelStyle get _style {
    assert(_source.hasResolver, 'LabelPainter needs a style function; use paintWith / measureWith instead.');
    return _source.value!;
  }

  /// 用构造时的 style 画标签, 返回容器矩形(含 padding, 不含 AnchoredBorder 的外延)。
  ///
  /// [build] 为 null 时 [key] 本身就是文本, key 契约见 [TextLayoutCache]。
  /// [minWidth] 是容器(含 padding)的最小宽度, 用于与相邻标签对齐(如上下两个标签同宽);
  /// 与 bounds 推出的可用宽度一样, 属于本次调用的约束, 不进 style、不进 key。
  Rect paint(
    Canvas canvas,
    Object key, {
    Object Function()? build,
    required Offset anchor,
    Alignment align = Alignment.topLeft,
    Rect? bounds,
    double minWidth = 0,
  }) => paintWith(
    canvas,
    key,
    _style,
    build: build,
    anchor: anchor,
    align: align,
    bounds: bounds,
    minWidth: minWidth,
  );

  /// 用 [style] 画标签; 其余参数与返回值同 [paint]。
  Rect paintWith(
    Canvas canvas,
    Object key,
    LabelStyle style, {
    Object Function()? build,
    required Offset anchor,
    Alignment align = Alignment.topLeft,
    Rect? bounds,
    double minWidth = 0,
  }) {
    final decoration = style.decoration;
    final outsets = outsetsOf(decoration?.shape);
    final painter = _layout(key, build, style, outsets, bounds, minWidth);

    final body = placeBody(style.padding.inflateSize(painter.size), outsets, anchor, align, bounds);
    // 无条件调用: decoration 变成 null 时由它释放旧 BoxPainter。
    _decoration.paintBackground(canvas, decoration, body, anchor);

    var origin = body.topLeft + style.padding.topLeft;
    final capHeight = style.capHeight;
    if (capHeight != null) origin = origin.translate(0, _capCenterShift(painter, style.text, capHeight));
    painter.paint(canvas, origin);
    _paintImages(canvas, painter, origin);
    _decoration.paintBorder(canvas, body);
    return body;
  }

  /// 让首行基线以上 capHeight 那一段的中点落在内容区中线所需的竖直平移; 内容区高度等于排版高度。
  static double _capCenterShift(TextPainter painter, TextStyle text, double capHeight) {
    final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final cap = capHeight * (text.fontSize ?? kDefaultFontSize);
    return painter.height / 2 - baseline + cap / 2;
  }

  /// 标签外框尺寸(含 padding 与 AnchoredBorder 的外延), 用于绘制前决定摆放。
  ///
  /// 与 [paint] 同一套排版约束与缓存: 随后以相同 key、bounds 与 minWidth 调用 [paint] 时直接命中。
  Size measure(
    Object key, {
    Object Function()? build,
    Rect? bounds,
    double minWidth = 0,
  }) => measureWith(
    key,
    _style,
    build: build,
    bounds: bounds,
    minWidth: minWidth,
  );

  /// 用 [style] 测量; 随后以相同参数调用 [paintWith] 时直接命中。
  Size measureWith(
    Object key,
    LabelStyle style, {
    Object Function()? build,
    Rect? bounds,
    double minWidth = 0,
  }) {
    final outsets = outsetsOf(style.decoration?.shape);
    final painter = _layout(key, build, style, outsets, bounds, minWidth);
    return outsets.inflateSize(style.padding.inflateSize(painter.size));
  }

  TextPainter _layout(
    Object key,
    Object Function()? build,
    LabelStyle style,
    EdgeInsets outsets,
    Rect? bounds,
    double minWidth,
  ) {
    _text.configure(style);
    return _text.layout(
      key,
      build: build,
      minWidth: math.max(0.0, minWidth - style.padding.horizontal),
      maxWidth: bounds == null
          ? double.infinity
          : math.max(0.0, bounds.width - style.padding.horizontal - outsets.horizontal),
    );
  }

  /// 按先序把 [RawImageSpan] 与占位框一一对应补画; ellipsis 截断时框可能少于 span, 取完即停。
  void _paintImages(Canvas canvas, TextPainter painter, Offset origin) {
    final boxes = painter.inlinePlaceholderBoxes;
    if (boxes == null || boxes.isEmpty) return;
    var index = 0;
    painter.text!.visitChildren((span) {
      if (span is! PlaceholderSpan) return true;
      if (index >= boxes.length) return false;
      final box = boxes[index++];
      if (span is RawImageSpan) {
        final rect = box.toRect().shift(origin);
        final shape = span.shape;
        if (shape == null) {
          _drawImage(canvas, span, rect);
        } else {
          canvas.save();
          // finally 保证裁切或绘制抛异常时 save 栈仍平衡, 不把裁切泄漏给后续绘制。
          try {
            clipShape(canvas, shape, rect);
            _drawImage(canvas, span, rect);
          } finally {
            canvas.restore();
          }
          shape.paint(canvas, rect);
        }
      }
      return true;
    });
  }

  void _drawImage(Canvas canvas, RawImageSpan span, Rect rect) {
    final image = span.image;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      rect,
      _imagePaint..filterQuality = span.filterQuality,
    );
  }

  /// 样式过期, 下次绘制重新取值; 同时丢弃排版缓存与装饰的 BoxPainter。
  @override
  void reset() {
    _source.invalidate();
    _text.reset();
    _decoration.reset();
  }

  @override
  void dispose() {
    _source.invalidate();
    _text.dispose();
    _decoration.dispose();
  }
}
