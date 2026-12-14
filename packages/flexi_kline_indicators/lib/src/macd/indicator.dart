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

part of 'macd.dart';

/// 指数平滑移动平均线MACD
///
/// DIF = EMA(C, s) - EMA(C, l)，DEA = EMA(DIF, m)，柱 MACD = (DIF - DEA) × 2；
/// 通达信 / TradingView 的首值种子口径: EMA 以第一根收盘价起步，从最旧一根起每根都有值。
@CopyWith()
@FlexiSerializable
class MACDIndicator extends ComputedIndicator {
  MACDIndicator({
    super.zIndex = 0,
    super.height = defaultSubIndicatorHeight,
    super.padding = defaultSubIndicatorPadding,

    /// Macd相关参数
    this.calcParam = const MACDParam(s: 12, l: 26, m: 9),

    /// 绘制相关参数
    this.difTips = const TipsConfig(
      label: 'DIF:$nbsp',
      // precision: 2,
      style: TextStyle(
        fontSize: defaultTextSize,
        color: Color(0xFFF15866),
        overflow: TextOverflow.ellipsis,
        height: defaultTextHeight,
      ),
    ),
    this.deaTips = const TipsConfig(
      label: 'DEA:$nbsp',
      // precision: 2,
      style: TextStyle(
        fontSize: defaultTextSize,
        color: Color(0xFF326AD5),
        overflow: TextOverflow.ellipsis,
        height: defaultTextHeight,
      ),
    ),
    this.macdTips = const TipsConfig(
      label: 'MACD:$nbsp',
      // precision: 2,
      style: TextStyle(
        fontSize: defaultTextSize,
        color: Color(0xFFF4BE4E),
        overflow: TextOverflow.ellipsis,
        height: defaultTextHeight,
      ),
    ),
    this.tipsPadding = defaultTipsPadding,
    this.tickCount = defaultSubTickCount,
    this.lineWidth = defaultIndicatorLineWidth,
    this.showLabel = true,
    this.macdLabel = 'MACD',
    this.labelStyle = const TextStyle(
      fontSize: defaultTextSize,
      overflow: TextOverflow.ellipsis,
      height: defaultTextHeight,
    ),
    this.hollowWhenRising = true,
    this.barWidthRatio = 1,
  }) : super(key: macdIndicatorKey);

  /// Macd相关参数
  @override
  final MACDParam calcParam;

  /// 绘制相关参数
  /// [macdTips] 同时控制柱与 MACD 文字的显隐，[difTips]/[deaTips] 控制对应的线与文字；
  /// 显隐只影响展示，不触发重算。
  final TipsConfig difTips;
  final TipsConfig deaTips;
  final TipsConfig macdTips;
  final EdgeInsets tipsPadding;
  final int tickCount;

  /// DIF、DEA 线与空心柱边框的线宽。
  final double lineWidth;
  // 默认精度
  // final int precision;

  /// 是否在 tips 顶部绘制参数头(名称 + 周期, 使用 [labelStyle] 并取主题刻度文本色).
  /// 默认展示; 置为 false 时只保留柱与各线数值.
  final bool showLabel;

  /// tips 参数头的指标名, 展示为 `MACD(12,26,9)`; 颜色在绘制时取 `theme.ticksTextColor`.
  final String macdLabel;
  final TextStyle labelStyle;

  /// 柱是否在「本根大于前一根」时画空心。默认 true; 设为 false 则全部画实心柱。
  final bool hollowWhenRising;

  /// 柱宽与蜡烛宽的比率，实心柱和空心柱都按它缩放。默认 1 与蜡烛同宽，0.5 为蜡烛的一半。
  /// 绘制时夹在 0.2 ~ 1，所以柱子不会超出蜡烛。
  /// 空心柱的描边宽度取 [lineWidth]、不随比率缩放，比率太小时(默认缩放下约 < 0.4)空心会退化成细线。
  final double barWidthRatio;

  @override
  ComputedPaintObject createPaintObject() => MACDPaintObject();

  @override
  IndicatorCalculator createCalculator(int dataIndex) => MacdCalculator(this, dataIndex);

  factory MACDIndicator.fromJson(Map<String, dynamic> json) => _$MACDIndicatorFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$MACDIndicatorToJson(this);
}

class MACDPaintObject<T extends MACDIndicator> extends ComputedPaintObject<T> with PaintGridTicksMixin, PaintTipsMixin {
  // ─── 绘制资源与样式 ─────────────────────────────────

  /// 实心柱与空心柱共用的画笔。颜色与线宽在每次提交前重新赋值，主题切换后不用另外清理。
  /// 端帽保持默认的 butt: 实心柱是线宽为柱宽的线段, 其他端帽会让两端各外延半个柱宽。
  final Paint _barPaint = Paint()..style = PaintingStyle.stroke;

  // 实心柱按涨跌各一组线段批次, 空心柱按涨跌各一条复用 Path。
  late final _longBars = own(PointBuffer());
  late final _shortBars = own(PointBuffer());
  final _longHollowBars = Path();
  final _shortHollowBars = Path();
  bool _hasLongHollow = false;
  bool _hasShortHollow = false;

  late final _difLinePainter = own(
    LinePainter(
      style: () => indicator.difTips.toLineStyle(themeColor: theme.lineChartColor, width: indicator.lineWidth),
    ),
  );
  late final _deaLinePainter = own(
    LinePainter(
      style: () => indicator.deaTips.toLineStyle(themeColor: theme.lineChartColor, width: indicator.lineWidth),
    ),
  );

  // ─── 配置 ───────────────────────────────────────────

