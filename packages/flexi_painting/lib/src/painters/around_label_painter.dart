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

import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';
import '../geometry/placement.dart';
import 'label_painter.dart';
import 'label_style.dart';

/// 围绕目标矩形画标签, 样式随标签所在的一侧变化(如箭头指向目标的气泡)。
///
/// 每次绘制按首选侧的样式测量, 经 [placeAround] 决定实际所在侧, 再以该侧样式绘制。
/// 构造时的 styleOf 对每一侧只在首次用到时取值, [reset] 后重新取值。
/// 各侧样式的外延尺寸相同时, 换到对侧后排版仍命中缓存。
final class AroundLabelPainter implements PaintResource {
  AroundLabelPainter({int capacity = 1, required LabelStyle Function(AxisDirection side) styleOf})
    : _label = LabelPainter(capacity: capacity),
      _styleOf = styleOf;

  final LabelPainter _label;
  final LabelStyle Function(AxisDirection side) _styleOf;

  /// 按 [AxisDirection.index] 缓存的各侧样式。
  final List<LabelStyle?> _styles = List.filled(AxisDirection.values.length, null);

  LabelStyle _styleAt(AxisDirection side) => _styles[side.index] ??= _styleOf(side);

  /// 在 [target] 的 [side] 一侧相距 [spacing] 处画标签, 返回容器矩形; [flip] 与 [bounds] 同 [placeAround]。
  Rect paint(
    Canvas canvas,
    Object key, {
    Object Function()? build,
    required Rect target,
    required AxisDirection side,
    double spacing = 0,
    bool flip = true,
    Rect? bounds,
  }) {
    final size = _label.measureWith(
      key,
      _styleAt(side),
      build: build,
      bounds: bounds,
    );
    final placed = placeAround(
      target,
      size,
      side: side,
      spacing: spacing,
      flip: flip,
      bounds: bounds,
    );
    return _label.paintWith(
      canvas,
      key,
      _styleAt(placed.side),
      build: build,
      anchor: placed.anchor,
      align: placed.align,
      bounds: bounds,
    );
  }

  /// 各侧样式过期, 下次绘制重新取值; 同时丢弃排版缓存。
  @override
  void reset() {
    _styles.fillRange(0, _styles.length, null);
    _label.reset();
  }

  @override
  void dispose() {
    _styles.fillRange(0, _styles.length, null);
    _label.dispose();
  }
}
