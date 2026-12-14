import 'dart:math' as math;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/material.dart';

import '../../../../config/app_kline_config.dart';
import '../../../../config/app_kline_indicator_config.dart';
import '../section.dart';
import 'kline_section.dart';

/// 折线图、涨跌线图、[LineConfig.gradient] 描边渐变与 [LineConfig.smoothness] 平滑。
///
/// 折线图与涨跌线图的渐变取自 [CandleIndicator] 的 lineGradientConfig、longGradientConfig、shortGradientConfig,
/// 画法同 CandlePaintObject: 填充在下、描边在上, 涨跌线图以最新价(末点)为分界线。
class LineChartSection extends StatelessWidget {
  const LineChartSection(this.configuration, this.indicatorConfig, {super.key});

  final AppKlineConfig configuration;
  final AppKlineIndicatorConfig indicatorConfig;

  @override
  Widget build(BuildContext context) => PaintingSection(
    title: '折线图与描边渐变',
    caption:
        '上: 折线图, 填充自上而下渐隐。中: 涨跌线图, 以最新价为界, 上方涨色、下方跌色, 描边与填充各一次提交。'
        'LineConfig.gradient 给实线、虚线、点线加横向渐变(toLineStyle 以配置色为基色)。'
        '下: 同一组点, 淡色为折线, 实色为 LineConfig.smoothness 0.5 的平滑曲线。',
    height: 312,
    create: () => _LineChartPainter(configuration, indicatorConfig),
  );
}

class _LineChartPainter extends KlineSectionPainter {
  _LineChartPainter(super.configuration, super.indicatorConfig);

  static const _titles = ['折线图', '涨跌线图', 'LineConfig.gradient', 'LineConfig.smoothness'];
  static const _chartHeight = 80.0;
  static const _labelHeight = 14.0;
  static const _lineWidth = 1.5;

  // ─── 状态 ───────────────────────────────────────────

  double _width = -1;
  List<Offset> _wave = const [];
  List<Offset> _sparse = const [];

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _candle = indicatorConfig.candle;

  late final _labelPainter = own(
    LabelPainter(
      capacity: 4,
      style: () => LabelStyle(text: TextStyle(fontSize: 10, color: theme.ticksTextColor)),
    ),
  );

  late final _linePainter = own(
    LinePainter(
      style: () => LineStyle.solid(color: theme.lineChartColor, width: _lineWidth),
    ),
  );
  late final _lineFillPainter = own(
    AreaPainter(
      style: () {
        final gradient = _candle.lineFill?.createGradient(baseColor: theme.lineChartColor);
        return gradient == null ? null : AreaStyle(gradient: gradient);
      },
    ),
  );

  late final _updownLinePainter = own(
    LinePainter(
      style: () => LineStyle.solid(color: theme.longColor, belowColor: theme.shortColor, width: _lineWidth),
    ),
  );
  late final _updownFillPainter = own(
    AreaPainter(
      style: () {
        final long = _candle.longFill?.createGradient(baseColor: theme.longColor);
        final short = _candle.shortFill?.createGradient(baseColor: theme.shortColor);
        if (long == null && short == null) return null;
        return AreaStyle(
          color: Colors.transparent,
          gradient: long,
          belowColor: Colors.transparent,
          belowGradient: short,
        );
      },
    ),
  );

  /// 同一份 LineConfig 换线型, 各持一个 Painter。
  late final _configuredLinePainters = [
    for (final type in LineType.values) own(LinePainter(style: () => _gradientLine(type).toLineStyle())),
  ];

  /// 同一份 LineConfig 只换 smoothness, 对照折线与平滑曲线。
  late final _polylinePainter = own(LinePainter(style: () => _smoothLine(0).toLineStyle()));
  late final _smoothLinePainter = own(LinePainter(style: () => _smoothLine(0.5).toLineStyle()));

  LineConfig _smoothLine(double smoothness) => LineConfig(
    paint: PaintConfig(
      color: smoothness == 0 ? theme.lineChartColor.withValues(alpha: 0.3) : theme.lineChartColor,
      strokeWidth: 2,
    ),
    smoothness: smoothness,
  );

  LineConfig _gradientLine(LineType type) => LineConfig(
    type: type,
    dashes: const [6, 4],
    paint: PaintConfig(color: theme.lineChartColor, strokeWidth: 2.5),
    gradient: const GradientConfig(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      startAlpha: 1,
      endAlpha: 0.1,
    ),
  );

  // ─── 绘制编排 ───────────────────────────────────────

  /// 一屏收盘价折线, 原点在绘图区左上角; 宽度不变时跨帧复用。
  List<Offset> _points(double width) {
    if (width != _width) {
      _width = width;
      final count = (width / 4).ceil();
      const height = _chartHeight - _labelHeight;
      _wave = [
        for (var i = 0; i <= count; i++)
          Offset(
            width * i / count,
            height * (0.5 - 0.3 * math.sin(i / 9) - 0.12 * math.sin(i / 3.3) - 0.08 * i / count),
          ),
      ];
      // 间距 24 的稀疏点, 平滑与折线的差别看得清。
      _sparse = [
        for (var i = 0; i * 6 < _wave.length; i++) Offset(_wave[i * 6].dx, _wave[i * 6].dy * 0.9),
      ];
    }
    return _wave;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final points = _points(size.width);
    final plot = Rect.fromLTWH(0, 0, size.width, _chartHeight - _labelHeight);
    final latest = points.last.dy;

    for (var row = 0; row < 2; row++) {
      final top = row * _chartHeight;
      _labelPainter.paint(canvas, row, build: () => _titles[row], anchor: Offset(0, top));
      canvas
        ..save()
        ..translate(0, top + _labelHeight);
      if (row == 0) {
        _lineFillPainter.paintToBaseline(canvas, points, plot.bottom, shaderRect: plot);
        _linePainter.paint(canvas, points, shaderRect: plot);
      } else {
        _updownFillPainter.paintToBaseline(canvas, points, latest, split: latest, shaderRect: plot);
        _updownLinePainter.paint(canvas, points, split: latest, shaderRect: plot);
      }
      canvas.restore();
    }

    const top = 2 * _chartHeight;
    _labelPainter.paint(canvas, 2, build: () => _titles[2], anchor: const Offset(0, top));
    final rect = Rect.fromLTWH(0, 0, size.width, 6);
    final segment = [const Offset(0, 3), Offset(size.width, 3)];
    for (final (i, painter) in _configuredLinePainters.indexed) {
      canvas
        ..save()
        ..translate(0, top + _labelHeight + 8 + i * 12);
      painter.paint(canvas, segment, shaderRect: rect);
      canvas.restore();
    }

    const smoothTop = 3 * _chartHeight;
    _labelPainter.paint(canvas, 3, build: () => _titles[3], anchor: const Offset(0, smoothTop));
    canvas
      ..save()
      ..translate(0, smoothTop + _labelHeight);
    _polylinePainter.paint(canvas, _sparse);
    _smoothLinePainter.paint(canvas, _sparse);
    canvas.restore();
  }
}
