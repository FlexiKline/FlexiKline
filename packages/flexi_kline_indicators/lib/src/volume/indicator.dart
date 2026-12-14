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

part of 'volume.dart';

/// 主区成交量柱: 叠在蜡烛下方, 底边对齐主区图表底边, 按涨跌色半透明绘制。
///
/// 直接读取每根蜡烛的成交量, 不占计算槽位。以 [PaintMode.alone] 使用自己的纵向区间(最小值归零),
/// 不并入价格区间, 也不画 Y 轴刻度与十字线标签。
@CopyWith()
@FlexiSerializable
class VolumeIndicator extends DirectIndicator {
  VolumeIndicator({
    super.zIndex = -2,
    super.height = defaultSubIndicatorHeight,
    super.padding = defaultMainIndicatorPadding,
    this.heightRatio = 0.2,
    this.tips = const TipsConfig(
      label: 'Vol:$nbsp',
      precision: 4,
      style: TextStyle(
        fontSize: defaultTextSize,
        overflow: TextOverflow.ellipsis,
        height: defaultTextHeight,
      ),
    ),
    this.opacity = 0.5,
    this.tipsPadding = defaultTipsPadding,
    this.precision = 4,
  }) : super(key: volumeIndicatorKey, paintMode: PaintMode.alone);

  /// 量柱区高度占主区(去掉上下 [padding])的比例, 绘制时夹在 0 ~ 1; 主区尺寸变化时随之缩放。
  ///
  /// 只在主区生效; 放在副区时按 [height] 绘制。
  final double heightRatio;

  /// tips 的标签、样式与精度; 未设置颜色时取主题的刻度文本色。
  final TipsConfig tips;

  /// 量柱的不透明度, 替换涨跌色自带的 alpha。
  final double opacity;

  final EdgeInsets tipsPadding;

  /// 成交量精度, [tips] 未设置精度时使用。
  final int precision;

  @override
  VolumePaintObject createPaintObject() => VolumePaintObject();

  factory VolumeIndicator.fromJson(Map<String, dynamic> json) => _$VolumeIndicatorFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$VolumeIndicatorToJson(this);
}

class VolumePaintObject<T extends VolumeIndicator> extends DirectPaintObject<T>
    with PaintTipsMixin, PaintVolumeBarsMixin<T> {
  // ─── 配置 ───────────────────────────────────────────

  /// 主区内按 [VolumeIndicator.heightRatio] 取主区高度的比例; [PaintMode.alone] 的 chartRect 以它为高、贴底排布。
  @override
  double get height {
    if (!drawInMain) return super.height;
    return (drawableRect.height - padding.vertical) * indicator.heightRatio.clamp(0.0, 1.0);
  }

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    final list = klineData.list;
    MinMax? minmax;
    for (int i = start; i < end; i++) {
      minmax = minmax.include(list[i].vol);
    }
    return minmax?..minToZero();
  }

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    paintVolumeBars(canvas, start: start, end: end, alpha: indicator.opacity.alpha);
  }

  /// 常态显示最新一根的成交量, 十字线时显示命中的那根。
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
    return paintTipsText(
      canvas,
      (vol, textColor),
      build: () => TextSpan(
        text: formatAmount(
          vol.d,
          precision: indicator.tips.getP(indicator.precision),
          roundMode: RoundMode.truncate,
          prefix: indicator.tips.label,
        ),
        style: indicator.tips.style.ensure(textColor),
      ),
      tipsRect: tipsRect ?? drawableRect,
      padding: indicator.tipsPadding,
    );
  }
}
