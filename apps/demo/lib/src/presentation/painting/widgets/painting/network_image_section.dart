import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../section.dart';

/// [ProviderImage] 把 NetworkImage 解析成 ui.Image, 交给 [ImagePainter] 与带 shape 的 [RawImageSpan]。
class NetworkImageSection extends StatelessWidget {
  const NetworkImageSection({super.key});

  @override
  Widget build(BuildContext context) => PaintingSection(
    title: '网络图片',
    caption:
        '左: ImagePainter 画圆形头像与描边圈。右: 标签里的 RawImageSpan 带 CircleBorder, 与多色文字排成一行; '
        '加载完成前用同尺寸的 ShapeImage 圆点占位, 标签宽度不变。重新加载会 reset ProviderImage。',
    height: 56,
    create: _NetworkImagePainter.new,
    footer: (painter) => Align(
      alignment: Alignment.centerRight,
      child: TextButton(onPressed: painter.reload, child: const Text('重新加载')),
    ),
  );
}

class _NetworkImagePainter extends SectionPainter {
  static const _avatarSize = Size(40, 40);
  static const _inlineSize = Size(20, 20);
  static const _provider = ResizeImage(
    NetworkImage('https://avatars.githubusercontent.com/u/167389303'),
    width: 96,
  );

  // ─── 状态 ───────────────────────────────────────────

  void reload() {
    _images.reset();
    markNeedsPaint();
  }

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _images = own(ProviderImage(onChange: markNeedsPaint));

  late final _avatarPainter = own(
    ImagePainter(
      style: () => ImageStyle(
        size: _avatarSize,
        fit: BoxFit.cover,
        decoration: ShapeDecoration(
          color: colors.surfaceContainerHighest,
          shape: CircleBorder(side: BorderSide(color: colors.outline, width: 2)),
        ),
      ),
    ),
  );

  late final _labelPainter = own(
    LabelPainter(
      style: () => LabelStyle(
        text: TextStyle(fontSize: 13, color: colors.onInverseSurface),
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        decoration: ShapeDecoration(color: colors.inverseSurface, shape: const StadiumBorder()),
      ),
    ),
  );

  late final _placeholderImage = own(ShapeImage(const CircleShape(), _inlineSize));

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;
    final image = _images.of(_provider);
    final center = Offset(_avatarSize.width / 2 + 8, size.height / 2);
    if (image != null) {
      _avatarPainter.paint(canvas, image, anchor: center, align: Alignment.center);
    } else {
      // 未就绪时画出装饰(底色与描边圈), 图片区留空。
      canvas.drawCircle(center, _avatarSize.width / 2, Paint()..color = c.surfaceContainerHighest);
    }

    // key 带上图片实例: 就绪前后排版不同, 否则会命中占位时的排版。
    _labelPainter.paint(
      canvas,
      (#open, image),
      build: () => TextSpan(
        children: [
          if (image != null)
            RawImageSpan(
              image,
              _inlineSize,
              shape: CircleBorder(side: BorderSide(color: c.onInverseSurface, width: 1)),
              filterQuality: FilterQuality.medium,
            )
          else
            _placeholderImage.span(c.outline),
          TextSpan(
            text: ' 开仓 ',
            style: TextStyle(color: c.inversePrimary),
          ),
          const TextSpan(text: 'BTCUSDT '),
          const TextSpan(
            text: '多 ',
            style: TextStyle(color: Colors.green),
          ),
          const TextSpan(text: '10X'),
        ],
      ),
      anchor: Offset(_avatarSize.width + 32, size.height / 2),
      align: Alignment.centerLeft,
    );
  }
}
