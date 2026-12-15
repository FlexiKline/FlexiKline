# flexi_kline_indicators

[![pub](https://img.shields.io/pub/v/flexi_kline_indicators.svg)](https://pub.dev/packages/flexi_kline_indicators)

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

Sub-pane indicators go in `subIndicators` and are activated with `controller.showSubIndicator(key)`:

```dart
FlexiKlineWidget(
  controller: controller,
  candle: candle,
  time: time,
  mainIndicators: [VolumeIndicator(), MAIndicator()],
  subIndicators: [MACDIndicator(), VolMaIndicator()],
);
controller.showSubIndicator(macdIndicatorKey);
```

## Indicators

| Pane | Indicator | Key | Draws | Default parameters |
| ---- | --------- | --- | ----- | ------------------ |
| Main | `VolumeIndicator` | `volumeIndicatorKey` | Volume bars under the candles in the up/down colors, with their own range from zero | `heightRatio` 0.2, `opacity` 0.5 |
| Main | `MAIndicator` | `maIndicatorKey` | Moving averages of the close | periods 5, 10, 30, 60 |
| Sub | `VolMaIndicator` | `volMaIndicatorKey` | Volume bars and their moving averages | periods 5, 10 |
| Sub | `MACDIndicator` | `macdIndicatorKey` | DIF, DEA and the histogram | `MACDParam(s: 12, l: 26, m: 9)` |

`VolumeIndicator` reads each candle's volume directly: it takes no calculation slot, does not join the price range, and draws no Y-axis ticks or crosshair label. Placed in the sub pane it is drawn at `height` instead of `heightRatio`.

## Customization

Indicators are plain configuration objects. Build one with the values you change, or take a copy with `copyWith`; the same object round-trips through `toJson` and `fromJson`.

```dart
MAIndicator(
  calcParam: const [
    PeriodParam(period: 7, color: Color(0xFFDD93E2)),
    PeriodParam(period: 25, color: Color(0xFFFCA744), lineWidth: 2),
  ],
);

MACDIndicator(
  calcParam: const MACDParam(s: 8, l: 21, m: 5),
  hollowWhenRising: false,
  barWidthRatio: 0.6,
);
```

Main fields per indicator:

| Indicator | Calculation | Painting |
| --------- | ----------- | -------- |
| `VolumeIndicator` | none | `heightRatio`, `opacity`, `tips`, `precision`, `tipsPadding` |
| `MAIndicator` | `calcParam` (a list of `PeriodParam`) | `lineWidth`, `precision`, `tipsStyle`, `tipsPadding` |
| `VolMaIndicator` | `calcParam` (a list of `PeriodParam`) | `volColor`, `volOpacity`, `lineOpacity`, `lineWidth`, `ticksCount`, `precision`, `volLabel`, `tipsStyle`, `tipsPadding` |
| `MACDIndicator` | `calcParam` (`MACDParam`: `s`, `l`, `m`) | `difTips`, `deaTips`, `macdTips`, `showLabel`, `macdLabel`, `hollowWhenRising`, `barWidthRatio`, `lineWidth`, `tickCount`, `tipsPadding` |

`PeriodParam` is one line of a multi-period indicator: `period` is the window in candles, `color`, `label` and `lineWidth` only affect painting.

> `MAIndicator.precision` falls back to the precision of the current kline data when it is `null`. `VolMaIndicator.volColor` falls back to the theme's `ticksTextColor`.
> `MACDIndicator.macdTips`, `difTips` and `deaTips` also switch the histogram and the lines on and off (`isShow`); this does not recompute.
> `barWidthRatio` is clamped to 0.2 ~ 1. The outline of a hollow bar keeps a fixed width, so at small ratios (below about 0.4) a hollow bar turns into a thin line.

## Calculation

Computed indicators (MA, VOLMA, MACD) write their results into the candle slots and calculate incrementally: a new tick only recalculates the tail. Changing the `period` list, or the `MACDParam`, recomputes the whole series; changing only colors, labels, line widths or tips repaints without recomputing. A `PeriodParam` list is compared by its ordered periods, so rebuilding the same list from JSON does not trigger a recompute.

MACD seeds the EMAs with the first close, as TradingView and Tongdaxin do, so every candle has a value from the oldest one on.

## AI skills

This package ships [Agent Skills](https://dart.dev/ai/package-skills) for AI coding assistants: `flexi-kline-indicators-guide` (the built-in indicators and their parameters). Add the package as a direct dependency, then install them into your project:

```bash
dart run skills@ get
```

## License

[Apache License 2.0](./LICENSE)
