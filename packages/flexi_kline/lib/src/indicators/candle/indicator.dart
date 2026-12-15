// Copyright 2024 Andy.Zhao
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

part of 'candle.dart';

@CopyWith()
@FlexiSerializable
class CandleIndicator extends CandleBaseIndicator {
  CandleIndicator({
    super.zIndex = -1,
    super.height = defaultMainIndicatorHeight,
    super.padding = defaultMainIndicatorPadding,

    // 主区网格线: 横线即价格刻度线, 竖线是几何参考线.
    super.horizontalGrid = CandleBaseIndicator.defaultHorizontalGrid,
    super.verticalGrid = CandleBaseIndicator.defaultVerticalGrid,
    super.yAxisSide = AxisDirection.right,

    // 最高价
    this.high = const MarkConfig(
      spacing: 2,
      line: LineConfig(
        type: LineType.solid,
        length: 20,
        paint: PaintConfig(
          strokeWidth: defaultAuxiliaryLineWidth,
        ),
      ),
      text: TextAreaConfig(
        style: TextStyle(
          fontSize: defaultTextSize,
          overflow: TextOverflow.ellipsis,
          height: defaultTextHeight,
        ),
      ),
    ),
    // 最低价
    this.low = const MarkConfig(
      spacing: 2,
      line: LineConfig(
        type: LineType.solid,
        length: 20,
        paint: PaintConfig(
          strokeWidth: defaultAuxiliaryLineWidth,
        ),
      ),
      text: TextAreaConfig(
        style: TextStyle(
          fontSize: defaultTextSize,
          overflow: TextOverflow.ellipsis,
          height: defaultTextHeight,
        ),
      ),
    ),

    /// 最后价: 当最新蜡烛不在可视区域时使用.
    /// 注: 如果其中线的配置颜色透明度为0(默认为0) 且useCandleColorForLatestPriceBackground为true,则会采用涨跌色
    this.offViewPriceMark = const MarkConfig(
      show: true,
      spacing: 1,
      line: LineConfig(
        type: LineType.dashed,
        dashes: [3, 3],
        paint: PaintConfig(
          strokeWidth: defaultAuxiliaryLineWidth,
        ),
      ),
      hitTestMargin: 4,
      text: TextAreaConfig(
        style: TextStyle(
          fontSize: defaultTextSize,
          overflow: TextOverflow.ellipsis,
          height: defaultTextHeight,
          textBaseline: TextBaseline.alphabetic,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: 4,
          vertical: 2,
        ),
        border: defaultBorderSide,
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
    ),
    this.moveToInitialDuration,

    /// 最新价: 当最新蜡烛在可视区域时使用.
    /// 注: 如果其中线的配置颜色透明度为0(默认为0) 且useCandleColorForLatestPriceBackground为true,则会采用涨跌色
    this.inViewPriceMark = const MarkConfig(
      show: true,
      spacing: 1,
      line: LineConfig(
        type: LineType.dashed,
        dashes: [3, 3],
        paint: PaintConfig(
          strokeWidth: defaultAuxiliaryLineWidth,
        ),
      ),
      text: TextAreaConfig(
        style: TextStyle(
          fontSize: defaultTextSize,
          overflow: TextOverflow.ellipsis,
          height: defaultTextHeight,
        ),
        textAlign: TextAlign.center,
        padding: EdgeInsets.all(2),
        border: BorderSide(
          color: transparent,
          width: 0.5,
        ),
        borderRadius: BorderRadius.all(Radius.circular(2)),
      ),
    ),

    /// 最新蜡烛点: 仅在线图中使用.
    this.showLatestPoint = true,
    this.latestPoint = const PointConfig(
      radius: 2,
      width: 0,
      borderWidth: 2,
      borderOpacity: 0.5,
    ),

    /// 使用蜡烛颜色做为Latest的背景
    this.useCandleColorForLatestPriceBackground = true,

    /// 倒计时, 在latest最新价之下展示
    this.showCountdown = true,
    this.countdown = const TextAreaConfig(
      style: TextStyle(
        fontSize: defaultTextSize,
        overflow: TextOverflow.ellipsis,
        height: defaultTextHeight,
      ),
      textAlign: TextAlign.center,
      padding: EdgeInsets.all(2),
      borderRadius: BorderRadius.all(Radius.circular(2)),
    ),
    this.countdownHoldDuration = 10000,

    /// 日期气泡, moveToDateTime 完成后指向目标蜡烛
    this.showDateMark = true,
    this.dateMark = const BubbleConfig(),
    this.dateMarkDuration = 2000,
    this.chartType = FlexiChartType.barSolid,
    this.minWidthLineType,
    this.intervalChartTypes = const {},
    this.hideMainIndicatorsInLineChartMode = true,
    this.longColor,
    this.shortColor,
    this.wickWidth = 1,
    this.line = const LineConfig(paint: PaintConfig(strokeWidth: 1)),
    this.lineFill = GradientPresets.lineChart,
    this.longFill = GradientPresets.long,
    this.shortFill = GradientPresets.short,
  }) : assert(moveToInitialDuration == null || moveToInitialDuration >= 0, 'moveToInitialDuration must be >= 0');

  /// 最高价
  final MarkConfig high;

  /// 最低价
  final MarkConfig low;

  /// 最后价: 当最新蜡烛不在可视区域时使用.
  /// 注: 如果其中线的配置颜色透明度为0(默认为0) 且useCandleColorForLatestPriceBackground为true,则会采用涨跌色
  final MarkConfig offViewPriceMark;

  /// 点击最后价标签回到初始位置的动画时长(ms); null 按位移距离计算, 0 直接跳到初始位置。
  final int? moveToInitialDuration;

  /// 最新价: 当最新蜡烛在可视区域时使用.
  /// 注: 如果其中线的配置颜色透明度为0(默认为0) 且useCandleColorForLatestPriceBackground为true,则会采用涨跌色
  final MarkConfig inViewPriceMark;

  /// 最新蜡烛点: 仅在线图中使用.
  final bool showLatestPoint;
  final PointConfig? latestPoint;

  /// 使用蜡烛颜色做为Latest的背景
  final bool useCandleColorForLatestPriceBackground;

  /// 倒计时, 在latest最新价之下展示
  final bool showCountdown;
  final TextAreaConfig countdown;

  /// 倒计时到期后保留 `00:00` 等待下一根蜡烛的时长(ms); 0 表示到期即隐藏。
  final int countdownHoldDuration;

  /// 日期气泡, `moveToDateTime` 完成后指向目标蜡烛, 见 [CandlePaintObject.didMoveToDate];
  /// 关闭后框架不画, 接入方可依据 `moveToDateTime` 的返回值自行实现(不随滚动联动)。
  final bool showDateMark;
  final BubbleConfig dateMark;

  /// 日期气泡显示时长(ms); 0 表示一直显示, 直到下一次定位成功或切换数据。
  final int dateMarkDuration;

  /// 主区蜡烛图表默认类型（包含样式）
  final FlexiChartType chartType;

  /// 缩放至最小蜡烛宽度时使用的线图类型
  /// 限制为 LineChartType，因为最小宽度时蜡烛图无法正常显示
  /// 如果为 null，则使用默认 chartType
  final FlexiLineChartType? minWidthLineType;

  /// 按 [ITimeInterval.key] 指定周期的图表类型，优先级高于 [minWidthLineType]
  final Map<String, FlexiChartType>? intervalChartTypes;

  /// 当图表类型为线图时，是否隐藏主区的技术指标（如 MA 等）
  /// 用于避免主线图与技术指标线重合，影响可读性
  /// 默认值为 false，即显示所有指标
  final bool hideMainIndicatorsInLineChartMode;

  // 自定义上涨颜色
  final Color? longColor;
  // 自定义下跌颜色
  final Color? shortColor;

  /// 实心与空心蜡烛的影线线宽, 不超过蜡烛宽度的一半; 不大于 0 时不画影线。
  ///
  /// 实心实体的宽度是蜡烛宽度; 空心实体边框与 OHLC 的线宽固定为 1, 不受它影响; 线图的线宽取 [line]。
  final double wickWidth;

  /// 线图的线: 线型、线宽与 [LineConfig.smoothness] 对两种线图都生效, 填充边沿取同一平滑度以贴合线。
  ///
  /// 线色与 [LineConfig.gradient] 只用于 [ChartLineStyle.normal], 线色为空时取主题的 lineChartColor;
  /// [ChartLineStyle.updown] 固定用涨跌色。
  final LineConfig line;

  /// 普通线图的填充渐变, 以线色为基色; 为 null 时不填充。
  final GradientConfig? lineFill;

  /// 涨跌线图最新价上方的填充渐变, 以涨色为基色; 为 null 时上方不填充。
  ///
  /// 与 [shortFill] 在最新价处拼成一个竖直渐变, 只取 begin、end 的竖直方向, 横向分量与 tileMode 被忽略。
  final GradientConfig? longFill;

  /// 涨跌线图最新价下方的填充渐变, 以跌色为基色; 为 null 时下方不填充。
  ///
  /// 与 [longFill] 一样只取竖直方向。
  final GradientConfig? shortFill;

  @override
  CandlePaintObject createPaintObject() => CandlePaintObject();

  factory CandleIndicator.fromJson(Map<String, dynamic> json) => _$CandleIndicatorFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$CandleIndicatorToJson(this);
}

/// [CandleIndicator] 的绘制: 蜡烛或线图、最高最低价、线图最新点、最新价与最后价、日期气泡。
///
/// 每种标记有一个 `@protected` 入口, 入口内先判断再绘制; 子类可在 super 前后补画或按条件跳过,
/// 也可只覆写更细的绘制、样式与内容钩子替换外观。
class CandlePaintObject<T extends CandleIndicator> extends CandleBasePaintObject<T> with PaintCandleChartMixin {
  // ─── 状态 ───────────────────────────────────────────

