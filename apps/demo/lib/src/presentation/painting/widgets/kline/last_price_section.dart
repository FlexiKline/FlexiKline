import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/material.dart';

import '../../../../config/app_kline_config.dart';
import '../../../../config/app_kline_indicator_config.dart';
import '../section.dart';
import 'kline_section.dart';

/// 最后价标签(最新蜡烛滚出视区时): 断开的虚线 + 价格 + 箭头。
///
/// 样式取自 [CandleIndicator.offViewPriceMark] 的配置(demo K 线页同一份), 箭头同 CandlePaintObject 默认的 [TriangleShape]。
class LastPriceSection extends StatelessWidget {
  const LastPriceSection(this.configuration, this.indicatorConfig, {super.key});

  final AppKlineConfig configuration;
  final AppKlineIndicatorConfig indicatorConfig;

  @override
  Widget build(BuildContext context) => PaintingSection(
    title: '最后价',
    caption: '配置来自 AppKlineIndicatorConfig 的 candle.offViewPriceMark; 虚线在标签处断开, 半透明背景下不透出线。',
    height: 120,
    create: () => _LastPricePainter(configuration, indicatorConfig),
  );
}

/// 一种样式: 名字、配置, 以及按主题与涨跌色解析出的标签样式。
typedef _LastStyle = ({
  String name,
  MarkConfig mark,
  LabelStyle Function(IFlexiKlineTheme theme, Color candle) resolve,
});

class _LastPricePainter extends KlineSectionPainter {
  _LastPricePainter(super.configuration, super.indicatorConfig);

  static const _price = '1234.56';
  static const _nameConfig = TextAreaConfig(style: TextStyle(fontSize: 10));

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _labelPainters = [for (final _ in _styles) own(LabelPainter())];

  /// 每种样式的刻度线配置不同, 各持一个 Painter; 线条在标签处断开, 用线段组一次提交。
  late final _linePainters = [
    for (final style in _styles)
      own(LinePainter(style: () => style.mark.line.toLineStyle(themeColor: theme.markLineColor))),
  ];
  late final _nameLabelPainter = own(
    LabelPainter(capacity: 3, style: () => _nameConfig.toLabelStyle(textColor: theme.ticksTextColor)),
  );

  /// 箭头与文字同色; 各样式颜色不同, 各持一份(ShapeImage 只缓存一种颜色)。
  late final _arrowImages = [for (final _ in _styles) own(ShapeImage(const TriangleShape(), const Size(5, 6)))];

  late final _mark = indicatorConfig.candle.offViewPriceMark;

  // 每种样式各持一份配置实例: toLabelStyle 按实例单项记忆, 共用实例而颜色不同会每帧重算。
  late final _candle = _mark.copyWith(
    text: _mark.text.copyWith(borderRadius: const BorderRadius.all(Radius.circular(2))),
  );

  /// 默认边框是 BorderStyle.none, 描边要显式给宽度; 颜色留透明, 由 toLabelStyle 的 borderColor 兜底。
  late final _outline = _mark.copyWith(
    text: _mark.text.copyWith(border: const BorderSide(color: Colors.transparent)),
  );

  late final List<_LastStyle> _styles = [
    (
      name: '半透明(同 CandlePaintObject)',
      mark: _mark,
      resolve: (theme, _) =>
          _mark.text.toLabelStyle(textColor: theme.lastPriceColor, backgroundColor: theme.lastPriceBg),
    ),
    (
      name: '蜡烛色背景',
      mark: _candle,
      resolve: (_, candle) => _candle.text.toLabelStyle(textColor: Colors.white, backgroundColor: candle),
    ),
    (
      name: '描边',
      mark: _outline,
      resolve: (theme, _) => _outline.text.toLabelStyle(textColor: theme.textColor, borderColor: theme.markLineColor),
    ),
  ];

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    final rowHeight = size.height / _styles.length;
    for (final (i, style) in _styles.indexed) {
      final y = rowHeight * (i + 0.5);
      final labelStyle = style.resolve(theme, theme.longColor);
      final label = _labelPainters[i].paintWith(
        canvas,
        _price,
        labelStyle,
        build: () => TextSpan(
          children: [
            const TextSpan(text: '$_price '),
            _arrowImages[i].span(labelStyle.text.color!),
          ],
        ),
        anchor: Offset(size.width * 0.7, y),
        align: Alignment.center,
      );

      final gap = style.mark.spacing;
      _linePainters[i].paintSegments(canvas, [
        Offset(0, y),
        Offset(label.left - gap, y),
        Offset(label.right + gap, y),
        Offset(size.width, y),
      ]);

      _nameLabelPainter.paint(canvas, style.name, anchor: Offset(0, y - 2), align: Alignment.bottomLeft);
    }
  }
}
