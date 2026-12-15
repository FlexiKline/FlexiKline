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

import 'package:flutter/painting.dart';

import '../../constant.dart';
import '../../framework/export.dart';
import '../cross_config/cross_config.dart';
import '../draw_config/draw_config.dart';
import '../gesture_config/gesture_config.dart';
import '../grid_config/grid_config.dart';
import '../setting_config/setting_config.dart';

part 'flexi_kline_config.g.dart';

@FlexiSerializable
class FlexiKlineConfig {
  FlexiKlineConfig({
    required this.grid,
    required this.setting,
    required this.gesture,
    required this.cross,
    required this.draw,
    required this.mainIndicator,
    this.sub = const <IIndicatorKey>{},
  });

  GridConfig grid;
  SettingConfig setting;
  GestureConfig gesture;
  CrossConfig cross;
  DrawConfig draw;
  MainPaintObjectIndicator mainIndicator;
  Set<IIndicatorKey> sub;

  /// 默认配置工厂方法。
  ///
  /// 在无缓存配置时作为兜底方案，替代已移除的
  /// `IConfiguration.generateFlexiKlineConfig`。
  factory FlexiKlineConfig.defaultConfig() {
    return FlexiKlineConfig(
      grid: const GridConfig(),
      setting: const SettingConfig(),
      gesture: GestureConfig(),
      cross: const CrossConfig(),
      draw: const DrawConfig(),
      mainIndicator: MainPaintObjectIndicator(
        size: const Size(0, defaultMainIndicatorHeight),
        padding: defaultMainIndicatorPadding,
      ),
    );
  }

  /// 简化图表的配置: 只有主区蜡烛与时间轴, 可左右平移。
  ///
  /// 默认关闭加载更多、X 轴缩放、Y 轴缩放、十字线(含长按)、Y 轴刻度、边框与键盘操作;
  /// 场景可能需要的开关由参数打开。蜡烛与时间轴的配置不在此列, 由宿主经 `CandleIndicator` 与
  /// `TimeIndicator` 自行给出。
  factory FlexiKlineConfig.simple({
    double mainHeight = defaultMainIndicatorHeight,
    EdgeInsets mainPadding = defaultMainIndicatorPadding,
    double candleWidth = 7,
    double latestCandleInitOffset = 80,
    bool autoLoadMoreData = false,
    bool enableScale = false,
    bool enableZoom = false,
    bool enableCross = false,
    bool showYAxisTick = false,
  }) {
    return FlexiKlineConfig(
      grid: const GridConfig(
        horizontal: GridBorder(show: false),
        vertical: GridBorder(show: false),
      ),
      setting: SettingConfig(
        candleWidth: candleWidth,
        latestCandleInitOffset: latestCandleInitOffset,
        autoLoadMoreData: autoLoadMoreData,
        showYAxisTick: showYAxisTick,
      ),
      gesture: GestureConfig(
        enableLongPress: enableCross,
        enableScale: enableScale,
        enableZoom: enableZoom,
        supportKeyboardShortcuts: false,
      ),
      cross: CrossConfig(enable: enableCross),
      draw: const DrawConfig(),
      mainIndicator: MainPaintObjectIndicator(
        size: Size(0, mainHeight),
        padding: mainPadding,
      ),
    );
  }

  factory FlexiKlineConfig.fromJson(Map<String, dynamic> json) => _$FlexiKlineConfigFromJson(json);

  Map<String, dynamic> toJson() {
    return _$FlexiKlineConfigToJson(this);
  }
}