  double? _visibleHigh, _visibleLow;

  /// 可见区的最高价, 由 [computeVisibleMinMax] 写入; 子类覆写它时需调用 super, 否则不会更新。
  @protected
  double? get visibleHigh => _visibleHigh;

  /// 可见区的最低价, 同 [visibleHigh]。
  @protected
  double? get visibleLow => _visibleLow;

  double _latestPriceLabelWidth = 0;

  @override
  double get latestPriceLabelWidth => _latestPriceLabelWidth;

  Rect? _offViewPriceLabelRect;

  /// 最后价标签本帧绘出的矩形, 用于点击命中; 未画最后价时为 null。
  Rect? get offViewPriceLabelRect => _offViewPriceLabelRect;

  /// 存 ts 不存 index: 新蜡烛插入 index 0 时下标整体后移。
  int? _dateMarkTs;
  Timer? _dateMarkTimer;

  /// 日期气泡指向的蜡烛 ts; null 不显示。
  int? get dateMarkTs => _dateMarkTs;

  /// [CandleIndicator.showCountdown] 开启期间常驻的单次 Timer, 见 [scheduleCountdown]。
  Timer? _countdownTimer;

  // ─── 绘制资源与样式 ─────────────────────────────────
  //
  // 子类覆写对应的绘制入口时可直接复用这些资源; 不要覆写字段本身(overridden_fields),
  // 换样式覆写对应的 create* 工厂或样式方法。资源首次访问时才创建, 子类完全不用时不占缓存。

