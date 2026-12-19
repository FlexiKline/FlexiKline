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

import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:flutter/painting.dart';

import '../../framework/serializers.dart';
import '../reveal_config/reveal_config.dart';

part 'setting_config.g.dart';

@CopyWith()
@FlexiSerializable
class SettingConfig {
  const SettingConfig({
    ///  如果不指定默认为设置为20*20的逻辑像素区域.
    this.mainMinSize = const Size(120, 80),
    this.subMinHeight = 30,

    /// 蜡烛图绘制配置
    this.minPaintBlankRate = 0.5,
    this.alwaysCalculateScreenOfCandlesIfEnough = false,
    this.candleMinWidth = 1,
    this.candleMaxWidth = 40,
    this.candleWidth = 7,
    this.candleFixedSpacing = 1,
    this.candleSpacingParts = 7,
    this.latestCandleInitOffset = 80,

    /// overlay 是否允许绘制在主图 rect 之外
    this.allowOverlayOutsideMainRect = true,

    /// 是否展示Y轴刻度.
    this.showYAxisTick = true,

    /// 是否自动加载更多数据
    this.autoLoadMoreData = true,
    this.expandRatiosOfSameMinmax = const [0.1, 0.05],
    this.mainMinMaxPaddingRatio = 0,
    this.yAxisSmoothTime = 50,

    /// Y 轴缩放可达跨度倍率
    this.minZoomSpanRatio = 0.05,
    this.maxZoomSpanRatio = 20,
    this.reveal = const RevealConfig(),
  });

  // 主区指标图的最小大小限制
  final Size mainMinSize;
  // 副区指标图的最小高度
  final double subMinHeight;

  /// 蜡烛数量不足一屏时, 向右移到末尾后左侧最少留白占可绘制宽度的比例。
  final double minPaintBlankRate;

  /// 如果足够总是计算一屏的蜡烛.
  /// 当滑动或初始化时会存在(minPaintBlankRate)的空白, 此时, 计算按一屏的蜡烛数量向后计算.
  final bool alwaysCalculateScreenOfCandlesIfEnough;

  /// 蜡烛配置
  /// 最小蜡烛宽度, 小于 1 会被夹到 1(否则蜡烛宽度可精确归零, 蜡烛数量的推算不再收敛)
  final double candleMinWidth;

  /// 最大蜡烛宽度, 小于 [candleMinWidth] 时取后者
  final double candleMaxWidth;

  /// 单根蜡烛柱的宽度
  final double candleWidth;

  /// 蜡烛间的固定间距
  final double? candleFixedSpacing;

  /// 蜡烛间的间距按蜡烛宽度平分 [candleSpacingParts] 份
  final int candleSpacingParts;

  /// 最新一根蜡烛初始时距 mainRect 右缘的留白
  final double latestCandleInitOffset;

  /// overlay 是否允许绘制在主图 rect 之外
  final bool allowOverlayOutsideMainRect;

  /// 是否展示Y轴刻度.
  final bool showYAxisTick;

  /// 是否自动加载更多数据
  final bool autoLoadMoreData;

  /// 当前绘制区域内如果行情无波动时, 用于增加的绘制区域宽度.
  /// 取值范围: >=0;
  /// first: 最高价增加(1+first)倍.
  /// second: 最低价减少(1-second)倍.
  /// 如果为0或null, 则不增加最高价或最低价
  final List<double> expandRatiosOfSameMinmax;

  /// 主区可见价格区间上下各扩出的比例, 以合并后的价差为基数。
  ///
  /// 0.05 即最高价上方、最低价下方各留 5% 的价差, 每边约占主区高度的 4.5%; 0 不扩。
  /// 留白随价差等比缩放, Y 轴跟随区间时的滞后先落在这段留白里, 不会立刻越出主区。
  final double mainMinMaxPaddingRatio;

  /// 自动适配的 Y 轴区间追随可见数据的时间常数(ms), 0 表示每帧直接取真实区间。
  ///
  /// 每帧走剩余距离的 `1 - exp(-dt / yAxisSmoothTime)`, 与刷新率无关; 平移、惯性、双指缩放、
  /// 手指静止与实时行情都按同一条曲线收敛, 差距不足半个像素时对齐。
  final int yAxisSmoothTime;

  /// Y 轴缩放能把可见价格跨度压到的下限, 单位是「用户接管 Y 轴那一刻的自动跨度」的倍数。
  /// 取值 (0, 1], 默认 0.05 即最多把内容放大 20 倍。触摸与非触摸共用同一个界。
  ///
  /// 与 `GestureConfig.maxZoomPerGesture` 是两件事: 后者是单轮手势的上界, 抬手重抓即重新
  /// 计量; 本字段是全局可达范围, 分几轮都不会越过。
  ///
  /// 与 [maxZoomSpanRatio] 不取倒数对: 放大方向有纵向平移做补偿, 用户能移到想看的价格切片,
  /// 压到很小仍是有效视图; 缩小方向没有补偿, 跨度一大数据就成一条发丝。
  final double minZoomSpanRatio;

  /// Y 轴缩放能把可见价格跨度放到的上限, 单位同 [minZoomSpanRatio]。
  /// 取值 [1, ∞), 默认 20 即最多把内容缩小 20 倍。
  final double maxZoomSpanRatio;

  /// 数据显示时的展开动画, 见 [RevealConfig]。
  final RevealConfig reveal;

  bool get isFixedCandleSpacing {
    return candleFixedSpacing != null && candleFixedSpacing! > candleMinWidth;
  }

  factory SettingConfig.fromJson(Map<String, dynamic> json) => _$SettingConfigFromJson(json);

  Map<String, dynamic> toJson() => _$SettingConfigToJson(this);
}
