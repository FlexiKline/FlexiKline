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

part of 'ma.dart';

/// MA 移动平均指标线
@CopyWith()
@FlexiSerializable
class MAIndicator extends ComputedIndicator with PeriodListRecompute {
  MAIndicator({
    super.zIndex = 0,
    super.height = defaultMainIndicatorHeight,
    super.padding = defaultMainIndicatorPadding,
    this.calcParam = const [
      PeriodParam(period: 5, color: Color(0xFFDD93E2)),
      PeriodParam(period: 10, color: Color(0xFFFCA744)),
      PeriodParam(period: 30, color: Color(0xFF6951FF)),
      PeriodParam(period: 60, color: Color(0xFFF15866)),
    ],
    this.precision, // 为空表示使用当前klineData的精度
    this.tipsPadding = defaultTipsPadding,
    this.lineWidth = defaultIndicatorLineWidth,
    this.tipsStyle = const TextStyle(
      fontSize: defaultTextSize,
      overflow: TextOverflow.ellipsis,
      height: defaultTipsTextHeight,
    ),
  }) : super(key: maIndicatorKey);

  @override
  final List<PeriodParam> calcParam;
  final int? precision;
  final EdgeInsets tipsPadding;
  final double lineWidth;
  final TextStyle tipsStyle;

  @override
  ComputedPaintObject createPaintObject() => MAPaintObject();

  @override
  IndicatorCalculator createCalculator(int dataIndex) => MaCalculator(this, dataIndex);

  factory MAIndicator.fromJson(Map<String, dynamic> json) => _$MAIndicatorFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$MAIndicatorToJson(this);
}

class MAPaintObject<T extends MAIndicator> extends ComputedPaintObject<T> with PaintTipsMixin {
  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _linePainters = own(
    PaintResourceList((i) => LinePainter(style: () => indicator.calcParam[i].toLineStyle(width: indicator.lineWidth))),
  );

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    final len = klineData.length;
    if (!PeriodParam.isValid(indicator.calcParam, len)) return null;

    final int minPeriod = PeriodParam.getMinPeriodByList(indicator.calcParam)!;
    start = math.max(start, minPeriod - 1);

    MinMax? minmax;
    FlexiCandleModel m;
    for (int i = start; i < end; i++) {
      m = klineData[i];
      minmax = minmax.includeAll(m.getList<double>(dataIndex));
    }
    return minmax;
  }

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    /// 绘制MA指标线
    if (indicator.calcParam.isEmpty) return;

    for (int j = 0; j < indicator.calcParam.length; j++) {
      double? val;
      final points = <Offset>[];
      for (int i = start; i < end; i++) {
        val = klineData[i].getList<double>(dataIndex)?.getItem(j);
        if (val == null) continue;
        points.add(Offset(indexToDx(i), valueToDy(val)));
      }

      _linePainters[j].paint(canvas, points);
    }
  }

  /// MA 绘制tips区域
  @override
  Size? paintTips(
    Canvas canvas, {
    FlexiCandleModel? model,
    Offset? offset,
    Rect? tipsRect,
  }) {
    model ??= offsetToCandle(offset);
    if (model == null) return null;
    final params = indicator.calcParam;
    if (params.isEmpty) return null;
    // 暖机期结果槽位整体为 null, 所以遍历参数而不是结果, 每条线缺值时输出 `MA60: --`.
    final maList = model.getList<double>(dataIndex);

    final precision = indicator.precision ?? klineData.precision;
    // 精度与各周期值完全决定文本; 周期数由配置决定, 用 List 作 key。
    final tipsKey = [precision, for (int i = 0; i < params.length; i++) maList?.getItem(i)];

    return paintTipsText(
      canvas,
      tipsKey,
      build: () => TextSpan(
        children: [
          for (int i = 0; i < params.length; i++)
            TextSpan(
              text: formatPrice(
                maList?.getItem(i)?.d,
                precision: precision,
                prefix: 'MA${params[i].period}:$nbsp',
                suffix: '  ',
              ),
              style: indicator.tipsStyle.copyWith(color: params[i].color),
            ),
        ],
      ),
      tipsRect: tipsRect ?? drawableRect,
      padding: indicator.tipsPadding,
    );
  }
}