  /// 线图的线, 由 [createLinePainter] 创建。
  @protected
  late final linePainter = own(createLinePainter());

  /// 线图的线: 样式取自 [CandleIndicator.line], 线色无效时取主题色。
  @protected
  LinePainter createLinePainter() {
    return LinePainter(style: () => indicator.line.toLineStyle(themeColor: theme.lineChartColor));
  }

  /// 线图的填充, 由 [createLineFillPainter] 创建。
  @protected
  late final lineFillPainter = own(createLineFillPainter());

  /// 线图的填充: 以线色为基色, 线色无效时取主题色。
  @protected
  AreaPainter createLineFillPainter() {
    return AreaPainter(
      style: () {
        final color = indicator.line.paint.color;
        final gradient = indicator.lineFill?.createGradient(baseColor: color.isValid ? color! : theme.lineChartColor);
        if (gradient == null) return null;
        return AreaStyle(gradient: gradient, smoothness: indicator.line.smoothness.clamp(0.0, 1.0));
      },
    );
  }

  /// 涨跌线图的线, 由 [createUpdownLinePainter] 创建。
  @protected
  late final updownLinePainter = own(createUpdownLinePainter());

  /// 涨跌线图的线: 线型、线宽与平滑度取自 [CandleIndicator.line], 最新价上方取涨色, 下方取跌色。
  @protected
  LinePainter createUpdownLinePainter() {
    return LinePainter(
      style: () {
        final base = indicator.line.toLineStyle(themeColor: longColor);
        if (base == null) return null;
        return LineStyle(
          pattern: base.pattern,
          color: longColor,
          belowColor: shortColor,
          width: base.width,
          dashes: base.dashes,
          smoothness: base.smoothness,
        );
      },
    );
  }

  /// 涨跌线图的填充, 由 [createUpdownFillPainter] 创建。
  @protected
  late final updownFillPainter = own(createUpdownFillPainter());

  /// 涨跌线图的填充: 只配了一侧的渐变时另一侧透明, 两侧都没配时不填充。
  @protected
  AreaPainter createUpdownFillPainter() {
    return AreaPainter(
      style: () {
        final long = indicator.longFill?.createGradient(baseColor: longColor);
        final short = indicator.shortFill?.createGradient(baseColor: shortColor);
        if (long == null && short == null) return null;
        return AreaStyle(
          color: transparent,
          gradient: long,
          belowColor: transparent,
          belowGradient: short,
          smoothness: indicator.line.smoothness.clamp(0.0, 1.0),
        );
      },
    );
  }

  /// 最高、最低价标签共用; 默认配置下两者样式一致, 两个 key 都留在池里。
  @protected
  late final extremePriceLabelPainter = own(LabelPainter(capacity: 2));

  /// 最高、最低价标记线各一个: 样式逐帧传入, 两者样式不同时共用一个会让 shader 每帧重建。
  @protected
  late final highPriceLinePainter = own(LinePainter());
  @protected
  late final lowPriceLinePainter = own(LinePainter());

  /// 最新价的线与标签可按涨跌换色, 样式逐帧传入。
  @protected
  late final inViewPriceLinePainter = own(LinePainter());
  @protected
  late final inViewPriceLabelPainter = own(LabelPainter());

  /// [inViewPriceLabelStyle] 的单项记忆: 输入与上次相同(样式按 identical)时直接返回上次的结果。
  ({LabelStyle markStyle, bool withCountdown, bool candleColor, LabelStyle style})? _inViewPriceLabelStyle;

