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

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';
import 'decoration_painter.dart';
import 'style_source.dart';

/// 带背景与边框的图片绘制器。
///
/// 不持有 image: ui.Image 的加载与释放归调用方, 且须在绘制完成后才释放。跨帧只持有装饰的 BoxPainter。
/// 样式由构造时的 style 在首次绘制时取值, [reset] 后的下一次绘制重新取值; 样式随数据逐帧变化时用 [paintWith]。
final class ImagePainter implements PaintResource {
  ImagePainter({ImageStyle Function()? style}) : _source = StyleSource(style);

  final StyleSource<ImageStyle> _source;
  final DecorationPainter _decoration = DecorationPainter();

  /// 用构造时的 style 画图片, 返回容器矩形(含 padding, 不含 AnchoredBorder 的外延); 摆放与夹取同 LabelPainter.paint。
  ///
  /// 图片经 [paintImage] 画进 `style.padding.deflateRect(body)`, 按 [ImageStyle.fit] 适配、居中;
  /// [image] 宽或高为 0、或 [ImageStyle.size] 为空时只画装饰。
  ///
  /// 裁切: [ImageStyle.clip] 为 false 或没有 decoration 时不裁切; 圆角矩形在 padding 盖住圆角与
  /// 边框内收时跳过, 否则 clipRRect; 其他形状按内轮廓 clipPath(AnchoredBorder 用对准后的形状)。
  Rect paint(
    Canvas canvas,
    ui.Image image, {
    required Offset anchor,
    Alignment align = Alignment.topLeft,
    Rect? bounds,
  }) {
    assert(_source.hasResolver, 'ImagePainter.paint needs a style function; use paintWith instead.');
    return paintWith(canvas, image, _source.value!, anchor: anchor, align: align, bounds: bounds);
  }

  /// 用 [style] 画图片; 其余参数与返回值同 [paint]。
  Rect paintWith(
    Canvas canvas,
    ui.Image image,
    ImageStyle style, {
    required Offset anchor,
    Alignment align = Alignment.topLeft,
    Rect? bounds,
  }) {
    final decoration = style.decoration;
    final body = placeBody(style.padding.inflateSize(style.size), outsetsOf(decoration?.shape), anchor, align, bounds);
    final shape = _decoration.paint(canvas, decoration, body, anchor);
    if (style.size.isEmpty || image.width == 0 || image.height == 0) return body;

    final dst = style.padding.deflateRect(body);
    if (!style.clip || shape == null || !_needsClip(shape, style.padding)) {
      _paintImage(canvas, image, dst, style);
    } else {
      canvas.save();
      // finally 保证裁切或绘制抛异常时 save 栈仍平衡, 不把裁切泄漏给后续绘制。
      try {
        if (shape is RoundedRectangleBorder) {
          // 与 RoundedRectangleBorder.getInnerPath 同一个 RRect, 走 clipRRect 快路径。
          canvas.clipRRect(shape.borderRadius.resolve(TextDirection.ltr).toRRect(body).deflate(shape.side.strokeInset));
        } else {
          canvas.clipPath(shape.getInnerPath(body, textDirection: TextDirection.ltr));
        }
        _paintImage(canvas, image, dst, style);
      } finally {
        canvas.restore();
      }
    }
    return body;
  }

  void _paintImage(Canvas canvas, ui.Image image, Rect rect, ImageStyle style) => paintImage(
    canvas: canvas,
    rect: rect,
    image: image,
    fit: style.fit,
    colorFilter: style.colorFilter,
    opacity: style.opacity,
    filterQuality: style.filterQuality,
    isAntiAlias: true,
  );

  /// 样式过期, 下次绘制重新取值; 同时丢弃装饰的 BoxPainter。
  @override
  void reset() {
    _source.invalidate();
    _decoration.reset();
  }

  @override
  void dispose() {
    _source.invalidate();
    _decoration.dispose();
  }
}

/// 图片区是否可能越出 [shape] 的内轮廓; 非圆角矩形一律裁切。
///
/// 圆角矩形的内轮廓是 body 内缩 strokeInset(inside 整线宽、center 半线宽、outside 与无边框为 0)。
/// 每个角都满足「半径 + strokeInset ≤ 该角两个方向的 padding」时图片必然落在其内。
/// 判定用名义半径, 刻意保守: 多裁只多一次 save/clip。
bool _needsClip(ShapeBorder shape, EdgeInsets padding) {
  if (shape is! RoundedRectangleBorder) return true;
  final inset = shape.side.strokeInset;
  final r = shape.borderRadius.resolve(TextDirection.ltr);
  bool covered(Radius radius, double horizontal, double vertical) =>
      radius.x + inset <= horizontal && radius.y + inset <= vertical;
  return !(covered(r.topLeft, padding.left, padding.top) &&
      covered(r.topRight, padding.right, padding.top) &&
      covered(r.bottomRight, padding.right, padding.bottom) &&
      covered(r.bottomLeft, padding.left, padding.bottom));
}

/// 单张图片的完整外观: 显示尺寸 + 内边距 + 装饰 + 图片绘制参数。不可变, 按值比较。
@immutable
final class ImageStyle {
  const ImageStyle({
    required this.size,
    this.fit = BoxFit.fill,
    this.padding = EdgeInsets.zero,
    this.decoration,
    this.clip = true,
    this.colorFilter,
    this.opacity = 1.0,
    this.filterQuality = FilterQuality.medium,
  });

  /// 图片显示尺寸(不含 padding)。
  final Size size;

  /// 图片在 [size] 内的适配方式; 默认 fill(拉伸填满)。对齐固定居中。
  final BoxFit fit;

  final EdgeInsets padding;

  /// 背景、边框与形状; null 不画背景, 也不裁切。形状为 AnchoredBorder 时外延参与摆放。
  final ShapeDecoration? decoration;

  /// 是否按 decoration.shape 的内轮廓裁切图片; 只在 [decoration] 非空时有效。
  final bool clip;

  final ColorFilter? colorFilter;
  final double opacity;
  final FilterQuality filterQuality;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImageStyle &&
          size == other.size &&
          fit == other.fit &&
          padding == other.padding &&
          decoration == other.decoration &&
          clip == other.clip &&
          colorFilter == other.colorFilter &&
          opacity == other.opacity &&
          filterQuality == other.filterQuality;

  @override
  int get hashCode => Object.hash(size, fit, padding, decoration, clip, colorFilter, opacity, filterQuality);

  /// 派生变体。参数为 null 表示沿用原值, 因此不能借此清除 [decoration] / [colorFilter]。
  ImageStyle copyWith({
    Size? size,
    BoxFit? fit,
    EdgeInsets? padding,
    ShapeDecoration? decoration,
    bool? clip,
    ColorFilter? colorFilter,
    double? opacity,
    FilterQuality? filterQuality,
  }) => ImageStyle(
    size: size ?? this.size,
    fit: fit ?? this.fit,
    padding: padding ?? this.padding,
    decoration: decoration ?? this.decoration,
    clip: clip ?? this.clip,
    colorFilter: colorFilter ?? this.colorFilter,
    opacity: opacity ?? this.opacity,
    filterQuality: filterQuality ?? this.filterQuality,
  );
}
