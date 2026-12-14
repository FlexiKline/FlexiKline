---
name: flexi-kline-indicators-guide
description: Use when adding built-in indicators such as volume (VOL), MA, VOLMA or MACD to a flexi_kline chart, or changing their parameters, colors and styles.
metadata:
  install-from: package
---

# flexi_kline_indicators guide

## Guidelines

- Set up the chart with `flexi-kline-integration` first; this package only provides indicators.
- Declare indicators on `FlexiKlineWidget`, then activate them with `controller.showMainIndicator(key)` or `showSubIndicator(key)`, or list their keys in the saved main pane configuration.
- Main pane indicators go in `mainIndicators`, sub pane indicators in `subIndicators`.
- Indicators are plain configuration objects: change values through constructor parameters or `copyWith`; they round-trip through `toJson` and `fromJson`.
- Changing `calcParam` (a period list, `MACDParam`) recomputes everything; for multi-period indicators, changing only the color, `label` or `lineWidth` of a `PeriodParam` repaints without recomputing.
- Indicator keys (such as `maIndicatorKey`) are written into the saved configuration. If the project already has a custom indicator with the same key, do not declare both.
- This package's major.minor matches the required `flexi_kline`; write the constraint like `^2.9.0`.

## Indicators

| Pane | Indicator | Key | Draws |
| ---- | --------- | --- | ----- |
| Main | `VolumeIndicator` | `volumeIndicatorKey` | Volume bars under the candles, with their own range from zero |
| Main | `MAIndicator` | `maIndicatorKey` | Moving averages of the close |
| Sub | `VolMaIndicator` | `volMaIndicatorKey` | Volume bars and their moving averages |
| Sub | `MACDIndicator` | `macdIndicatorKey` | DIF, DEA and the histogram |

`VolumeIndicator` reads each candle's volume directly: it takes no calculation slot, does not join the price range and draws no Y-axis ticks.

## Examples

```dart
FlexiKlineWidget(
  controller: controller,
  candle: candle,
  time: time,
  mainIndicators: [
    VolumeIndicator(),
    MAIndicator(
      calcParam: const [
        PeriodParam(period: 7, color: Color(0xFFDD93E2)),
        PeriodParam(period: 25, color: Color(0xFFFCA744), lineWidth: 2),
      ],
    ),
  ],
  subIndicators: [
    MACDIndicator(calcParam: const MACDParam(s: 12, l: 26, m: 9)),
    VolMaIndicator(),
  ],
);
controller.showMainIndicator(volumeIndicatorKey);
controller.showSubIndicator(macdIndicatorKey);
```