  /// 最新价标签的样式: [markStyle] 是按涨跌与主题取色后的配置样式; 有倒计时时只留上圆角, 涨跌色背景时边框透明。
  ///
  /// 结果须只由参数与 [indicator] 决定: 参数与上一帧相同(样式按 identical)时直接复用上一次的结果。
  @protected
  LabelStyle inViewPriceLabelStyle(LabelStyle markStyle, {required bool withCountdown, required bool candleColor}) {
    final decoration = markStyle.decoration;
    final shape = decoration?.shape;
    if (decoration == null || shape is! RoundedRectangleBorder || !(withCountdown || candleColor)) return markStyle;
    final radius = indicator.inViewPriceMark.text.borderRadius;
    return markStyle.copyWith(
      decoration: ShapeDecoration(
        color: decoration.color,
        gradient: decoration.gradient,
        shadows: decoration.shadows,
        shape: shape.copyWith(
          side: candleColor ? shape.side.copyWith(color: transparent) : null,
          borderRadius: withCountdown && radius != null
              ? radius.copyWith(bottomLeft: Radius.zero, bottomRight: Radius.zero)
              : null,
        ),
      ),
    );
  }

  /// 倒计时标签, 样式取自 [countdownStyle]。
  @protected
  late final countdownLabelPainter = own(LabelPainter(style: countdownStyle));

  /// 倒计时标签的样式: 以最新价的上圆角作下圆角, 涨跌色背景时边框透明; 不用 padding, 改由行高撑到 areaHeight - 1。
  ///
  /// 首次绘制与资源 reset(声明更新、主题或配置变化)后取值。
  @protected
  LabelStyle countdownStyle() {
    final config = indicator.countdown;
    final style = config.toLabelStyle(textColor: theme.textColor, backgroundColor: theme.countdownBg);
    final decoration = style.decoration;
    final radius = indicator.inViewPriceMark.text.borderRadius;
    return style.copyWith(
      text: style.text.copyWith(height: (config.areaHeight - 1) / config.textHeight),
      maxLines: config.maxLines ?? 1,
      padding: EdgeInsets.zero,
      decoration: ShapeDecoration(
        color: decoration?.color,
        gradient: decoration?.gradient,
        shadows: decoration?.shadows,
        // copyWith 保留 toLabelStyle 产出的边框渐变。
        shape: (decoration?.shape as RoundedRectangleBorder? ?? const RoundedRectangleBorder()).copyWith(
          side: BorderSide(
            color: indicator.useCandleColorForLatestPriceBackground ? transparent : theme.markLineColor,
            width: config.border?.width ?? 0.5,
          ),
          borderRadius: radius == null
              ? BorderRadius.zero
              : BorderRadius.only(bottomLeft: radius.topLeft, bottomRight: radius.topRight),
        ),
      ),
    );
  }

  /// 最后价的线, 由 [createOffViewPriceLinePainter] 创建。
  @protected
  late final offViewPriceLinePainter = own(createOffViewPriceLinePainter());

  /// 最后价的线: 样式取自 [CandleIndicator.offViewPriceMark], 颜色缺省取主题的标记线色。
  @protected
  LinePainter createOffViewPriceLinePainter() {
    return LinePainter(
      style: () => indicator.offViewPriceMark.line.toLineStyle(themeColor: theme.markLineColor),
    );
  }

  /// 最后价标签, 由 [createOffViewPriceLabelPainter] 创建。
  @protected
  late final offViewPriceLabelPainter = own(createOffViewPriceLabelPainter());

  /// 最后价标签: 样式取自 [CandleIndicator.offViewPriceMark], 颜色缺省取主题的最后价色。
  @protected
  LabelPainter createOffViewPriceLabelPainter() {
    return LabelPainter(
      style: () => indicator.offViewPriceMark.text.toLabelStyle(
        textColor: theme.lastPriceColor,
        backgroundColor: theme.lastPriceBg,
      ),
    );
  }

  /// 最后价标签末尾的箭头, 由 [createOffViewPriceArrowImage] 创建。
  @protected
  late final offViewPriceArrowImage = own(createOffViewPriceArrowImage());

  /// 最后价标签末尾的箭头: 5×6 的三角形。
  @protected
  ShapeImage createOffViewPriceArrowImage() => ShapeImage(const TriangleShape(), const Size(5, 6));

  /// 日期气泡, 由 [createDateMarkLabelPainter] 创建。
  @protected
  late final dateMarkLabelPainter = own(createDateMarkLabelPainter());

  /// 日期气泡: 样式取自 [CandleIndicator.dateMark], 颜色缺省取主题的十字线文本色。
  @protected
  AroundLabelPainter createDateMarkLabelPainter() {
    return AroundLabelPainter(
      // 边框兜底取文本色: 与 crossTextBg 底色对比清楚, 动态边框渐变以它为基色。
      styleOf: (side) => indicator.dateMark.toLabelStyle(
        side,
        textColor: theme.crossTextColor,
        backgroundColor: theme.crossTextBg,
        borderColor: theme.crossTextColor,
      ),
    );
  }

  // ─── 配置与生命周期 ─────────────────────────────────

  @override
  Color get longColor => indicator.longColor ?? theme.longColor;

  @override
  Color get shortColor => indicator.shortColor ?? theme.shortColor;

