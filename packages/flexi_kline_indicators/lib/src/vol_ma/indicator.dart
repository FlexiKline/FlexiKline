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

part of 'vol_ma.dart';

/// VolMa 移动平均指标线
@CopyWith()
@FlexiSerializable
class VolMaIndicator extends ComputedIndicator with PeriodListRecompute {
  VolMaIndicator({
    super.zIndex = 0,
    super.height = defaultSubIndicatorHeight,
    super.padding = defaultSubIndicatorPadding,

    /// 绘制相关参数
    this.volLabel = 'Vol:$nbsp',
    this.volColor,
    this.volOpacity = 1,
    this.lineOpacity = 1,
    this.calcParam = const [
      PeriodParam(period: 5, color: Color(0xFFE278E9)),
      PeriodParam(period: 10, color: Color(0xFF71B5F3)),
    ],
    this.tipsPadding = defaultTipsPadding,
    this.ticksCount = defaultSubTickCount,
    this.lineWidth = defaultIndicatorLineWidth,
    this.tipsStyle = const TextStyle(
      fontSize: defaultTextSize,
      overflow: TextOverflow.ellipsis,
      height: defaultTextHeight,
    ),
    this.precision = 4,
  }) : super(key: volMaIndicatorKey);

  final String volLabel;
  final Color? volColor; // 如不指定使用当前主题[ticksTextColor]
  final double volOpacity;

  /// 均线线条的不透明度, 替换颜色自带的 alpha, 不与它相乘(与 [volOpacity] 一致).
  /// 默认 1(不透明); 需要半透明的线设小于 1. 只作用于线条, tips 文字仍用原色.
  final double lineOpacity;
  @override
  final List<PeriodParam> calcParam;
  final EdgeInsets tipsPadding;
  final int ticksCount;
  final double lineWidth;
  final TextStyle tipsStyle;
  // 默认精度
  final int precision;

  @override
  VolMaPaintObject createPaintObject() => VolMaPaintObject();

  @override
  IndicatorCalculator createCalculator(int dataIndex) => VolMaCalculator(this, dataIndex);

  factory VolMaIndicator.fromJson(Map<String, dynamic> json) => _$VolMaIndicatorFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$VolMaIndicatorToJson(this);
}

