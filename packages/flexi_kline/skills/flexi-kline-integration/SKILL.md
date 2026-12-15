---
name: flexi-kline-integration
description: Use when adding a flexi_kline chart to a Flutter app, implementing the configuration, creating a FlexiKlineController, building a FlexiKlineWidget, feeding candle data, saving the configuration, or writing a custom indicator.
metadata:
  install-from: package
---

# flexi_kline integration

## Guidelines

- Implement `IConfiguration` (mix in `FlexiKlineConfigurationMixin` for the defaults) and `IIndicatorConfig`. One configuration can be shared by portrait, landscape or several charts on a page.
- Create one `FlexiKlineController` per chart and `dispose()` it with the owning State.
- `FlexiKlineWidget` requires `candle` and `time`; `mainIndicators` and `subIndicators` are optional.
- Candles must be in strictly ascending time order (oldest first). The framework does not sort and asserts the order in debug builds. `list.first` is the oldest candle and `list.last` the latest.
- Each data entry has one job:
  - `replaceKlineData`: first load or full refresh.
  - `updateLatestKlineData`: the latest end only, for WebSocket updates.
  - `prependHistoryKlineData`: older history inserted at the head.
- Call `switchKlineData(spec)` first. Updates whose `spec` does not match the current data are ignored.
- The framework never persists the configuration on its own. Call `controller.storeFlexiKlineConfig()` before the page is destroyed or when the user saves; when several controllers share one configuration, only its owner saves.
- Call `controller.onThemeChanged()` after the theme changes. When a style source outside the configuration changes (such as `DrawToolsConfig.configure`), call `controller.resetPaintResources()`.
- Candle styles live on `CandleIndicator`: `chartType`, `wickWidth` (wicks of solid and hollow candles; hollow borders and OHLC are fixed at width 1); the line chart uses `line` (`LineConfig`, `smoothness` above 0 draws a smooth curve) and `lineFill`, `longFill`, `shortFill`.
- The latest price countdown is controlled by `CandleIndicator.showCountdown` and reads `PaintContext.now()`; pass `FlexiKlineController(clock: ...)` to use server time.
- The cross tooltip keeps clear of the Y-axis ticks by default (`TooltipConfig.avoidYAxisTicks`); do not enlarge `margin` by the tick width yourself.
- An app interval implementing `ITimeInterval` (usually an enum) must provide a stable `key`, preferably the enum `name`; the key is written into the saved configuration.
- Drawings are persisted by the framework; they need no `storeFlexiKlineConfig()` call.
- Any 2.x release may contain breaking changes; use `flexi-kline-migration` before upgrading.

## Examples

```dart
final controller = FlexiKlineController(
  configuration: MyConfiguration(),
  logger: LoggerImpl(tag: 'FlexiKline', debug: kDebugMode),
);

FlexiKlineWidget(
  controller: controller,
  candle: myIndicatorConfig.candle,
  time: myIndicatorConfig.time,
  mainIndicators: myIndicatorConfig.mainIndicators,
  subIndicators: myIndicatorConfig.subIndicators,
);

final spec = KlineSpec(
  symbol: 'BTC-USDT',
  interval: const FlexiTimeInterval(1, TimeUnit.day),
);
controller.switchKlineData(spec);
controller.replaceKlineData(spec, candles); // ascending
controller.updateLatestKlineData(spec, latest);
controller.prependHistoryKlineData(spec, older);
```

## Custom indicators

An indicator has two layers: the declarative `Indicator` holds the serializable configuration; the runtime `PaintObject` is created by `createPaintObject()` when the indicator activates.

| Kind | Indicator base | Use for |
| ---- | -------------- | ------- |
| Direct | `DirectIndicator` | Painting straight from the candles; takes no calculation slot |
| Computed | `ComputedIndicator` | Precomputed values; implement `createCalculator` |
| External | `ExternalIndicator` | Driven by app data or user actions |

- Register resources reused across frames with `own()` in the `PaintObject` (`LabelPainter`, `LinePainter`, `PointBuffer`); the framework resets and disposes them. A `PaintObject` owns its `Paint`s; read the up/down colors from `longColor` and `shortColor`.
- `paint` draws only the `[start, end)` range it is given; do not read `klineData.start` or `klineData.end`.
- An `IndicatorCalculator` holds no data-dependent state. Recursive results live in each candle's slot; incremental runs continue from `range.start - 1`.
- Before writing painting code, check the `flexi_painting` painters (`LabelPainter`, `LinePainter` and others, re-exported by `flexi_kline.dart`); do not create your own `TextPainter`. For its skill `flexi-painting-guide`, add `flexi_painting` as a direct dependency and run `dart run skills@ get`.
- VOL, MA, MACD and other common indicators are in the `flexi_kline_indicators` package; check it first.
- To change only how the candles or the time axis look, extend `CandlePaintObject` / `TimePaintObject` and override the `@protected` `createXxxPainter` factories, style methods or paint entries instead of rewriting `paint`.
