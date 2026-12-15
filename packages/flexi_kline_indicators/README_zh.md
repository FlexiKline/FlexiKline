# flexi_kline_indicators

[![pub](https://img.shields.io/pub/v/flexi_kline_indicators.svg)](https://pub.dev/packages/flexi_kline_indicators)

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

副区指标放进 `subIndicators`，用 `controller.showSubIndicator(key)` 激活：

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

## 指标

| 区域 | 指标 | Key | 绘制内容 | 默认参数 |
| ---- | ---- | --- | -------- | -------- |
| 主区 | `VolumeIndicator` | `volumeIndicatorKey` | 叠在蜡烛下方、按涨跌色绘制的成交量柱，使用自己从 0 起的纵向区间 | `heightRatio` 0.2，`opacity` 0.5 |
| 主区 | `MAIndicator` | `maIndicatorKey` | 收盘价移动平均线 | 周期 5、10、30、60 |
| 副区 | `VolMaIndicator` | `volMaIndicatorKey` | 成交量柱与成交量均线 | 周期 5、10 |
| 副区 | `MACDIndicator` | `macdIndicatorKey` | DIF、DEA 与柱 | `MACDParam(s: 12, l: 26, m: 9)` |

`VolumeIndicator` 直接读取每根蜡烛的成交量：不占计算槽位，不并入价格区间，也不画 Y 轴刻度和十字线标签。放在副区时按 `height` 绘制，不使用 `heightRatio`。

## 自定义

指标是普通的配置对象。构造时只传要改的值，或用 `copyWith` 取副本；同一个对象可经 `toJson` 与 `fromJson` 往返。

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

各指标的主要字段：

| 指标 | 计算参数 | 绘制参数 |
| ---- | -------- | -------- |
| `VolumeIndicator` | 无 | `heightRatio`、`opacity`、`tips`、`precision`、`tipsPadding` |
| `MAIndicator` | `calcParam`（`PeriodParam` 列表） | `lineWidth`、`precision`、`tipsStyle`、`tipsPadding` |
| `VolMaIndicator` | `calcParam`（`PeriodParam` 列表） | `volColor`、`volOpacity`、`lineOpacity`、`lineWidth`、`ticksCount`、`precision`、`volLabel`、`tipsStyle`、`tipsPadding` |
| `MACDIndicator` | `calcParam`（`MACDParam`：`s`、`l`、`m`） | `difTips`、`deaTips`、`macdTips`、`showLabel`、`macdLabel`、`hollowWhenRising`、`barWidthRatio`、`lineWidth`、`tickCount`、`tipsPadding` |

`PeriodParam` 是多周期指标里的一条线：`period` 是窗口长度（K 线根数），`color`、`label`、`lineWidth` 只影响绘制。

> `MAIndicator.precision` 为 `null` 时取当前 K 线数据的精度；`VolMaIndicator.volColor` 为空时取主题的 `ticksTextColor`。
> `MACDIndicator` 的 `macdTips`、`difTips`、`deaTips` 同时控制对应的柱、线和文字是否显示（`isShow`），不触发重算。
> `barWidthRatio` 夹在 0.2 ~ 1。空心柱的描边宽度固定，比例过小（约低于 0.4）时空心柱会退化成细线。

## 计算

计算型指标（MA、VOLMA、MACD）把结果写进蜡烛槽位并增量计算：新行情只重算尾段。改 `period` 列表或 `MACDParam` 会整段重算；只改颜色、标签、线宽或 tips 只重绘。`PeriodParam` 列表按有序的周期序列比较，所以每次从 JSON 重建出相同的列表不会触发重算。

MACD 以第一根收盘价作为 EMA 的起始值（与 TradingView、通达信一致），从最旧一根起每根都有值。

## AI skills

本包随发布附带供 AI 编程助手使用的 [Agent Skills](https://dart.dev/ai/package-skills)：`flexi-kline-indicators-guide`（内置指标及其参数）。把本包加为直接依赖后，在项目里安装：

```bash
dart run skills@ get
```

## License

[Apache License 2.0](./LICENSE)