class VolMaPaintObject<T extends VolMaIndicator> extends ComputedPaintObject<T>
    with PaintGridTicksMixin, PaintTipsMixin, PaintVolumeBarsMixin<T> {
  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _linePainters = own(
    PaintResourceList(
      (i) => LinePainter(
        style: () => LineStyle.solid(
          color: indicator.calcParam[i].color.withAlpha(indicator.lineOpacity.alpha),
          width: indicator.calcParam[i].lineWidth ?? indicator.lineWidth,
        ),
      ),
    ),
  );

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    FlexiCandleModel model = klineData.list[start];
    double minVol = model.vol;
    double maxVol = model.vol;
    for (int i = start + 1; i < end; i++) {
      model = klineData.list[i];
      maxVol = model.vol > maxVol ? model.vol : maxVol;
      minVol = model.vol < minVol ? model.vol : minVol;
    }
    final volMinmax = MinMax(max: maxVol, min: minVol);

    MinMax? maMinmax;
    final len = klineData.length;
    if (PeriodParam.isValid(indicator.calcParam, len)) {
      final int minPeriod = PeriodParam.getMinPeriodByList(indicator.calcParam)!;
      for (int i = math.max(start, minPeriod - 1); i < end; i++) {
        maMinmax = maMinmax.includeAll(klineData.list[i].getList<double>(dataIndex));
      }
    }

    return volMinmax..updateMinMax(maMinmax);
  }

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    /// 绘制Volume柱状图
    paintVolumeChart(canvas, size, start: start, end: end);

    /// 绘制VOLMA指标线
    paintVolMALine(canvas, size, start: start, end: end);
  }

  /// 绘制Volume柱状图
  void paintVolumeChart(Canvas canvas, Size size, {required int start, required int end}) {
    paintVolumeBars(canvas, start: start, end: end, alpha: indicator.volOpacity.alpha);
  }

  /// 绘制VOLMA指标线
  void paintVolMALine(Canvas canvas, Size size, {required int start, required int end}) {
    if (indicator.calcParam.isEmpty) return;
    final list = klineData.list;

    for (int j = 0; j < indicator.calcParam.length; j++) {
      double? val;
      final points = <Offset>[];
      for (int i = start; i < end; i++) {
        val = list[i].getList<double>(dataIndex)?.getItem(j);
        if (val == null) continue;
        points.add(
          Offset(indexToDx(i), valueToDy(val)),
        );
      }

      _linePainters[j].paint(canvas, points);
    }
  }

  @override
  double paintYAxisTicks(Canvas canvas, Size size) {
    return paintYAxisTickLabels(
      canvas,
      dys: tickPositions(indicator.ticksCount, start: chartRect.top, length: chartRect.height),
      precision: indicator.precision,
    );
  }

  @override
  String formatTicksValue(double value, {required int precision}) {
    // 刻度值是核心库按像素反推的(dyToValue), 与数据值差 1e-13 ~ 1e-10 量级的浮点误差.
    // 截断时误差落在边界下方会少显示末位(3091 显示成 3.0909K), 所以先用 Decimal 收到比显示位数多 3 位.
    return formatAmount(
      value.d?.round(scale: precision + 3),
      precision: precision,
      roundMode: RoundMode.truncate,
      defIfZero: '0.00',
    );
  }

  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) {
    /// onCross时, 绘制Y轴上的标记值
    paintYAxisTicksOnCross(
      canvas,
      offset,
      precision: indicator.precision,
    );
  }

  @override
  String formatTicksValueOnCross(double value, {required int precision}) {
    // 同 formatTicksValue: 十字线上的刻度值也是按像素反推的, 先收口再截断.
    return formatAmount(
      value.d?.round(scale: precision + 3),
      precision: precision,
      roundMode: RoundMode.truncate,
      defIfZero: '0.00',
    );
  }

  /// VOLMA 绘制tips区域
  @override
  Size? paintTips(
    Canvas canvas, {
    FlexiCandleModel? model,
    Offset? offset,
    Rect? tipsRect,
  }) {
    model ??= offsetToCandle(offset);
    if (model == null) return null;

    final vol = model.vol;
    final textColor = theme.ticksTextColor;
    // Ma Tips文本: 遍历参数而不是结果, 暖机期每条线输出 `MA5: --`.
    final volMaList = model.getList<double>(dataIndex);
    final params = indicator.calcParam;
    // 成交量、文本色与各周期值完全决定文本; 周期数由配置决定, 用 List 作 key。
    final tipsKey = [vol, textColor, for (int i = 0; i < params.length; i++) volMaList?.getItem(i)];

    return paintTipsText(
      canvas,
      tipsKey,
      build: () {
        /// Vol Tips文本
        final volText = formatAmount(
          vol.d,
          precision: indicator.precision,
          roundMode: RoundMode.truncate,
          prefix: indicator.volLabel,
        );
        return TextSpan(
          children: [
            TextSpan(
              text: '$volText  ',
              style: indicator.tipsStyle.copyWith(color: indicator.volColor ?? textColor),
            ),
            for (int i = 0; i < params.length; i++)
              TextSpan(
                text: formatAmount(
                  volMaList?.getItem(i)?.d,
                  precision: indicator.precision,
                  roundMode: RoundMode.truncate,
                  prefix: 'MA${params[i].period}:$nbsp',
                  suffix: '  ',
                ),
                style: indicator.tipsStyle.copyWith(color: params[i].color),
              ),
          ],
        );
      },
      tipsRect: tipsRect ?? drawableRect,
      padding: indicator.tipsPadding,
    );
  }
}
