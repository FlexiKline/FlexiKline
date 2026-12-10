import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../section.dart';

/// [LineStyle.smoothness]、[AreaStyle.smoothness] 与 [SmoothCurve.crossingAt]: 平滑曲线、贴合的填充与两条线的交点。
class SmoothCurveSection extends StatelessWidget {
  const SmoothCurveSection({super.key});

  @override
  Widget build(BuildContext context) => PaintingSection(
    title: '平滑曲线与交点',
    caption:
        '上: 两条线用同一个 smoothness 画出, 淡色细线是同一组点的折线; 填充用相同的值贴合上方的线; '
        '实心点是 crossingAt + pointAt 求出的曲线交点, 空心圈是按直线算的交点, smoothness 为 0 时两者重合。'
        '下: 同一条平滑曲线依次用实线、虚线、点线画出, 对照虚线与点线沿曲线切成折线后的 dash 是否有折角。',
    height: 236,
    create: _SmoothCurvePainter.new,
    footer: (painter) => StatefulBuilder(
      builder: (context, setState) => Row(
        children: [
          Text('smoothness ${painter.smoothness.toStringAsFixed(2)}'),
          Expanded(
            child: Slider(
              value: painter.smoothness,
              onChanged: (value) => setState(() => painter.smoothness = value),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SmoothCurvePainter extends SectionPainter {
  static const _step = 24.0;
  static const _ys = [0.55, 0.3, 0.7, 0.2, 0.45, 0.85, 0.4, 0.6, 0.15, 0.5, 0.35, 0.75, 0.25, 0.6, 0.4, 0.8];
  static const _ysOther = [0.35, 0.6, 0.4, 0.55, 0.3, 0.5, 0.7, 0.25, 0.45, 0.3, 0.65, 0.4, 0.55, 0.2, 0.7, 0.45];
  static const _chartHeight = 104.0;

  /// 下方三行把上方 A 线按此比例压扁后画出。
  static const _patternScale = 0.3;

  double _smoothness = 0.35;
  double get smoothness => _smoothness;

  /// 样式在首次绘制时取值, 换值后 reset 让各 Painter 下一帧重新取。
  set smoothness(double value) {
    _smoothness = value;
    resetResources();
    markNeedsPaint();
  }

  late final _lineA = own(
    LinePainter(
      style: () => LineStyle.solid(color: colors.primary, width: 2, smoothness: _smoothness),
    ),
  );
  late final _lineB = own(
    LinePainter(
      style: () => LineStyle.solid(color: colors.tertiary, width: 2, smoothness: _smoothness),
    ),
  );

  /// 同一组点的折线, 对照平滑的效果; 颜色在取样式时读, 切换主题后跟着变。
  late final _polylineA = own(LinePainter(style: () => LineStyle.solid(color: colors.primary.withValues(alpha: 0.35))));
  late final _polylineB = own(
    LinePainter(style: () => LineStyle.solid(color: colors.tertiary.withValues(alpha: 0.35))),
  );
  late final _fill = own(
    AreaPainter(
      style: () => AreaStyle(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.primary.withValues(alpha: 0.35), colors.primary.withValues(alpha: 0)],
        ),
        smoothness: _smoothness,
      ),
    ),
  );
  late final _solid = own(
    LinePainter(
      style: () => LineStyle.solid(color: colors.secondary, width: 2, smoothness: _smoothness),
    ),
  );
  late final _dashed = own(
    LinePainter(
      style: () => LineStyle.dashed(color: colors.secondary, width: 2, smoothness: _smoothness),
    ),
  );
  late final _dotted = own(
    LinePainter(
      style: () => LineStyle.dotted(color: colors.secondary, width: 2, smoothness: _smoothness),
    ),
  );

  double _width = -1;
  List<Offset> _a = const [], _b = const [], _pattern = const [];

  void _layout(double width) {
    if (width == _width) return;
    _width = width;
    final count = (width / _step).floor() + 1;
    List<Offset> line(List<double> ys) => [
      for (var i = 0; i < count; i++) Offset(i * _step, ys[i % ys.length] * _chartHeight),
    ];
    _a = line(_ys);
    _b = line(_ysOther);
    _pattern = _scaled(_a, _patternScale);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _layout(size.width);
    final plot = Rect.fromLTWH(0, 0, size.width, _chartHeight);
    _fill.paintToBaseline(canvas, _a, _chartHeight, shaderRect: plot);
    _polylineA.paint(canvas, _a);
    _polylineB.paint(canvas, _b);
    _lineB.paint(canvas, _b);
    _lineA.paint(canvas, _a);
    _paintCrossings(canvas);

    canvas
      ..save()
      ..translate(0, _chartHeight + 12);
    for (final painter in [_solid, _dashed, _dotted]) {
      painter.paint(canvas, _pattern);
      canvas.translate(0, _chartHeight * _patternScale + 8);
    }
    canvas.restore();
  }

  /// 逐段求交: 曲线交点画实心点, 直线交点画空心圈作对照。
  void _paintCrossings(Canvas canvas) {
    final c = colors;
    final dot = Paint()..color = c.error;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = c.onSurfaceVariant;
    for (var i = 0; i < _a.length - 1; i++) {
      final straight = SmoothCurve.crossingAt(_a, _b, i, 0);
      if (straight != null) canvas.drawCircle(SmoothCurve.pointAt(_a, i, straight, 0), 5, ring);
      final t = SmoothCurve.crossingAt(_a, _b, i, _smoothness);
      if (t != null) canvas.drawCircle(SmoothCurve.pointAt(_a, i, t, _smoothness), 3, dot);
    }
  }

  List<Offset> _scaled(List<Offset> points, double factor) => [
    for (final p in points) Offset(p.dx, p.dy * factor),
  ];
}
