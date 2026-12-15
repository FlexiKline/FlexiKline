import 'package:flexi_kline/flexi_kline.dart';

import 'app_kline_storage.dart';
import 'app_kline_theme.dart';

/// 小 K 线的框架配置: 取 [FlexiKlineConfig.simple], 只保留左右平移; 配置不落盘。
class MiniKlineConfig with AppKlineStorageMixin, FlexiKlineConfigurationMixin {
  MiniKlineConfig({required this.mainHeight});

  /// 主区高度, 即小 K 线的固定高度(不含时间轴)。
  final double mainHeight;

  @override
  IFlexiKlineTheme get theme => appKlineTheme;

  /// 与 `AppKlineConfig` 的存储键分开, 不会读到 K 线页的配置与画线。
  @override
  String cacheKey(String key) => 'mini_kline_config_v1-$key';

  @override
  FlexiKlineConfig generateFlexiKlineConfig([FlexiKlineConfig? origin]) {
    return FlexiKlineConfig.simple(mainHeight: mainHeight);
  }

  @override
  void saveFlexiKlineConfig(FlexiKlineConfig config) {}
}
