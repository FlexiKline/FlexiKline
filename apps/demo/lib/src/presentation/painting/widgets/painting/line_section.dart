import 'dart:math' as math;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../section.dart';

/// [LinePainter]: 实线、虚线、点线, 以及铺在整行上的描边渐变。
class LineSection extends StatelessWidget {
  const LineSection({super.key});

  @override
  Widget build(BuildContext context) => const PaintingSection(
    title: '线型与描边渐变',
    caption: '同一条折线分别用实线、虚线、点线画出; 下半部分的样式带 gradient, 渐变铺在传入的 shaderRect 上, 三种线型都生效。',
    height: 186,
    create: _LinePainter.new,
  );
}

class _LinePainter extends SectionPainter {
  static const _patterns = [LinePattern.solid, LinePattern.dashed, LinePattern.dotted];
  static const _names = ['实线', '虚线', '点线'];
  static const _rowHeight = 31.0;
  static const _amplitude = 5.0;

  // ─── 状态 ───────────────────────────────────────────

  double _width = -1;
  List<Offset> _wave = const [];

  // ─── 绘制资源与样式 ─────────────────────────────────

  /// 每种线型各持一个 Painter: 样式不同, 共用会让 Paint 与 shader 反复重建。
  late final _plainLinePainters = [
    for (final p in _patterns) own(LinePainter(style: () => _style(p, gradient: false))),
  ];
  late final _gradientLinePainters = [
    for (final p in _patterns) own(LinePainter(style: () => _style(p, gradient: true))),
  ];
  late final _labelPainter = own(
    LabelPainter(
      capacity: 6,
      style: () => LabelStyle(text: TextStyle(fontSize: 10, color: colors.onSurfaceVariant)),
    ),
  );

  LineStyle _style(LinePattern pattern, {required bool gradient}) {
    final c = colors;
    return LineStyle(
      pattern: pattern,
      color: gradient ? null : c.primary,
      gradient: gradient ? LinearGradient(colors: [c.primary, c.tertiary]) : null,
      width: 2.5,
      dashes: const [8, 5],
    );
  }

  // ─── 绘制编排 ───────────────────────────────────────

  /// 以原点为中线的折线, 宽度不变时跨帧复用。
  List<Offset> _points(double width) {
    if (width != _width) {
      _width = width;
      final count = (width / 6).ceil();
      _wave = [for (var i = 0; i <= count; i++) Offset(width * i / count, math.sin(i / 5) * _amplitude)];
    }
    return _wave;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final points = _points(size.width);
    // 画布平移到每行的中线, 渐变参照矩形与点都用行内坐标。
    final shaderRect = Rect.fromLTWH(0, -_amplitude, size.width, _amplitude * 2);
    for (var row = 0; row < _patterns.length * 2; row++) {
      final index = row % _patterns.length;
      final top = _rowHeight * row;
      final name = row < _patterns.length ? _names[index] : '${_names[index]} + 渐变';
      _labelPainter.paint(canvas, name, anchor: Offset(0, top), align: Alignment.topLeft);

      canvas
        ..save()
        ..translate(0, top + _rowHeight * 0.65);
      final painter = row < _patterns.length ? _plainLinePainters[index] : _gradientLinePainters[index];
      painter.paint(canvas, points, shaderRect: shaderRect);
      canvas.restore();
    }
  }
}