  @override
  bool get hideMainIndicatorsInLineChartMode => indicator.hideMainIndicatorsInLineChartMode;

  /// 优先级: 周期映射 [CandleIndicator.intervalChartTypes] > 蜡烛宽度不超过最小宽度时的 [CandleIndicator.minWidthLineType] > [CandleIndicator.chartType]。
  @override
  FlexiChartType resolveChartType() {
    final intervalType = indicator.intervalChartTypes?[klineData.interval.key];
    if (intervalType != null) return intervalType;
    final minWidthType = indicator.minWidthLineType;
    if (minWidthType != null && candleWidth <= settingConfig.candleMinWidth) return minWidthType;
    return indicator.chartType;
  }

  @mustCallSuper
  @override
  void initState() {
    super.initState();
    scheduleCountdown();
  }

  @mustCallSuper
  @override
  void didChangeDependencies(KlineSpec oldSpec) {
    super.didChangeDependencies(oldSpec);
    _hideDateMark();
  }

  @mustCallSuper
  @override
  void didUpdateIndicator(covariant T oldIndicator) {
    super.didUpdateIndicator(oldIndicator);
    if (!indicator.showDateMark) _hideDateMark();
    if (indicator.showCountdown != oldIndicator.showCountdown) scheduleCountdown();
  }

  @override
  void dispose() {
    _dateMarkTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  /// [CandleIndicator.showCountdown] 开启时排下一次倒计时刷新, 关闭时停止; 子类换了计时依据(如时钟)后可调用它重排。
  ///
  /// 对齐到 [PaintContext.now] 的下一个整秒: 下次更新时刻落在整秒上, 剩余整秒数只在那时变化。
  /// 只在倒计时可能画出(最新蜡烛在视区内且画最新价、周期大于 1 秒、TickerMode 开启)时重画, 否则只续排。
  @protected
  void scheduleCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (!indicator.showCountdown) return;
    const second = Duration.microsecondsPerSecond;
    final delay = second - context.now().microsecondsSinceEpoch % second;
    _countdownTimer = Timer(Duration(microseconds: delay), () {
      if (isLatestCandleInView &&
          indicator.inViewPriceMark.show &&
          klineData.interval.milliseconds > Duration.millisecondsPerSecond &&
          context.tickerModeListenable.value.enabled) {
        context.requestRepaint();
      }
      scheduleCountdown();
    });
  }

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    final minmax = klineData.calculateMinmax(start, end);
    _visibleHigh = minmax?.max;
    _visibleLow = minmax?.min;
    return minmax;
  }

