# flexi_kline_indicators

[English](https://github.com/FlexiKline/FlexiKline/blob/main/packages/flexi_kline_indicators/README.md) | 简体中文

[flexi_kline](https://pub.dev/packages/flexi_kline) 的技术指标包。计算型指标把结果增量写入蜡烛槽位，新行情只重算尾段。

## 兼容性

| flexi_kline_indicators | flexi_kline | Flutter |
| ---------------------- | ----------- | ------- |
| 2.9.0                  | ^2.9.0      | >=3.41.0 |

> v2 期间 major.minor 与所需 `flexi_kline` 的最低 major.minor 一致；本包自身的修复与功能只升 patch。v2 稳定后只对齐 major。

## 安装

```yaml
dependencies:
  flexi_kline_indicators: ^2.9.0
```

## 快速上手

在 Widget 上声明指标，再用 `controller.showMainIndicator(key)`（副区用 `showSubIndicator`）激活，或把 key 写进保存的主区配置。可运行的最小示例见 [example/main.dart](example/main.dart)。

```dart
FlexiKlineWidget(
  controller: controller,
  candle: candle,
  time: time,
  mainIndicators: [VolumeIndicator(), MAIndicator()],
);
controller.showMainIndicator(volumeIndicatorKey);
```

每个指标都有 `copyWith`、`toJson` 与 `fromJson`。改计算参数会重算；只改颜色、线宽或 tips 只重绘。

## 指标

| 区域 | 指标 | Key |
| ---- | ---- | --- |
| 主区 | `VolumeIndicator`：叠在蜡烛下方的成交量柱，高度为主区的 `heightRatio` | `volumeIndicatorKey` |
| 主区 | `MAIndicator`：收盘价移动平均线 | `maIndicatorKey` |
| 副区 | `VolMaIndicator`：成交量柱与成交量均线 | `volMaIndicatorKey` |
| 副区 | `MACDIndicator`：DIF、DEA 与柱 | `macdIndicatorKey` |

## License

[Apache License 2.0](./LICENSE)
