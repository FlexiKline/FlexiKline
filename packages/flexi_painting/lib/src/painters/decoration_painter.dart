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

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../borders/anchored_border.dart';
import '../foundation/paint_resource.dart';

/// 分两步画一个 ShapeDecoration: [paintBackground] 画阴影与填充, 调用方画内容, [paintBorder] 画边框,
/// 边框因此压在内容之上(如图片的抗锯齿裁切边、溢出的文字)。LabelPainter、ImagePainter 与 TooltipPainter 共用。
///
/// 阴影与填充交给 ShapeDecoration 自己的 BoxPainter: 它按 rect 缓存轮廓、填充、渐变 shader 与阴影,
/// rect 不变时复用; RoundedRectangleBorder 走 drawRRect 快路径。BoxPainter 跨帧持有,
/// decoration 不等或 AnchoredBorder 相对锚点变化时重建。
final class DecorationPainter implements PaintResource {
  ShapeDecoration? _source;
  BoxPainter? _box;

  /// 本帧实际使用的形状(AnchoredBorder 时是 anchorTo 之后的), 与 [_box] 同生共灭。
  ShapeBorder? _shape;

  /// [_box] 对应的锚点, 相对 body 左上角: 标签整体平移、未被夹取时它不变, BoxPainter 跨帧复用。
  Offset? _anchor;

  /// 全部实例累计创建与释放的 BoxPainter 数; 只在 debug 下累加, 供生命周期测试断言。
  @visibleForTesting
  static int debugCreated = 0;
  @visibleForTesting
  static int debugDisposed = 0;

  /// 画阴影与填充, 返回本帧实际使用的形状, 供调用方裁切内容。
  ///
  /// [anchor] 是绝对坐标, 只有 AnchoredBorder 用到。[decoration] 为 null 时释放 BoxPainter、不画、返回 null,
  /// 随后的 [paintBorder] 也不画。
  ShapeBorder? paintBackground(Canvas canvas, ShapeDecoration? decoration, Rect body, Offset anchor) {
    if (decoration == null) {
      reset();
      return null;
    }
    if (!identical(decoration, _source)) {
      if (decoration != _source) _disposeBox();
      // 值相等也换成新实例: 调用方之后持续传它时走 identical 快路径, 不必每帧深比较。
      _source = decoration;
    }
    final shape = decoration.shape;
    if (shape is AnchoredBorder) {
      final local = anchor - body.topLeft;
      if (local != _anchor) {
        _disposeBox();
        _anchor = local;
      }
    }
    final box = _box ??= _createBox(decoration, _shape = shape is AnchoredBorder ? shape.anchorTo(_anchor!) : shape);
    // textDirection 必须给: BorderRadiusDirectional 等方向相关的形状 resolve 时断言非空。
    final configuration = ImageConfiguration(size: body.size, textDirection: TextDirection.ltr);
    if (shape is RoundedRectangleBorder) {
      // 圆角矩形走 drawRRect, 没有路径缓存可保, 直接按绝对位置画。
      box.paint(canvas, body.topLeft, configuration);
    } else {
      // BoxPainter 以 offset & size 为缓存键: 平移画布后在原点绘制, 标签移动时轮廓与阴影路径仍命中缓存。
      canvas
        ..save()
        ..translate(body.left, body.top);
      box.paint(canvas, Offset.zero, configuration);
      canvas.restore();
    }
    return _shape;
  }

  /// 用本帧 [paintBackground] 的形状在 [body] 上画边框; body 须与之相同。
  ///
  /// ShapeDecoration 的 BoxPainter 本就每帧调用 shape.paint、不缓存边框, 单独画没有额外开销。
  void paintBorder(Canvas canvas, Rect body) => _shape?.paint(canvas, body, textDirection: TextDirection.ltr);

  /// 用 [shape] 代替原形状、并去掉边框重建 decoration; ShapeDecoration 没有 copyWith, 按原字段重建。
  static BoxPainter _createBox(ShapeDecoration decoration, ShapeBorder shape) {
    assert(() {
      debugCreated++;
      return true;
    }());
    return ShapeDecoration(
      color: decoration.color,
      image: decoration.image,
      gradient: decoration.gradient,
      shadows: decoration.shadows,
      shape: _InteriorOnlyBorder(shape),
    ).createBoxPainter(_noop);
  }

  /// createBoxPainter 对 onChanged 做非空断言, 必须传; 它只在 DecorationImage 异步加载完成时回调,
  /// 持有者没有自行请求重绘的通道, 图片随下一帧画出。
  static void _noop() {}

  void _disposeBox() {
    final box = _box;
    if (box != null) {
      assert(() {
        debugDisposed++;
        return true;
      }());
      box.dispose();
    }
    _box = null;
    _shape = null;
    _anchor = null;
  }

  @override
  void reset() {
    _disposeBox();
    _source = null;
  }

  @override
  void dispose() => reset();
}

/// 轮廓与填充委托给 [shape], 但不画边框: ShapeDecoration 的 BoxPainter 固定按阴影、填充、边框的顺序画,
/// 包一层才能把边框留给 [DecorationPainter.paintBorder]。阴影与填充仍走 [shape] 的 paintInterior 快路径。
///
/// 继承 OutlinedBorder 并沿用 [shape] 的 side: BoxPainter 据此在边框不透明时把纯色填充内缩半个边框宽,
/// 免得填充的抗锯齿边从边框外沿透出。
final class _InteriorOnlyBorder extends OutlinedBorder {
  _InteriorOnlyBorder(this.shape) : super(side: shape is OutlinedBorder ? shape.side : BorderSide.none);

  final ShapeBorder shape;

  @override
  OutlinedBorder copyWith({BorderSide? side}) {
    final shape = this.shape;
    return _InteriorOnlyBorder(shape is OutlinedBorder ? shape.copyWith(side: side) : shape);
  }

  @override
  EdgeInsetsGeometry get dimensions => shape.dimensions;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      shape.getInnerPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      shape.getOuterPath(rect, textDirection: textDirection);

  @override
  bool get preferPaintInterior => shape.preferPaintInterior;

  @override
  void paintInterior(Canvas canvas, Rect rect, Paint paint, {TextDirection? textDirection}) =>
      shape.paintInterior(canvas, rect, paint, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  /// ShapeBorder 的抽象成员, 只在插值(lerp)时调用; 这里不会插值, 实现保持语义正确即可。
  @override
  ShapeBorder scale(double t) => _InteriorOnlyBorder(shape.scale(t));
}
