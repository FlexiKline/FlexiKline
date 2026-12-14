import 'dart:math' as math;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../section.dart';

/// [AreaPainter]: 折线到基准线的面积、涨跌分色、两条线之间的带、闭合多边形; 填充与描边各自带渐变。
class AreaSection extends StatelessWidget {
  const AreaSection({super.key});

  @override
  Widget build(BuildContext context) => const PaintingSection(
    title: '面积填充与涨跌分色',
    caption:
        '左上: 折线到底边的面积, 填充自上而下渐隐, 描边横向渐变。'
        '右上: 以虚线为分界线, 上方取涨色、下方取跌色, 描边与填充各提交一次, 渐变在分界处突变。'
        '左下: 两条折线之间的带。右下: 闭合多边形, 填充斜向渐变。',
    height: 196,
    create: _AreaPainter.new,
  );
}

class _AreaPainter extends SectionPainter {
  static const _gap = 8.0;
  static const _labelHeight = 14.0;

  static const _titles = ['折线到基准线', '涨跌分色', '带', '多边形'];

  // ─── 状态 ───────────────────────────────────────────

  Size? _cell;
  List<Offset> _wave = const [];
  List<Offset> _cross = const [];
  List<Offset> _upper = const [];
  List<Offset> _lower = const [];
  List<Offset> _shape = const [];

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _labelPainter = own(
    LabelPainter(
      capacity: 4,
      style: () => LabelStyle(text: TextStyle(fontSize: 10, color: colors.onSurfaceVariant)),
    ),
  );

  // 面积 + 渐变描边。
  late final _baseFillPainter = own(AreaPainter(style: () => AreaStyle(gradient: _fade(colors.primary, down: true))));
  late final _baseLinePainter = own(
    LinePainter(
      style: () => LineStyle.solid(gradient: LinearGradient(colors: [colors.primary, colors.tertiary]), width: 2),
    ),
  );

  // 涨跌分色: tertiary 为涨, error 为跌。
  late final _splitFillPainter = own(
    AreaPainter(
      style: () => AreaStyle(
        gradient: _fade(colors.tertiary, down: true),
        belowGradient: _fade(colors.error, down: false),
      ),
    ),
  );
  late final _splitLinePainter = own(
    LinePainter(
      style: () => LineStyle.solid(color: colors.tertiary, belowColor: colors.error, width: 2),
    ),
  );
  late final _splitBaseLinePainter = own(
    LinePainter(
      style: () => LineStyle.dashed(color: colors.outline, dashes: const [4, 3]),
    ),
  );

  // 带与多边形。
  late final _bandFillPainter = own(AreaPainter(style: () => AreaStyle(color: colors.primary.withValues(alpha: 0.25))));
  late final _edgeLinePainter = own(LinePainter(style: () => LineStyle.solid(color: colors.primary, width: 1.5)));
  late final _polygonFillPainter = own(
    AreaPainter(
      style: () => AreaStyle(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.tertiary.withValues(alpha: 0.6), colors.primary.withValues(alpha: 0.1)],
        ),
      ),
    ),
  );
  late final _polygonEdgeLinePainter = own(
    LinePainter(style: () => LineStyle.solid(color: colors.tertiary, width: 1.5)),
  );

  /// [color] 从 50% 渐隐到 0, [down] 为真时自上而下, 否则自下而上。
  LinearGradient _fade(Color color, {required bool down}) => LinearGradient(
    begin: down ? Alignment.topCenter : Alignment.bottomCenter,
    end: down ? Alignment.bottomCenter : Alignment.topCenter,
    colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0)],
  );

  // ─── 绘制编排 ───────────────────────────────────────

  /// 单元格内的几何, 单元格尺寸不变时跨帧复用; 坐标相对单元格左上角, 绘图区在标签之下。
  void _build(Size cell) {
    if (cell == _cell) return;
    _cell = cell;
    final plot = Rect.fromLTRB(0, _labelHeight, cell.width, cell.height);
    final count = (cell.width / 5).ceil();
    final amp = plot.height * 0.3;
    final mid = plot.center.dy;
    double x(int i) => cell.width * i / count;
    _wave = [for (var i = 0; i <= count; i++) Offset(x(i), plot.bottom - plot.height * (0.45 + 0.3 * math.sin(i / 5)))];
    _cross = [for (var i = 0; i <= count; i++) Offset(x(i), mid - amp * math.sin(i / 4))];
    _upper = [
      for (var i = 0; i <= count; i++)
        Offset(x(i), mid + amp * math.sin(i / 6) - plot.height * 0.1 * (1.3 + math.sin(i / 9))),
    ];
    _lower = [
      for (var i = 0; i <= count; i++)
        Offset(x(i), mid + amp * math.sin(i / 6) + plot.height * 0.1 * (1.3 + math.sin(i / 9))),
    ];
    final center = plot.center;
    _shape = [
      for (var k = 0; k < 6; k++)
        center +
            Offset.fromDirection(
              math.pi * 2 * k / 6 - math.pi / 2,
              (k.isEven ? 0.48 : 0.3) * plot.height,
            ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = Size((size.width - _gap) / 2, (size.height - _gap) / 2);
    _build(cell);
    final plot = Rect.fromLTRB(0, _labelHeight, cell.width, cell.height);
    final area = Offset.zero & cell;
    final mid = plot.center.dy;

    for (var i = 0; i < 4; i++) {
      canvas
        ..save()
        ..translate((i % 2) * (cell.width + _gap), (i ~/ 2) * (cell.height + _gap))
        ..clipRect(area);
      _labelPainter.paint(canvas, i, build: () => _titles[i], anchor: Offset.zero);
      switch (i) {
        case 0:
          _baseFillPainter.paintToBaseline(canvas, _wave, plot.bottom, shaderRect: plot);
          _baseLinePainter.paint(canvas, _wave, shaderRect: area);
        case 1:
          _splitFillPainter.paintToBaseline(canvas, _cross, mid, split: mid, shaderRect: plot);
          _splitBaseLinePainter.paint(canvas, [Offset(0, mid), Offset(cell.width, mid)]);
          _splitLinePainter.paint(canvas, _cross, split: mid, shaderRect: plot);
        case 2:
          _bandFillPainter.paintBand(canvas, _upper, _lower);
          _edgeLinePainter
            ..paint(canvas, _upper)
            ..paint(canvas, _lower);
        default:
          _polygonFillPainter.paintPolygon(canvas, _shape, shaderRect: plot);
          _polygonEdgeLinePainter.paint(canvas, _shape, close: true);
      }
      canvas.restore();
    }
  }
}