  /// MACD 柱/DIF/DEA 是否展示. paint/paintTips/computeVisibleMinMax 统一按它们判断,
  /// 避免隐藏的线仍撑大 Y 轴; 只影响展示, 不触发重算.
  bool get _showMacd => indicator.macdTips.isShow;
  bool get _showDif => indicator.difTips.isShow;
  bool get _showDea => indicator.deaTips.isShow;

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    final len = klineData.length;
    if (!indicator.calcParam.isValid(len)) return null;
    // 首值种子: 最旧一根也有值, 无需按暖机截断.

    final showMacd = _showMacd, showDif = _showDif, showDea = _showDea;
    MinMax? minmax;
    for (int i = start; i < end; i++) {
      final ret = klineData[i].get<MacdResult>(dataIndex);
      if (ret == null) continue;
      if (showMacd) minmax = minmax.include(ret.macd);
      if (showDif) minmax = minmax.include(ret.dif);
      if (showDea) minmax = minmax.include(ret.dea);
    }
    return minmax;
  }

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    /// 绘制MACD图
    if (!indicator.calcParam.isValid(klineData.length)) return;

    final showMacd = _showMacd, showDif = _showDif, showDea = _showDea;
    final difPoints = <Offset>[];
    final deaPoints = <Offset>[];
    final double zeroDy = valueToDy(0.0);

    // 柱宽 = 蜡烛宽 × 比率, 比率夹在 0.2 ~ 1 所以柱子不会超出蜡烛.
    // 在这里夹而不是构造时夹: copyWith 的生成代码要求构造参数直接对应字段.
    final ratio = indicator.barWidthRatio.clamp(0.2, 1.0);
    final solidWidth = candleWidth * ratio;
    final hollowHalf = (candleWidthHalf - candleSpacing) * ratio;

    MacdResult? ret;
    MacdResult? prev;
    for (int i = start; i < end; i++) {
      ret = klineData[i].get(dataIndex);
      if (ret == null) continue;
      final dx = indexToDx(i);
      if (showDif) difPoints.add(Offset(dx, valueToDy(ret.dif)));
      if (showDea) deaPoints.add(Offset(dx, valueToDy(ret.dea)));
      if (!showMacd) continue;

      prev = klineData.get(i - 1)?.get(dataIndex);
      final isLong = ret.macd.sign >= 0; // 0 归涨色
      if (indicator.hollowWhenRising && prev != null && ret.macd > prev.macd) {
        final bar = Rect.fromPoints(
          Offset(dx - hollowHalf, zeroDy),
          Offset(dx + hollowHalf, valueToDy(ret.macd)),
        );
        if (isLong) {
          _longHollowBars.addRect(bar);
          _hasLongHollow = true;
        } else {
          _shortHollowBars.addRect(bar);
          _hasShortHollow = true;
        }
      } else {
        (isLong ? _longBars : _shortBars).addSegment(dx, zeroDy, dx, valueToDy(ret.macd));
      }
    }

    _barPaint.strokeWidth = solidWidth;
    _longBars.flush(canvas, ui.PointMode.lines, _barPaint..color = longColor);
    _shortBars.flush(canvas, ui.PointMode.lines, _barPaint..color = shortColor);
    _barPaint.strokeWidth = indicator.lineWidth;
    if (_hasLongHollow) {
      canvas.drawPath(_longHollowBars, _barPaint..color = longColor);
      _longHollowBars.reset();
      _hasLongHollow = false;
    }
    if (_hasShortHollow) {
      canvas.drawPath(_shortHollowBars, _barPaint..color = shortColor);
      _shortHollowBars.reset();
      _hasShortHollow = false;
    }

    _difLinePainter.paint(canvas, difPoints);
    _deaLinePainter.paint(canvas, deaPoints);
  }

  @override
  double paintYAxisTicks(Canvas canvas, Size size) {
    return paintYAxisTickLabels(
      canvas,
      dys: tickPositions(indicator.tickCount, start: chartRect.top, length: chartRect.height),
      precision: klineData.precision,
    );
  }

  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) {
    /// onCross时, 绘制Y轴上的标记值
    paintYAxisTicksOnCross(
      canvas,
      offset,
      precision: klineData.precision,
    );
  }

  @override
  Size? paintTips(
    Canvas canvas, {
    FlexiCandleModel? model,
    Offset? offset,
    Rect? tipsRect,
  }) {
    model ??= offsetToCandle(offset);
    if (model == null) return null;
    // 只要十字线落在K线上就画参数头; 没有结果时各线显示 `--`.
    final macd = model.get<MacdResult>(dataIndex);

    final precision = klineData.precision;
    final textColor = theme.textColor;
    final labelColor = theme.ticksTextColor;
    return paintTipsText(
      canvas,
      (macd?.macd, macd?.dif, macd?.dea, precision, textColor, labelColor),
      build: () {
        final calcParam = indicator.calcParam;
        return TextSpan(
          children: [
            if (indicator.showLabel)
              TextSpan(
                text: '${indicator.macdLabel}(${calcParam.s},${calcParam.l},${calcParam.m})$nbsp',
                style: indicator.labelStyle.copyWith(color: labelColor),
              ),
            // 顺序: MACD、DIF、DEA. 价格量纲, 截断并跟随 klineData.precision.
            for (final (tips, value) in [
              (indicator.macdTips, macd?.macd),
              (indicator.difTips, macd?.dif),
              (indicator.deaTips, macd?.dea),
            ])
              if (tips.isShow)
                TextSpan(
                  text: formatPrice(
                    value?.d,
                    precision: tips.getP(precision),
                    prefix: tips.label,
                    suffix: ' ',
                  ),
                  style: tips.style.ensure(textColor),
                ),
          ],
        );
      },
      tipsRect: tipsRect ?? drawableRect,
      padding: indicator.tipsPadding,
    );
  }
}
