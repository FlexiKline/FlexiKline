import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/material.dart';

import '../../../config/app_kline_logger.dart';
import '../../../config/mini_kline_config.dart';
import '../../../config/mini_kline_indicator_config.dart';
import '../../../data/models/kline_interval.dart';
import '../../shared/kline/kline_data_center_mixin.dart';
import '../../shared/kline/kline_state_base.dart';
import '../../shared/widgets/kline_interval_bar.dart';

/// 小 K 线第一区: 周期栏加固定高度的蜡烛图, 周期与数据沿用 K 线页。
class MiniCandleKlineSection extends StatefulWidget {
  const MiniCandleKlineSection({
    super.key,
    this.symbol = 'BTCUSDT',
    this.label = 'BTC-USDT',
    this.precision = 2,
    this.limit = 500,
    this.mainHeight = 160,
  });

  final String symbol;
  final String label;
  final int precision;
  final int limit;

  /// 蜡烛主区高度, 整个区域的高度固定。
  final double mainHeight;

  @override
  State<MiniCandleKlineSection> createState() => _MiniCandleKlineSectionState();
}

class _MiniCandleKlineSectionState extends KlineStateBase<MiniCandleKlineSection>
    with KlineDataCenterMixin<MiniCandleKlineSection>, AppKlineLoggerMixin {
  late final MiniKlineIndicatorConfig _indicatorConfig;
  late final MiniKlineConfig _klineConfig;

  @override
  String get logTag => 'MiniCandleKline';

  @override
  KlineInterval get initialInterval => KlineInterval.initial;

  @override
  BaseIndicatorConfig get indicatorConfig => _indicatorConfig;

  @override
  IConfiguration get klineConfig => _klineConfig;

  @override
  KlineSpec createKlineSpec([KlineSpec? last]) {
    return KlineSpec(
      symbol: widget.symbol,
      interval: last?.interval ?? currentInterval,
      precision: widget.precision,
      limit: widget.limit,
      label: widget.label,
    );
  }

  @override
  void initState() {
    // 先于 super.initState: 基类创建 controller 时读取这些字段。
    _indicatorConfig = MiniKlineIndicatorConfig(hideTime: true);
    _klineConfig = MiniKlineConfig(mainHeight: widget.mainHeight);
    super.initState();
  }

  @override
  void dispose() {
    _indicatorConfig.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KlineIntervalBar(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          selected: interval,
          onSelected: selectInterval,
        ),
        buildFlexiKlineWidget(key: const ValueKey('MiniCandleKline')),
      ],
    );
  }
}
