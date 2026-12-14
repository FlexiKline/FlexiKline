# FlexiKline [![pub package](https://img.shields.io/pub/v/flexi_kline.svg)](https://pub.dev/packages/flexi_kline)

[English](README.md) | 简体中文

FlexiKline 是面向股票、数字货币行情的 Flutter K 线图表框架。指标、绘制工具、样式和手势都是可替换的扩展点，业务侧按需组合。

## Demo

[在线体验](https://flexikline.github.io)

![K 线页面](https://raw.githubusercontent.com/FlexiKline/FlexiKline.github.io/main/media/kline.png)

![K 线页面录屏](https://raw.githubusercontent.com/FlexiKline/FlexiKline.github.io/main/media/kline.gif)

## 性能

真机 benchmark 结果：[docs/benchmark](https://github.com/FlexiKline/FlexiKline/blob/main/docs/benchmark/README.md)。

## 版本要求

- **Flutter SDK**: >= 3.41.0
- **Dart SDK**: >= 3.11.0

> 从 v2.8.0 起，本包不再 import Flutter 的 `material.dart` 和 `cupertino.dart`。无论应用使用 Material、`material_ui`，还是都不用，都可以直接接入。已在 Flutter 3.41.0（最低支持版本）和 3.50.0 上测试通过；3.50.0 中这两个框架库已标为废弃。

## 版本说明

2.x 是重构阶段，任何 2.x 版本（包括补丁版本）都可能包含破坏性变更，均在 [CHANGELOG](CHANGELOG.md) 中标为 `(Breaking Changes)`。建议固定使用已验证过的版本（如 `flexi_kline: 2.9.0`），升级前先阅读 CHANGELOG。API 计划在 3.0.0 稳定，之后按语义化版本发布。

## 特性

- **指标框架**：直绘、预计算、外部数据三类指标；计算与绘制解耦，可单独测试；指标支持动画。
- **绘制工具框架**：实现 `DrawObject` 定义图形与命中判定；[flexi_kline_draw_tools](https://pub.dev/packages/flexi_kline_draw_tools) 内置 19 种工具。
- **一切可配置**：样式、参数、指标、绘制整体序列化，写入时机由业务侧决定。
- **主副区布局**：全屏 / 横屏切换，图表宽高可动态调整。
- **手势**：支持触摸、鼠标、触控板与键盘；惯性平移、双指或滚轮缩放、十字线、价格轴缩放、副区高度调整；参数可调，可嵌入滚动容器。
- **多平台**：Android、iOS、Web、macOS、Windows、Linux。

## 安装

在 `pubspec.yaml` 中添加依赖：

```yaml
dependencies:
  flexi_kline: ^2.9.0
```

然后运行：

```bash
flutter pub get
```

## 快速上手

可运行的最小示例见 [example/main.dart](example/main.dart)。

### 1. 实现配置接口

`IConfiguration` 提供主题、`FlexiKlineConfig` 的读写和绘制工具注册。推荐混入 [FlexiKlineConfigurationMixin](https://github.com/FlexiKline/FlexiKline/blob/main/packages/flexi_kline/lib/src/config/default_config.dart) 获取默认配置。

```dart
abstract interface class IConfiguration implements IStorage {
  IFlexiKlineTheme get theme;
  FlexiKlineConfig getFlexiKlineConfig();
  void saveFlexiKlineConfig(FlexiKlineConfig config);
  Map<IDrawType, DrawObjectBuilder> get drawObjectBuilders;
}
```

`IIndicatorConfig` 提供蜡烛图、时间轴以及主副区指标。参数变化后保存并调用 `notifyListeners()`，外层的 `ListenableBuilder` 会重建图表：

```dart
class MyIndicatorConfig with ChangeNotifier implements IIndicatorConfig {
  MAIndicator? _ma;
  MAIndicator get ma => _ma ??= getIndicator<MAIndicator>(maIndicatorKey, MAIndicator.fromJson) ?? MAIndicator();

  set ma(MAIndicator value) {
    _ma = value;
    saveIndicator(value);
    notifyListeners();
  }

  // 同样实现 candle、time、mainIndicators、subIndicators。
}
```

同一份缓存配置可供横竖屏或同页多图共享；框架只在 Controller 构造和 `syncFlexiKlineConfig()` 时读取它，落盘由业务侧调用 `storeFlexiKlineConfig()` 决定。

### 2. 创建 FlexiKlineController

```dart
controller = FlexiKlineController(
  configuration: FlexiKlineConfiguration(),
  logger: LoggerImpl(tag: 'FlexiKline', debug: kDebugMode),
  subIndicatorMaxCount: defaultSubIndicatorMaxCount,
  klineDataCacheCapacity: 3,
  calculationInterval: const Duration(milliseconds: 200),
);
```

`calculationInterval` 用于合并高频 `updateLatestKlineData` 的计算任务；不传时默认 `500ms`。

### 3. 使用 FlexiKlineWidget

`candle` / `time` 为必填的基础指标，`mainIndicators` / `subIndicators` 为主区 / 副区叠加的可选指标。可以像组件树一样内联构造各指标并按需定制：

```dart
FlexiKlineWidget(
  controller: controller,
  // 蜡烛图: 倒计时样式 + 主区网格线定制
  candle: CandleIndicator(
    showCountdown: true,
    countdown: const TextAreaConfig(
      style: TextStyle(fontSize: 10, height: 1.2),
      textAlign: TextAlign.center,
      padding: EdgeInsets.all(2),
      borderRadius: BorderRadius.all(Radius.circular(2)),
    ),
    // 主区横向网格线(Y 轴价格刻度线): 4 等分 nice 取整 + 虚线样式
    horizontalGrid: const GridAxisConfig(
      mode: GridTickMode.nice(targetDivisions: 4),
      line: LineConfig(type: LineType.dashed, dashes: [4, 2]),
    ),
  ),
  // 时间轴: 自定义高度、位置与刻度格式(不传 tickFormatter 时按 interval 粒度默认格式化)
  time: TimeIndicator(
    height: 16,
    position: DrawPosition.bottom,
    tickFormatter: (dateTime, interval) {
      return '${dateTime.month}/${dateTime.day}';
    },
  ),
  // 主区叠加: MA 或其他主区指标
  mainIndicators: [
    MAIndicator(
      lineWidth: 1,
      calcParam: [
        PeriodParam(period: 5, color: Color(0xFFFFB74D), label: 'MA5'),
        PeriodParam(period: 10, color: Color(0xFF03A9F4), label: 'MA10'),
        PeriodParam(period: 30, color: Color(0xFF9C27B0), label: 'MA30'),
      ],
    ),
    ...
  ],
  // 副区叠加: MACD 或其他副区指标
  subIndicators: [
    MACDIndicator(
      calcParam: const MACDParam(s: 12, l: 26, m: 9),
      lineWidth: 1,
    ),
    ...
  ],
)
```

也可从一个 `IIndicatorConfig` 解构，并混入配置之外的指标（如业务侧的 External 指标）：

```dart
ListenableBuilder(
  listenable: myIndicatorConfig,
  builder: (context, _) => FlexiKlineWidget(
    controller: controller,
    candle: myIndicatorConfig.candle,
    time: myIndicatorConfig.time,
    mainIndicators: [...myIndicatorConfig.mainIndicators, ...otherIndicators],
    subIndicators: myIndicatorConfig.subIndicators,
  ),
)
```

### 4. 更新数据

```dart
import 'package:flexi_formatter/date_time.dart' show TimeUnit;

final spec = KlineSpec(
  symbol: 'BTC-USDT',
  interval: const FlexiTimeInterval(1, TimeUnit.day),
);

controller.switchKlineData(spec);
controller.replaceKlineData(spec, initialCandles); // 首次加载 / 刷新
controller.updateLatestKlineData(spec, latestCandles); // WebSocket 最新端更新
controller.prependHistoryKlineData(spec, olderCandles); // 更早的历史数据

final index = await controller.moveToDateTime(DateTime(2024, 6, 15));
```

三个更新入口各自声明意图：`replaceKlineData` 整体替换并全量重算，`updateLatestKlineData` 只处理最新端，`prependHistoryKlineData` 把更早的历史插入头部。`switchKlineData` 命中缓存时返回 `true`；传入 `spec` 与当前数据不一致的更新会被忽略。

每批数据必须按时间严格升序（最旧在前）；框架不负责排序，debug 下会断言顺序。`klineData.list` 也按这个顺序存放：`list.first` 是最旧一根，`list.last` 是最新一根。可视区间 `[start, end)` 与所有绘制都从左到右，整数下标对应蜡烛中心（`indexToDx` / `dxToIndex`，数据之外按蜡烛宽度外推）。

蜡烛、区间、坐标换算与指标一律使用 `double`。蜡烛字段接受 `num`、`String`、`Decimal` 或 `BigInt`，入库时统一转换；`double` 无论价格量级都保有约 15～16 位有效数字，1e-17 的价格同样适用。超过 2^53 的整数成交量与成交额可能丢失末几位（相对误差约 1e-16，图上不可见）。标签只在显示时转成 `Decimal`，并按交易对精度截断；只要精度不到约 16 位，`0.30000000000000004` 这类浮点尾数不会显示出来。

`moveToDateTime` 定位成功后，蜡烛指标默认在目标蜡烛上方画一个日期气泡，随平移缩放联动，`CandleIndicator.dateMarkDuration`（默认 2000ms，`0` 表示一直显示）后消失；业务侧自己画提示时设 `showDateMark: false`，只想某次定位不显示时传 `moveToDateTime(date, showDateMark: false)`。通过 `CandleIndicator.dateMark`（`BubbleConfig`）配置外观、所在侧（`placement`，取 `AxisDirection`，放不下时换到对侧，`flip: false` 关闭）与间距。只换内容（文字或图文）覆写 `CandlePaintObject.buildDateMarkSpan`，整体换画法覆写 `paintDateMark`。

蜡烛合并与指标计算由同一条内部流水线串行编排。后续计划开放外置流水线接口，让业务侧完成清洗、复权、聚合或换算后，再交回框架绘制。

## 配置

图表的全部可配置项都在一份 `FlexiKlineConfig` 里，由 `IConfiguration.getFlexiKlineConfig()` 提供，可整体序列化成 JSON 落盘。

### 配置组成

| 字段 | 类型 | 覆盖范围 |
| ---- | ---- | -------- |
| `setting` | `SettingConfig` | 画布透明度、主副区最小尺寸、蜡烛宽度区间与间距、留白比例、Y 轴刻度、Y 轴缩放跨度倍率、最新价倒计时、自动加载更多 |
| `grid` | `GridConfig` | 网格边框（横向/纵向边框开关与线型）、指标高度拖拽（开关、命中距离、拖拽线与背景） |
| `cross` | `CrossConfig` | 十字线开关、准星线与交点、刻度文本、Tooltip 样式、间距与行内对齐、空白区行为 |
| `draw` | `DrawConfig` | 绘制功能开关、绘制线与点、准星、刻度文本、命中距离、磁吸距离 |
| `gesture` | `GestureConfig` | 长按、惯性平移与容差、缩放开关与锚点、Y 轴缩放倍率上界、键盘快捷键、缩放滑竿、手势抢占阈值（平移方向锥、拖动/缩放 slop 因子） |
| `mainIndicator` | `MainPaintObjectIndicator` | 主区尺寸、padding 与当前已选中的主区指标集合 |
| `sub` | `Set<IIndicatorKey>` | 当前已选中的副区指标集合 |

`LineConfig`、`PointConfig`、`TextAreaConfig`、`TipsConfig`、`MarkConfig`、`PaintConfig`、`GradientConfig`、`TooltipConfig`、`ToleranceConfig` 是被上述配置与各指标复用的样式单元。

所有字段的默认值参考：[FlexiKline 完整配置.json](./doc/default_flexi_kline_configuration.json)

### 主题

颜色不写死在配置对象里，由 `IFlexiKlineTheme` 在绘制时注入，同一份配置就能跟随亮 / 暗色主题切换。主题变化后调用 `controller.onThemeChanged()`，各绘制对象会重建自己的主题派生资源。

### 耐久性与一致性

两个 Controller 方法各管一件事，它们**不是**一对逆操作：

| 入口 | 说明 |
| ---- | ---- |
| `controller.storeFlexiKlineConfig()` | **耐久性**：把当前 `FlexiKlineConfig` 交给 `IConfiguration` 写入存储，只为扛住进程退出 |
| `controller.syncFlexiKlineConfig([config])` | **一致性**：把本 Controller 的运行时追平到当前配置，用于横竖屏 / 同页多图之间同步 |
| `IConfiguration.getFlexiKlineConfig()` | 框架取当前配置，只在 Controller 构造与 `syncFlexiKlineConfig()` 时调用 |
| `IConfiguration.saveFlexiKlineConfig(config)` | 实际写入存储，仅由 `storeFlexiKlineConfig()` 触发 |

`syncFlexiKlineConfig()` 取的是 `getFlexiKlineConfig()` 返回的配置而非存储快照——返回共享实例时全程不碰存储，返回新实例时对侧须先落盘本侧才读得到。它不发通知（与 `showMainIndicator()` 一致），调用方需自行刷新依赖激活集合的状态。

> [!warning]
> 框架不会自动决定 `FlexiKlineConfig` 的落盘时机：`dispose()` 与 `onThemeChanged()` 都不会写入，需业务侧在页面销毁前或用户显式保存时调用 `storeFlexiKlineConfig()`。多个 Controller 共享一份配置时，应只由配置拥有者一侧落盘。

绘制 overlay 不在以上任何一环，它由框架自动落盘，见「绘制工具」一节。

## 指标系统

### 提供指标

`IIndicatorConfig` 的四个 getter 分别向 `FlexiKlineWidget` 提供基础指标与可选指标；它与 `IConfiguration` 平行，并继承 `IStorage` 保存指标参数。

| Getter | 用途 |
| ------ | ---- |
| `candle` | 蜡烛图指标 |
| `time` | 时间轴指标 |
| `mainIndicators` | 主区可选指标，如：MA、EMA、BOLL、SAR |
| `subIndicators` | 副区可选指标，如：MACD、KDJ、RSI、DMI |

### 指标分类

框架通过 `IIndicatorKey` sealed class 区分三类指标，各自有对应的 Indicator 与 PaintObject 基类：

| 指标类型 | Key 类型 | Indicator 基类 | PaintObject 基类 | 说明 |
| -------- | -------- | -------------- | ---------------- | ---- |
| 直接绘制 | `DirectIndicatorKey` | `DirectIndicator` | `DirectPaintObject` | 直接基于当前 K 线数据与绘制上下文作画，不占计算槽位 |
| 计算型 | `ComputedIndicatorKey` | `ComputedIndicator` | `ComputedPaintObject` | 需提前计算，结果写入 `FlexiCandleModel.slots` |
| 外部数据 | `ExternalIndicatorKey` | `ExternalIndicator` | `ExternalPaintObject` | 由业务数据或用户操作驱动 |

指标声明（`Indicator`）负责可序列化配置；运行时绘制对象（`PaintObject`）在指标激活时由 `createPaintObject()` 创建。

### 生命周期

三类 PaintObject 共享同一套生命周期回调：

| 回调 | 触发时机 |
| ---- | -------- |
| `initState` | mount 后一次；此时绘制布局尚未绑定，勿依赖 `drawableRect` / `minMax` |
| `didChangeDependencies` | `spec.key`（symbol / interval）变化 |
| `didUpdateIndicator` | 指标配置变化 |
| `didChangeTheme` | 主题变化（仅 attached 对象） |
| `didAttach` / `didDetach` | 进入 / 离开绘制树，几何首次有效 |
| `dispose` | 实例销毁 |

Direct 与 Computed 的 `autoActivate` 默认 `false`；show 时创建、hide 时销毁，`keepAlive` 为真则保活复用。External 的 `autoActivate` 与 `keepAlive` 默认都是 `true`，声明即激活，移除声明才销毁。

### 绘制入口

| 方法 | 说明 |
| ---- | ---- |
| `paintGridLines(canvas, size)` | 绘制本 pane 的网格线（先竖后横），返回解析出的位置 `({List<double> dxs, List<double> dys})` |
| `computeVisibleMinMax(start, end)` | 返回 `[start, end)` 区间的最大最小值，参与 Y 轴换算 |
| `paint(canvas, size)` | 主体绘制 |
| `paintOverlay(canvas, size)` | 主图完成后的叠加绘制，如最新价标记 |
| `paintCross(canvas, offset, {model})` | Cross 状态下的附加绘制 |
| `paintTips(canvas, {model, offset, tipsRect})` | 绘制顶部 Tips 信息条并返回占用尺寸 |

### 绘制构件（painting）

需要跨帧复用的绘制资源用 `own()` 登记，PaintObject 更新声明时自动 `reset`、销毁时自动 `dispose`。文本标签用 `LabelPainter`：每帧照常传 key 与 `build`，内容与样式不变时不格式化、不排版；同批画笔的点或线段用 `PointBuffer` 攒齐后一次绘制。旧的 `extension/render/` 文本扩展仍可用，二者并存。这些构件来自 [flexi_painting](https://pub.dev/packages/flexi_painting)，由 `flexi_kline.dart` 重新导出。

```dart
class VolumePaintObject extends DirectPaintObject<VolumeIndicator> {
  late final _label = own(LabelPainter());
  late final _bars = own(PointBuffer());

  @override
  void paint(Canvas canvas, Size size) {
    // 柱子: 线宽为柱宽的竖线段, 一次 drawRawPoints 画完。
    for (final (dx, top, bottom) in visibleBars) {
      _bars.addSegment(dx, top, dx, bottom);
    }
    _bars.flush(canvas, PointMode.lines, barPaint);

    // 标签: key 必须唯一决定文本, 命中时 build 不会被调用。
    final value = latestVolume;
    _label.paint(
      canvas,
      value,
      build: () => formatNumber(value),
      style: indicator.text.toLabelStyle(textColor: theme.textColor),
      anchor: chartRect.topRight,
      align: Alignment.topRight,
      bounds: drawableRect,
    );
  }
}
```

文字旁的小图标（如最后价箭头）用只负责绘制的 `IconShape` 描述，由 `ShapeImage(shape, size)` 缓存成位图，`span(color)` 排进标签；一个 `ShapeImage` 只缓存一种颜色。内置 `TriangleShape`、`ChevronShape`、`DiamondShape`、`SquareShape`、`CircleShape`、`PlusShape`、`CirclePlusShape`、`MinusShape`、`CrossShape`、`StarShape`、`BellShape`；其他图形继承 `IconShape`（子类须为 `final` 或 `base`，带参数时覆写 `==` 与 `hashCode`），可复用 `Path.addRoundedPolygon`（凸多边形倒圆角）与父类的 `strokePaint`（圆头描边画笔）。尺寸跟随内容或要对准锚点的外形（气泡、订单标记的尖角）用 `ShapeBorder`（如 `BubbleBorder`），不用图片。

```dart
final class HexagonShape extends IconShape {
  const HexagonShape();

  @override
  void paint(Canvas canvas, Size size, Color color) {
    final (w, h) = (size.width, size.height);
    // 顶点须顺时针。
    final vertices = [
      Offset(w / 4, 0),
      Offset(w * 3 / 4, 0),
      Offset(w, h / 2),
      Offset(w * 3 / 4, h),
      Offset(w / 4, h),
      Offset(0, h / 2),
    ];
    canvas.drawPath(Path()..addRoundedPolygon(vertices, 0.5), Paint()..color = color);
  }
}

// 替换最后价箭头: 覆写 CandlePaintObject.createOffViewPriceArrowImage。
@override
ShapeImage createOffViewPriceArrowImage() => ShapeImage(const ChevronShape(), const Size(5, 6));
```

### 交互入口

默认全部为空操作，按需覆写。点击与拖动按 `zIndex` 倒序询问，视觉最上层的对象优先作答。

| 方法 | 说明 |
| ---- | ---- |
| `handleTap(position)` | 返回 `true` 消费点击，框架停止询问后续对象 |
| `hitTestDragStart(position)` | 判断位置是否可拖动，必须无副作用；嵌入可滚动容器时必须实现 |
| `handleDragStart(position)` | 返回 `true` 认领拖动，后续回调只发给本对象 |
| `handleDragUpdate(position, delta)` | 拖动中 |
| `handleDragEnd()` | 正常结束并提交结果 |
| `handleDragCancel()` | 手势被打断，回滚未提交状态 |

`position` 已按大区分派：主区指标只收到 `mainRect` 内的位置，副区指标只收到 `subRect` 内的位置。认领拖动后，框架抑制图表平移、惯性平移、`loadMore` 与 Cross 更新；目标中途消失时调用 `context.requestReleasePaintObject(this)` 释放持有。

### Direct 指标

最基础的形态，直接读取当前 K 线数据与绘制上下文。`createPaintObject()` 连接声明与运行时对象；`computeVisibleMinMax` 与 `paint` 是最常见的绘制入口。内置蜡烛图与时间轴都是这一类。

```dart
class VolumeIndicator extends DirectIndicator {
  @override
  DirectPaintObject<VolumeIndicator> createPaintObject() => VolumePaintObject();
}

class VolumePaintObject extends DirectPaintObject<VolumeIndicator> {
  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    // 遍历当前可见 K 线，返回成交量的最大最小值。
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制成交量柱。
  }
}
```

### Computed 指标

Computed 比 Direct 多一层预计算：`createCalculator(dataIndex)` 创建 `IndicatorCalculator` 写入槽位，`ComputedPaintObject` 通过 `dataIndex` 读取结果再绘制。计算器不依赖 Flutter、Canvas 或 PaintObject，可单独测试。

| 成员 | 说明 |
| ---- | ---- |
| `calcParam` | 计算参数，用于判断配置变化后是否需要重算 |
| `shouldRecompute(old)` | 参数变化时是否整段重算，默认比较 `calcParam` |
| `compute(data, range, {reset})` | 计算 `range` 并写入 `slots[dataIndex]`；`reset` 为真时先清空槽位 |

最新端的更新只弄脏尾段，所以 `range.end` 恒等于 `data.length`：从 `range.start` 算到末尾即可，递推型指标接续 `range.start - 1` 处已存的值。加载历史会触发全量重算。

下面省略构造参数、序列化和具体算法，但保留计算器与 PaintObject 的接线关系：

```dart
class MAIndicator extends ComputedIndicator {
  @override
  final List<PeriodParam> calcParam;

  @override
  ComputedPaintObject<MAIndicator> createPaintObject() => MAPaintObject();

  @override
  IndicatorCalculator<MAIndicator> createCalculator(int dataIndex) => MACalculator(this, dataIndex);

  @override
  bool shouldRecompute(covariant MAIndicator old) => old.calcParam != calcParam;
}

class MACalculator extends IndicatorCalculator<MAIndicator> {
  MACalculator(super.indicator, super.dataIndex);

  @override
  void compute(KlineData data, Range range, {bool reset = false}) {
    // 用 indicator.calcParam 计算 range，并写入 slots[dataIndex]。
  }
}

class MAPaintObject extends ComputedPaintObject<MAIndicator> {
  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    // 从 slots[dataIndex] 聚合当前可见指标值。
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 从 slots[dataIndex] 读取结果并绘制指标线。
  }
}
```

### External 指标

External 由业务数据或用户操作驱动，不占计算槽位。`initState` 默认调用 `loadBusinessData()`；挂单线、成交标记等业务图形通常只需覆写这一处，并在数据完成后调用 `setState()`。

```dart
class TradeIndicator extends ExternalIndicator {
  @override
  ExternalPaintObject<TradeIndicator> createPaintObject() => TradePaintObject();
}

class TradePaintObject extends ExternalPaintObject<TradeIndicator> {
  @override
  void loadBusinessData() {
    // 拉取挂单 / 成交数据，完成后调用 setState()。
  }

  @override
  void didChangeDependencies(KlineSpec oldSpec) {
    loadBusinessData();
    setState();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制挂单线或成交标记。
  }
}
```

## 绘制工具

绘制工具（趋势线、射线、斐波那契等）通过 `IDrawType` 与 `DrawObject` 扩展，在 `IConfiguration.drawObjectBuilders` 中注册，也可运行期 `controller.registerDrawObjectBuilder(type, builder)` 追加。

内置绘制工具集由 [flexi_kline_draw_tools](https://pub.dev/packages/flexi_kline_draw_tools) 提供。

```dart
class RayLineDrawObject extends DrawObject {
  RayLineDrawObject(super.overlay, super.config);

  @override
  bool hitTest(DrawContext context, Offset position, {bool isMove = false}) {
    // 判断 [position] 是否命中当前绘制对象
  }

  @override
  void draw(DrawContext context, Canvas canvas, Size size) {
    // 绘制已完成的图形
  }
}
```

### 可覆写的钩子

| 钩子 | 时机 | 说明 |
| ---- | ---- | ---- |
| `draw(context, canvas, size)` | 绘制完成 | 必须实现 |
| `drawing(context, canvas, size)` | 绘制中 | 默认画连接虚线与绘制点；需要提前预览成品形态时覆写 |
| `hitTest(context, position, {isMove})` | 命中测试 | 默认按点到线段距离判定；矩形、通道一类要覆写 |
| `onUpdateDrawPoint(point, offset)` | 每次点位变化 | 校正落点，如把两点吸附到同一价位 |

> [!warning]
> `onUpdateDrawPoint` 是**拖动单个点**与**整体平移**的唯一入口。做点间联动修正时要按 `point.index` 区分这两种情形，否则容易写出「基准点对齐自己」——该坐标恒等于旧值，图形在那个方向上锁死。

### 持久化

绘制实例按 symbol 存在独立存储键下，**由框架自动落盘**：绘制完成、点位确认、移动结束、改样式、锁定、改层级都会立即写入，业务侧无需调用 `storeFlexiKlineConfig()`。跨 Controller 同步由 `syncFlexiKlineConfig()` 顺带完成。

## AI skills

本包随发布附带供 AI 编程助手使用的 [Agent Skills](https://dart.dev/ai/package-skills)：`flexi-kline-integration`（接入、数据、配置、自定义指标）和 `flexi-kline-migration`（版本升级迁移）。把本包加为直接依赖后，在项目里安装：

```bash
dart run skills@ get
```

## License

[Apache License 2.0](./LICENSE)
