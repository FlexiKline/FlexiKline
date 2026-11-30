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

import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';
import '../painters/raw_image_span.dart';
import 'icon_shape.dart';

/// [shape] 栅格化后的位图缓存, 用作画布标签里的行内 [RawImageSpan]。
///
/// 每种颜色一张位图, 保留到 [reset] 或 [dispose]: 标签的排版缓存可能仍持有其他颜色的 span, 换色时不能释放。
/// 颜色连续变化(如颜色动画)时位图会一直累积, 不适用。[reset] 时引用其 span 的标签也须一并 reset。
final class ShapeImage implements PaintResource {
  ShapeImage(this.shape, this.size, {this.rasterScale = 4}) : assert(!size.isEmpty), assert(rasterScale > 0);

  final IconShape shape;

  /// 逻辑尺寸, 即 [span] 占位框的大小。
  final Size size;

  /// 位图相对 [size] 的倍率; 默认 4, 覆盖到 4x 屏仍清晰。
  final double rasterScale;

  final _images = <Color, ui.Image>{};

  /// [color] 下的位图; 同色返回同一实例。
  ui.Image of(Color color) => _images[color] ??= _rasterize(color);

  ui.Image _rasterize(Color color) {
    final recorder = ui.PictureRecorder();
    shape.paint(Canvas(recorder)..scale(rasterScale), size, color);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync((size.width * rasterScale).ceil(), (size.height * rasterScale).ceil());
    } finally {
      picture.dispose();
    }
  }

  /// 以 [size] 占位的行内图片。
  RawImageSpan span(Color color, {ui.PlaceholderAlignment alignment = ui.PlaceholderAlignment.middle}) =>
      RawImageSpan(of(color), size, alignment: alignment);

  @override
  void reset() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
  }

  @override
  void dispose() => reset();
}
