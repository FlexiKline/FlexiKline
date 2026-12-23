## 2.9.1
* Show `--` on the VOLMA Y-axis ticks for non-finite values instead of throwing; require `flexi_formatter` `^2.1.0`.

## 2.9.0

First release to pub.dev, built in the FlexiKline monorepo; the version is aligned with `flexi_kline` 2.9.0.

* Add `PeriodParam` and `PeriodListRecompute` for indicators that take a list of periods: changing only colors, labels or line widths repaints without recomputing.
* Add the main-pane `VolumeIndicator`: volume bars under the candles with their own range from zero, sized by `heightRatio` of the main pane (default 0.2).
* Add the main-pane `MAIndicator` with periods 5, 10, 30 and 60.
* Add the sub-pane `VolMaIndicator`: volume bars with moving averages of the volume (periods 5 and 10).
* Add the sub-pane `MACDIndicator` (12, 26, 9), seeded with the first close as in TradingView, with hollow bars when the histogram rises.
* Add the `flexi-kline-indicators-guide` skill under `skills/`, installed in an app with `dart run skills@ get`.