  /// 非空时代替真实数据绘制最新一根蜡烛、线图最新点与最新价/最后价标记, 默认 null。
  ///
  /// 子类可返回显示值(如更新过渡的中间值), 每次绘制都会重新调用; Y 轴区间、十字线与指标计算仍读真实数据。
  @protected
  FlexiCandleModel? displayLatestCandle() => null;

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    switch (resolveChartType()) {
      case FlexiBarChartType(:final style):
        paintBarChart(
          canvas,
          start: start,
          end: end,
          style: style,
          wickWidth: indicator.wickWidth,
          latest: displayLatestCandle(),
        );
        paintExtremeMarks(canvas, start: start, end: end);
      case FlexiLineChartType(:final style):
        final isUpdown = style == ChartLineStyle.updown;
        final latest = displayLatestCandle();
        paintLineChart(
          canvas,
          start: start,
          end: end,
          style: style,
          line: isUpdown ? updownLinePainter : linePainter,
          fill: isUpdown ? updownFillPainter : lineFillPainter,
          latest: latest,
        );
        paintLatestPoint(canvas, start: start, end: end, latest: latest);
    }
  }

  @override
  void paintOverlay(Canvas canvas, Size size) {
    // 展开中最新蜡烛还没画出来, 最新价线与日期气泡都不画; 最后价的命中区随之清掉。
    if (isRevealing) {
      _offViewPriceLabelRect = null;
      return;
    }
    paintLatestPriceMarkers(canvas, size);
    // 日期气泡压在最新价线之上。
    paintDateMark(canvas);
  }

  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) {
    // 刻度标签与 Tooltip 总在相反两侧: 十字点在图表区中线哪一侧, 标签就贴哪一侧。
    paintYAxisTicksOnCross(
      canvas,
      offset,
      precision: klineData.precision,
      yAxisSide: offset.dx <= chartRect.center.dx ? AxisDirection.left : AxisDirection.right,
    );
  }

  @override
  String formatTicksValue(double value, {required int precision}) {
    return formatPrice(
      value.d,
      precision: precision,
      cutInvalidZero: false,
      enableGrouping: true,
    );
  }

  @override
  String formatTicksValueOnCross(double value, {required int precision}) {
    return formatPrice(
      value.d,
      precision: klineData.precision,
      cutInvalidZero: false,
    );
  }

  /// 命中最后价标签时回到蜡烛图初始位置。
  @override
  bool handleTap(Offset position) {
    final hitRect = offViewPriceLabelRect?.inflate(indicator.offViewPriceMark.hitTestMargin);
    if (hitRect == null || !hitRect.include(position)) return false;
    final duration = indicator.moveToInitialDuration;
    context.requestMoveToInitialPosition(
      duration: duration == null ? null : Duration(milliseconds: duration),
    );
    return true;
  }

  // ─── 最高、最低价 ───────────────────────────────────

  /// 最高、最低价标记: 开关打开、价格为正且极值蜡烛的下标落在 [start, end) 内才画, 展开中尚未画到的极值不显示。
  ///
  /// 极值蜡烛在可见区 [klineData.start, klineData.end) 内选取, 与绘制区间无关, 展开中截断绘制区间也不改变标记位置:
  /// 满一屏（paintDxOffset > 0）时取 [visibleHigh]、[visibleLow] 的首个命中（最左、最旧）,
  /// 不足一屏时取可见区内的极值, 并列取最左。外观由 [paintPriceMark] 决定。
  @protected
  void paintExtremeMarks(Canvas canvas, {required int start, required int end}) {
    int? high, low;
    for (var i = klineData.start; i < klineData.end; i++) {
      final m = klineData[i];
      if (paintDxOffset > 0) {
        high ??= m.high == _visibleHigh ? i : null;
        low ??= m.low == _visibleLow ? i : null;
      } else {
        if (high == null || m.high > klineData[high].high) high = i;
        if (low == null || m.low < klineData[low].low) low = i;
      }
    }

    if (indicator.high.show && high != null && high >= start && high < end) {
      final value = klineData[high].high;
      if (value > 0) paintPriceMark(canvas, Offset(indexToDx(high), valueToDy(value)), value, indicator.high);
    }
    if (indicator.low.show && low != null && low >= start && low < end) {
      final value = klineData[low].low;
      if (value > 0) paintPriceMark(canvas, Offset(indexToDx(low), valueToDy(value)), value, indicator.low);
    }
  }

  /// 在 [offset] 处画一个价格标记: 标记线朝图表区中线方向伸出 [MarkConfig.lineLength], 价格标签接在线端外侧。
  @protected
  void paintPriceMark(Canvas canvas, Offset offset, double val, MarkConfig markConfig) {
    final flag = offset.dx > chartRect.center.dx ? -1 : 1;
    final lineEnd = Offset(offset.dx + markConfig.lineLength * flag, offset.dy);
    final lineStyle = markConfig.line.toLineStyle(themeColor: theme.markLineColor);
    if (lineStyle != null) {
      final line = identical(markConfig, indicator.low) ? lowPriceLinePainter : highPriceLinePainter;
      line.paintWith(canvas, [offset, lineEnd], lineStyle, shaderRect: drawableRect);
    }

    final precision = klineData.precision;
    extremePriceLabelPainter.paintWith(
      canvas,
      (val, precision),
      markConfig.text.toLabelStyle(textColor: theme.textColor),
      build: () => formatPrice(val.d, precision: precision),
      anchor: Offset(lineEnd.dx + flag * markConfig.spacing, lineEnd.dy),
      align: flag < 0 ? Alignment.centerRight : Alignment.centerLeft,
    );
  }

  // ─── 线图最新点 ─────────────────────────────────────

  /// 线图最新收盘价处的点, 默认按 [CandleIndicator.latestPoint] 画圆点。
  ///
  /// [CandleIndicator.showLatestPoint] 打开、最新蜡烛的下标落在 [start, end) 内(展开中可能尚未画到)
  /// 且在视区内([isLatestCandleInView])时才画; 子类覆写时应保留这两条位置判断。
  /// [latest] 非空时代替真实的最新蜡烛, 与线图折线末点取同一份。
  @protected
  void paintLatestPoint(Canvas canvas, {required int start, required int end, FlexiCandleModel? latest}) {
    final point = indicator.latestPoint;
    if (!indicator.showLatestPoint || point == null) return;
    final latestIndex = klineData.length - 1;
    if (latestIndex < start || latestIndex >= end || !isLatestCandleInView) return;

    // 下标落在 [start, end) 内, 数据必不为空。
    final close = (latest ?? klineData.latest!).close;
    canvas.drawCirclePoint(
      Offset(latestCandleDx, clampDyInChart(valueToDy(close, correct: true))),
      point,
      themeColor: theme.lineChartColor,
      themeBorderColor: theme.lineChartColor,
    );
  }

  // ─── 最新价与最后价 ─────────────────────────────────

  /// 最新蜡烛在视区内([isLatestCandleInView])画最新价, 否则画最后价; 对应开关关闭时不画。
  ///
  /// 两种标记分别由 [paintInViewPriceMark] 与 [paintOffViewPriceMark] 绘制, 子类覆写它们替换外观;
  /// [latestPriceLabelWidth] 与最后价的命中区分别取自二者的返回值。
  @protected
  void paintLatestPriceMarkers(Canvas canvas, Size size) {
    final model = displayLatestCandle() ?? klineData.latest;
    if (model == null) {
      logd('paintLatestPriceMarkers > no data!');
      return;
    }

    final dy = clampDyInChart(valueToDy(model.close, correct: true));
    if (isLatestCandleInView) {
      _offViewPriceLabelRect = null;
      _latestPriceLabelWidth = indicator.inViewPriceMark.show
          ? paintInViewPriceMark(canvas, size, model: model, dy: dy)
          : 0;
    } else {
      _offViewPriceLabelRect = indicator.offViewPriceMark.show
          ? paintOffViewPriceMark(canvas, size, model: model, dy: dy)
          : null;
    }
  }

  /// [model] 的倒计时终点与计算用的当前时间, 文本为 `end.diffAsCountdown(now)`; 不显示时为 null, 供子类自绘倒计时复用。
  ///
  /// 周期大于 1 秒且开启倒计时时显示; 到期后 `now` 固定为 `end`(显示 00:00), 超过 [CandleIndicator.countdownHoldDuration] 后不显示。
  @protected
  ({DateTime end, DateTime now})? resolveCountdown(FlexiCandleModel model) {
    final interval = klineData.interval;
    if (!indicator.showCountdown || interval.milliseconds <= Duration.millisecondsPerSecond) return null;
    final end = model.nextUpdateDateTime(interval);
    if (end == null) return null;
    final now = context.now();
    if (!now.isBefore(end.add(Duration(milliseconds: indicator.countdownHoldDuration)))) return null;
    return (end: end, now: now.isAfter(end) ? end : now);
  }

  /// 绘制最新价: 刻度线从最新蜡烛连到右缘, 价格标签贴右, 有倒计时时贴在价格正下方, 两者同宽且取较宽者。
  ///
  /// [dy] 是已夹进 chartRect 的最新价 Y 坐标。返回标签区宽度(含与右缘的间距), 作为 [latestPriceLabelWidth]。
  @protected
  double paintInViewPriceMark(Canvas canvas, Size size, {required FlexiCandleModel model, required double dy}) {
    final mark = indicator.inViewPriceMark;
    final halfHeight = mark.text.areaHeight / 2;
    final lineDy = dy.clamp(drawableRect.top + halfHeight, drawableRect.bottom - halfHeight);
    final rdx = chartRect.right;
    final useCandleColor = indicator.useCandleColorForLatestPriceBackground;
    final updownColor = model.close >= model.open ? longColor : shortColor;

    final lineStyle = mark.line.toLineStyle(themeColor: useCandleColor ? updownColor : theme.markLineColor);
    if (lineStyle != null) {
      final points = [Offset(rdx, lineDy), Offset(latestCandleDx + candleWidthHalf, lineDy)];
      inViewPriceLinePainter.paintWith(canvas, points, lineStyle, shaderRect: drawableRect);
    }

    // 倒计时文本由剩余整秒数唯一决定, 以它作 key。
    final countdown = resolveCountdown(model);
    final countdownKey = countdown?.end.difference(countdown.now).inSeconds;
    String buildCountdown() => countdown!.end.diffAsCountdown(countdown.now);

    // 先量倒计时, 以它的宽度撑开最新价; 倒计时再按最新价的宽度画, 两者同宽。
    final countdownWidth = countdown == null
        ? 0.0
        : countdownLabelPainter.measure(countdownKey!, build: buildCountdown, bounds: drawableRect).width;

    // 样式记忆: 配置样式、倒计时与涨跌色参数都与上一帧相同(配置样式按 identical)时复用上一次的结果。
    final withCountdown = countdown != null;
    final markStyle = mark.text.toLabelStyle(
      textColor: useCandleColor ? white : theme.textColor,
      backgroundColor: useCandleColor ? updownColor : theme.latestPriceBg,
      borderColor: useCandleColor ? null : theme.markLineColor,
    );
    final memo = _inViewPriceLabelStyle;
    final LabelStyle latestStyle;
    if (memo != null &&
        identical(memo.markStyle, markStyle) &&
        memo.withCountdown == withCountdown &&
        memo.candleColor == useCandleColor) {
      latestStyle = memo.style;
    } else {
      latestStyle = inViewPriceLabelStyle(markStyle, withCountdown: withCountdown, candleColor: useCandleColor);
      _inViewPriceLabelStyle = (
        markStyle: markStyle,
        withCountdown: withCountdown,
        candleColor: useCandleColor,
        style: latestStyle,
      );
    }

    final precision = klineData.precision;
    final latest = inViewPriceLabelPainter.paintWith(
      canvas,
      (model.close, precision),
      latestStyle,
      build: () => formatPrice(model.close.d, precision: precision, cutInvalidZero: false),
      anchor: Offset(rdx - mark.spacing, lineDy),
      align: Alignment.centerRight,
      bounds: drawableRect,
      minWidth: countdownWidth,
    );

    if (countdown != null) {
      // 纵向不夹取: 最新价贴底时倒计时溢出到时间轴上。
      countdownLabelPainter.paint(
        canvas,
        countdownKey!,
        build: buildCountdown,
        anchor: latest.bottomRight,
        align: Alignment.topRight,
        bounds: Rect.fromLTRB(drawableRect.left, latest.bottom, drawableRect.right, double.infinity),
        minWidth: latest.width,
      );
    }
    return latest.width + mark.spacing;
  }

  /// 绘制最后价: 刻度线横穿画板并在标签处断开, 标签停在最新价标签区左侧; 返回标签矩形, 用于点击命中。
  ///
  /// [dy] 是已夹进 chartRect 的最新价 Y 坐标。
  @protected
  Rect? paintOffViewPriceMark(Canvas canvas, Size size, {required FlexiCandleModel model, required double dy}) {
    final mark = indicator.offViewPriceMark;
    final halfHeight = mark.text.areaHeight / 2;
    final lineDy = dy.clamp(drawableRect.top + halfHeight, drawableRect.bottom - halfHeight);
    final rdx = chartRect.right;
    final labelRight = rdx - latestPriceLabelWidth - mark.spacing;

    // 线在标签处断开; 标签宽度取上一帧的, 首帧没有标签时画成整条。
    final lastSize = _offViewPriceLabelRect?.size;
    offViewPriceLinePainter.paintSegments(canvas, [
      Offset(rdx, lineDy),
      if (lastSize != null) ...[Offset(labelRight, lineDy), Offset(labelRight - lastSize.width, lineDy)],
      Offset(0, lineDy),
    ], shaderRect: drawableRect);

    final precision = klineData.precision;
    return offViewPriceLabelPainter.paint(
      canvas,
      (model.close, precision),
      // 箭头颜色取自配置与主题, 两者变化时资源 reset, build 随之重跑。
      build: () => buildOffViewPriceSpan(
        formatPrice(model.close.d, precision: precision, cutInvalidZero: false),
        mark.text.style.color ?? theme.lastPriceColor,
      ),
      anchor: Offset(labelRight, lineDy),
      align: Alignment.centerRight,
      bounds: drawableRect,
    );
  }

  /// 最后价标签内容: 价格文本加 [createOffViewPriceArrowImage] 的箭头。
  ///
  /// 仅在缓存未命中时调用, 结果须只由 (close, precision) 与 [color] 决定; 子类覆写可替换整个内容。
  @protected
  InlineSpan buildOffViewPriceSpan(String price, Color color) => TextSpan(
    children: [
      TextSpan(text: '$price '),
      offViewPriceArrowImage.span(color),
    ],
  );

  // ─── 日期气泡 ───────────────────────────────────────

  /// 显示指向 [ts] 的日期气泡, 替换已有的并重新计时; [CandleIndicator.showDateMark] 关闭时忽略。
  @override
  void didMoveToDate(int ts) {
    if (!indicator.showDateMark) return;
    final duration = indicator.dateMarkDuration;
    _dateMarkTimer?.cancel();
    _dateMarkTs = ts;
    _dateMarkTimer = duration > 0 ? Timer(Duration(milliseconds: duration), _hideDateMark) : null;
    // moveToDateTime 返回前已等过 endOfFrame, 那一帧还没有 ts。
    context.requestRepaint();
  }

  /// 计时到期、换 spec 或关闭开关时清空日期气泡。
  void _hideDateMark() {
    _dateMarkTimer?.cancel();
    _dateMarkTimer = null;
    if (_dateMarkTs == null) return;
    _dateMarkTs = null;
    context.requestRepaint();
  }

  /// 绘制日期气泡: 每帧按 ts 重新锚定, 随平移、缩放与 Y 轴调整联动; 目标蜡烛不在可视区或已不在数据中时不画。
  @protected
  void paintDateMark(Canvas canvas) {
    final ts = _dateMarkTs;
    if (ts == null) return;
    final i = klineData.indexAtOrBefore(ts);
    if (i == null || i < klineData.start || i >= klineData.end || klineData[i].ts != ts) return;

    final model = klineData[i];
    final bubble = indicator.dateMark;
    // 指向蜡烛中心、宽为 candleWidth 的矩形; 线图退化为 close 处高度为 0 的矩形。
    final (top, bottom) = resolveChartType() is FlexiLineChartType
        ? (model.close, model.close)
        : (model.high, model.low);
    final dx = indexToDx(i);
    final half = candleWidth / 2;
    final target = Rect.fromLTRB(dx - half, valueToDy(top, correct: true), dx + half, valueToDy(bottom, correct: true));

    dateMarkLabelPainter.paint(
      canvas,
      (ts, klineData.interval),
      build: () => buildDateMarkSpan(model, bubble.text.style.color ?? theme.crossTextColor),
      target: target,
      side: bubble.placement,
      spacing: bubble.spacing,
      flip: bubble.flip,
      bounds: drawableRect,
    );
  }

  /// 日期气泡内容, 默认是日期文本; 子类覆写可换格式(时区、星期)或加图标。
  ///
  /// 仅在缓存未命中时调用, 结果须只由 (ts, interval) 与 [color] 决定; 外观由 [CandleIndicator.dateMark] 决定。
  @protected
  InlineSpan buildDateMarkSpan(FlexiCandleModel model, Color color) => TextSpan(
    text: model.formatDateTime(klineData.interval),
  );
}
