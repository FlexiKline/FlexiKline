import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../demo_image.dart';
import '../section.dart';

/// 折线上的圆形标记: [LabelPainter] 画固定尺寸的字母徽标, [ImagePainter] 画带描边圈与光晕的圆形头像。
class CircleMarkSection extends StatelessWidget {
  const CircleMarkSection({super.key});

  @override
  Widget build(BuildContext context) => const PaintingSection(
    title: '圆形标记',
    caption:
        '左: 字母徽标, minWidth = maxWidth 定宽, TextStyle.height 取直径 / 字号让容器成为正方形, '
        'LabelStyle.capHeight 让指定字形高度在圆心居中; 示例按字形分别取值。'
        'CircleBorder 画底色与描边。'
        '右两个: 圆形头像, CircleBorder 按描边内侧裁切图片, 描边画在图片之上; 半透明外圈是 spreadRadius 的 BoxShadow, '
        '不参与摆放与夹取。底色不透明时外圈只露出一圈环。',
    height: 120,
    create: _CircleMarkPainter.new,
  );
}

class _CircleMarkPainter extends SectionPainter {
  static const _background = Color(0xFF1C1D22);
  static const _white = Color(0xFFF5F5F5);
  static const _blue = Color(0xFF8AB4FF);
  static const _ringBlue = Color(0xFF6EA8FF);

  static const _badgeSize = 24.0;
  static const _badgeFont = 13.0;
  static const _avatarSize = Size.square(30);

  /// 行高取圆的直径, 容器成为正方形; [capHeight] 为要居中的那段字形占字号的比例, 与字体的行距分配无关。
  static LabelStyle _badgeStyle(Color color, {double capHeight = 0.7}) => LabelStyle(
    text: TextStyle(fontSize: _badgeFont, color: color, height: _badgeSize / _badgeFont),
    textAlign: TextAlign.center,
    minWidth: _badgeSize,
    maxWidth: _badgeSize,
    capHeight: capHeight,
    decoration: ShapeDecoration(
      color: Colors.black,
      shape: CircleBorder(side: BorderSide(color: color, width: 3)),
    ),
  );

  static const _photoStyle = ImageStyle(
    size: _avatarSize,
    fit: BoxFit.cover,
    decoration: ShapeDecoration(
      shape: CircleBorder(side: BorderSide(color: _white, width: 3)),
      shadows: [BoxShadow(color: Color(0x4DFFFFFF), spreadRadius: 7)],
    ),
  );

  /// 透明底的图片配不透明底色; padding 让图形落在圈内。
  static const _iconStyle = ImageStyle(
    size: _avatarSize,
    padding: EdgeInsets.all(5),
    decoration: ShapeDecoration(
      color: Color(0xFF7FB8E8),
      shape: CircleBorder(side: BorderSide(color: _ringBlue, width: 3)),
      shadows: [BoxShadow(color: Color(0x4D6EA8FF), spreadRadius: 7)],
    ),
  );

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _blueBadgeLabelPainter = own(LabelPainter(style: () => _badgeStyle(_blue)));
  late final _whiteBadgeLabelPainter = own(LabelPainter(style: () => _badgeStyle(_white)));
  // 小写字母和中文的 capHeight 独立设置，用于观察不同字形的居中效果。
  late final _lowerBadgeLabelPainter = own(LabelPainter(style: () => _badgeStyle(_blue, capHeight: 0.5)));
  late final _cjkBadgeLabelPainter = own(LabelPainter(style: () => _badgeStyle(_white)));
  late final _photoPainter = own(ImagePainter(style: () => _photoStyle));
  late final _iconPainter = own(ImagePainter(style: () => _iconStyle));
  late final _starImage = own(ShapeImage(const StarShape(), _avatarSize));
  final _checker = checkerImage();

  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;

  // ─── 配置与生命周期 ─────────────────────────────────

  @override
  void dispose() {
    _checker.dispose();
    super.dispose();
  }

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      Paint()..color = _background,
    );

    final photoAt = Offset(w * 0.72, 32);
    final badgeAt = Offset(w * 0.15, 86);
    final iconAt = Offset(w * 0.5, 82);
    // 与 badgeAt 同一列, 落在白线第一段上: y = 60 - 40 * (0.15 / 0.4)。
    final whiteBadgeAt = Offset(w * 0.15, 45);
    // 落在蓝线 iconAt → (w, 96) 与白线 photoAt → (w, 70) 上。
    final lowerBadgeAt = Offset(w * 0.86, 92);
    final cjkBadgeAt = Offset(w * 0.9, 56);
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, 60)
          ..lineTo(w * 0.4, 20)
          ..lineTo(photoAt.dx, photoAt.dy)
          ..lineTo(w, 70),
        _line..color = _white,
      )
      ..drawPath(
        Path()
          ..moveTo(0, 80)
          ..lineTo(badgeAt.dx, badgeAt.dy)
          ..lineTo(w * 0.32, 100)
          ..lineTo(iconAt.dx, iconAt.dy)
          ..lineTo(w, 96),
        _line..color = _blue,
      );

    _blueBadgeLabelPainter.paint(canvas, 'S', anchor: badgeAt, align: Alignment.center);
    _whiteBadgeLabelPainter.paint(canvas, 'B', anchor: whiteBadgeAt, align: Alignment.center);
    _lowerBadgeLabelPainter.paint(canvas, 'a', anchor: lowerBadgeAt, align: Alignment.center);
    _cjkBadgeLabelPainter.paint(canvas, '中', anchor: cjkBadgeAt, align: Alignment.center);
    _photoPainter.paint(canvas, _checker, anchor: photoAt, align: Alignment.center);
    _iconPainter.paint(canvas, _starImage.of(Colors.amber), anchor: iconAt, align: Alignment.center);
  }
}
