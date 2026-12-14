import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../demo_image.dart';
import '../section.dart';

/// [ImagePainter]: 摆放同 LabelPainter; 有 decoration 时按形状内轮廓裁切图片。
class ImageSection extends StatelessWidget {
  const ImageSection({super.key});

  @override
  Widget build(BuildContext context) => const PaintingSection(
    title: '图片',
    caption: '依次为: 无装饰不裁切、圆角裁切、气泡裁切(箭头区域不画图片)。',
    height: 90,
    create: _ImagePainter.new,
  );
}

class _ImagePainter extends SectionPainter {
  static const _side = BorderSide(color: Colors.black26);

  static final _styles = [
    const ImageStyle(size: Size(56, 56)),
    ImageStyle(
      size: const Size(56, 56),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(side: _side, borderRadius: BorderRadius.circular(12)),
      ),
    ),
    ImageStyle(
      size: const Size(56, 56),
      fit: BoxFit.cover,
      decoration: ShapeDecoration(
        color: Colors.black12,
        shape: BubbleBorder(side: _side, borderRadius: BorderRadius.circular(16), direction: AxisDirection.down),
      ),
    ),
  ];

  // ─── 绘制资源与样式 ─────────────────────────────────

  /// 每个 ImagePainter 只缓存一个装饰, 三种形状各用一个。
  late final _imagePainters = [for (final _ in _styles) own(ImagePainter())];
  final _image = checkerImage();

  // ─── 配置与生命周期 ─────────────────────────────────

  @override
  void dispose() {
    _image.dispose();
    super.dispose();
  }

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / _styles.length;
    for (final (i, style) in _styles.indexed) {
      final anchor = Offset(step * (i + 0.5), size.height - 10);
      _imagePainters[i].paintWith(canvas, _image, style, anchor: anchor, align: Alignment.bottomCenter);
      paintAnchor(canvas, anchor);
    }
  }
}
