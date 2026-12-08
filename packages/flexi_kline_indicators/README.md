# flexi_kline_indicators

English | [简体中文](https://github.com/FlexiKline/FlexiKline/blob/main/packages/flexi_kline_indicators/README_zh.md)

Technical indicators for [flexi_kline](https://pub.dev/packages/flexi_kline). Computed indicators calculate incrementally into the candle slots, so a new tick only recalculates the tail.

## Compatibility

| flexi_kline_indicators | flexi_kline | Flutter |
| ---------------------- | ----------- | ------- |
| 2.9.0                  | ^2.9.0      | >=3.41.0 |

> During v2, major.minor matches the minimum required `flexi_kline` major.minor; fixes and features of this package only bump patch. After v2 stabilizes only major is aligned.

## Installation

```yaml
dependencies:
  flexi_kline_indicators: ^2.9.0
```

## Quick start

Declare the indicators on the widget, then activate them with `controller.showMainIndicator(key)` (`showSubIndicator` for the sub pane) or list their keys in the saved main pane config. A runnable minimal app is in [example/main.dart](example/main.dart).

```dart
FlexiKlineWidget(
  controller: controller,
  candle: candle,
  time: time,
  mainIndicators: [VolumeIndicator(), MAIndicator()],
);
controller.showMainIndicator(volumeIndicatorKey);
```

Every indicator has `copyWith`, `toJson` and `fromJson`. Changing a calculation parameter recomputes the indicator; changing only colors, line widths or tips repaints.

## Indicators

| Pane | Indicator | Key |
| ---- | --------- | --- |
| Main | `VolumeIndicator`: volume bars under the candles, `heightRatio` of the main pane | `volumeIndicatorKey` |
| Main | `MAIndicator`: moving averages of the close | `maIndicatorKey` |
| Sub | `VolMaIndicator`: volume bars and their moving averages | `volMaIndicatorKey` |
| Sub | `MACDIndicator`: DIF, DEA and the histogram | `macdIndicatorKey` |

## License

[Apache License 2.0](./LICENSE)
