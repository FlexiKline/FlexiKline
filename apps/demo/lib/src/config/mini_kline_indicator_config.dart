import 'package:flexi_kline/flexi_kline.dart';

import '../data/models/kline_interval.dart';
import 'app_kline_storage.dart';

/// 小 K 线的指标: 纯蜡烛加时间轴, 没有主区与副区指标。
class MiniKlineIndicatorConfig extends BaseIndicatorConfig with AppKlineStorageMixin {
  MiniKlineIndicatorConfig({this.hideTime = false});

  /// 是否隐藏时间轴: 为 true 时时间轴高度置 0, 框架不绘制高度为 0 的区域。
  final bool hideTime;

  @override
  String cacheKey(String key) => 'mini_kline_indicator_v1-$key';

  @override
  final CandleIndicator candle = CandleIndicator(
    // 无网格线; 刻度位置仍由框架产出, Y 轴刻度已在配置里关闭。
    horizontalGrid: const GridAxisConfig(),
    verticalGrid: const GridAxisConfig(),
    showCountdown: false,
    showDateMark: false,
    intervalChartTypes: {KlineInterval.line.key: FlexiChartType.lineNormal},
  );

  @override
  late final TimeIndicator time = TimeIndicator(
    position: DrawPosition.bottom,
    height: hideTime ? 0 : defaultTimeIndicatorHeight,
  );

  @override
  List<Indicator> get mainIndicators => const [];

  @override
  List<Indicator> get subIndicators => const [];
}
