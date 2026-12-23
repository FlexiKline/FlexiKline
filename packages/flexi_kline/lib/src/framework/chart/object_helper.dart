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

part of 'indicator.dart';

/// Y 轴区间平滑逼近真实值时, 上下界都差不到这么多像素即视为追上。
const double _kSmoothSettlePixels = 0.5;

/// 绘制对象边界计算能力。
mixin PaintObjectBoundingMixin<T extends Indicator<IIndicatorKey>> on IndicatorObject<T> implements IPaintBounding {
  bool get drawInMain => paneIndex == mainPaneIndex;
  bool get drawInSub => paneIndex > mainPaneIndex;

  int _paneIndex = mainPaneIndex;

  /// 当前指标所在位置索引：<0 为主区，>=0 为副区。
  int get paneIndex => _paneIndex;

  Rect? _drawableRect;
  Rect? _chartRect;
  Rect? _topRect;
  Rect? _bottomRect;

  @nonVirtual
  @override
  void resetPaintBounding({int? paneIndex}) {
    if (paneIndex != null) _paneIndex = paneIndex;
    _drawableRect = null;
    _chartRect = null;
    _topRect = null;
    _bottomRect = null;
  }

  @override
  Rect get drawableRect {
    if (_drawableRect != null) return _drawableRect!;
    if (drawInMain) {
      _drawableRect = context.mainRect;
    } else {
      final top = context.calculatePaneTop(paneIndex);
      final subRect = context.subRect;
      _drawableRect = Rect.fromLTRB(
        subRect.left,
        subRect.top + top,
        subRect.right,
        subRect.top + top + height,
      );
    }
    return _drawableRect!;
  }

  @override
  Rect get topRect {
    return _topRect ??= Rect.fromLTRB(
      drawableRect.left + padding.left,
      drawableRect.top,
      drawableRect.right - padding.right,
      drawableRect.top + padding.top + _tipsAreaHeight,
    );
  }

  @override
  Rect get bottomRect {
    return _bottomRect ??= Rect.fromLTRB(
      drawableRect.left + padding.left,
      drawableRect.bottom - padding.bottom,
      drawableRect.right - padding.right,
      drawableRect.bottom,
    );
  }

  @override
  Rect get chartRect {
    if (_chartRect != null) return _chartRect!;
    final chartBottom = bottomRect.top;
    double chartTop;
    if (paintMode == PaintMode.alone) {
      chartTop = math.max(chartBottom - height, topRect.bottom);
    } else {
      chartTop = topRect.bottom;
    }
    return _chartRect = Rect.fromLTRB(
      drawableRect.left + padding.left,
      chartTop,
      drawableRect.right - padding.right,
      chartBottom,
    );
  }

  double clampDxInChart(double dx) => dx.clamp(
    chartRect.left,
    math.max(chartRect.left, chartRect.right),
  );
  double clampDyInChart(double dy) => dy.clamp(
    chartRect.top,
    math.max(chartRect.top, chartRect.bottom),
  );

  // Tips区域向下移动height.
  Rect shiftNextTipsRect(double height) {
    return drawableRect.shiftYAxis(height);
  }
}

/// 绘制对象几何状态与坐标映射能力。
///
/// 提供 minMax 管理、Y 轴换算、X 轴 index/dx 映射等功能。
mixin PaintObjectGeometryStateMixin<T extends Indicator<IIndicatorKey>> on IndicatorObject<T> implements IPaintState {
  int? _start;
  int? _end;

  MinMax? _minMax;

  /// 自动适配时本帧实际绘制的区间, 正在平滑逼近 [_minMax] 时非空; 追上或被要求立即对齐时为 null。
  MinMax? _smoothMinMax;

  @override
  MinMax get minMax {
    // alone / 副区：用自己的区间
    // combine 子对象和主区分别在 PaintObject / MainPaintObject 中 override
    return _smoothMinMax ?? _minMax ?? MinMax.zero;
  }

  /// 区间是否还在平滑逼近真实值, 为 true 时下一帧需要继续重绘。
  bool get isSmoothingMinMax => _smoothMinMax != null;

  /// 上一帧 nice 横线的步长, 见 `computeNiceTicks` 的 `preferredStep`; 几何或数据整段替换时清空。
  double? _niceTickStep;

  /// `_minMax` 的唯一写入入口。写入的是 [val] 的副本: 主区会就地合并子对象区间, 不能改到调用方的对象。
  ///
  /// 非有限区间拒绝写入、保留上一帧, 口径同 `_applyZoomFactor`。
  @override
  void setMinMax(MinMax val) {
    if (!val.isFinite) {
      assert(false, 'computeVisibleMinMax 返回了非有限区间: $val ($key)');
      return;
    }
    val = val.clone();
    if (val.isSame) val.expandByRatios(settingConfig.expandRatiosOfSameMinmax);
    _minMax = val;
    _dyFactor = null;
  }

  /// 以 [factor] 将 [displayed] 平滑至真实区间 [_minMax]，保持真实值不变。
  ///
  /// 首帧、几何或整段数据更新、[factor] 不小于 1，或距真实值不足半像素时直接对齐；缩放态不调用。
  void smoothMinMax(MinMax? displayed, double factor) {
    final target = _minMax;
    if (target == null || displayed == null || factor >= 1.0 || !displayed.isFinite) {
      _smoothMinMax = null;
      return;
    }
    final next = MinMax.lerp(displayed, target, factor);
    final pixelsPerValue = chartRect.height / target.diffDivisor;
    final settled =
        (next.max - target.max).abs() * pixelsPerValue < _kSmoothSettlePixels &&
        (next.min - target.min).abs() * pixelsPerValue < _kSmoothSettlePixels;
    _smoothMinMax = settled ? null : next;
  }

  double? _dyFactor;
  @override
  double get dyFactor {
    if (_dyFactor != null) return _dyFactor!;
    if (chartRect.height <= 0) return _dyFactor = 0;
    return _dyFactor = chartRect.height / minMax.diffDivisor;
  }

  /// [correct] 为 true 时夹到 [chartRect] 内; 换算线性单调, 在像素空间 clamp 与先夹值等价。
  double valueToDy(double value, {bool correct = false}) {
    final bottom = chartRect.bottom;
    final dy = bottom - (value - minMax.min) * dyFactor;
    if (!correct) return dy;
    // isSame 时 diffDivisor 回落到 1, [min, max] 只对应 bottom; 上界不收到 bottom, (min, min + 1) 会落进区间中段。
    // chartRect 高度非正时 top >= bottom, 取 min 免得 clamp 上下界颠倒(此时 dyFactor 为 0, 结果仍是 bottom)。
    final top = minMax.isSame ? bottom : math.min(chartRect.top, bottom);
    return dy.clamp(top, bottom);
  }

  /// [dy] 或 Y 轴范围异常使结果非有限时返回 null, 免得 NaN 流入刻度格式化与绘制点。
  double? dyToValue(double dy, {bool check = false}) {
    if (check && !drawableRect.includeDy(dy)) return null;
    if (dyFactor <= 0) return null;
    final value = minMax.max - (dy - chartRect.top) / dyFactor;
    return value.isFinite ? value : null;
  }

  /// 最新根中心 dx; 由[paintDxOffset]锚定在绘制区右缘。
  double get latestCandleDx => chartRect.right + paintDxOffset - candleWidthHalf;

  /// 第[index]根蜡烛中心 dx; 越界时按蜡烛宽度外推(负数在最旧根左侧, `>= length` 在最新根右侧)。
  double indexToDx(num index) {
    return latestCandleDx - (klineData.length - 1 - index) * candleActualWidth;
  }

  /// 时间戳[ts]处的 dx; 落在两根蜡烛之间时按 ts 插值。
  double? timestampToDx(int ts) {
    final index = klineData.timestampToFloatIndex(ts);
    return index == null ? null : indexToDx(index);
  }

  /// [dx]处的连续下标, 整数位是蜡烛中心。
  double dxToFloatIndex(double dx) {
    return klineData.length - 1 - (latestCandleDx - dx) / candleActualWidth;
  }

  /// [dx]所在蜡烛的下标; 蜡烛区间为 `[中心 - w/2, 中心 + w/2)`, 可越界; 换算结果非有限时返回 -1。
  int dxToIndex(double dx) {
    final index = dxToFloatIndex(dx) + 0.5;
    return index.isFinite ? index.floor() : -1;
  }

  FlexiCandleModel? dxToCandle(double dx) {
    final index = dxToIndex(dx);
    return klineData.get(index);
  }

  FlexiCandleModel? offsetToCandle(Offset? offset) {
    if (offset != null) return dxToCandle(offset.dx);
    return null;
  }

  double candleValueToDy(double value, {bool correct = false}) {
    return context.candleValueToDy(value, correct: correct);
  }

  double? dyToCandleValue(double dy, {bool check = false}) {
    return context.dyToCandleValue(dy, check: check);
  }

  @override
  MinMax? computeVisibleMinMax(int start, int end) {
    // 默认实现返回 null，表示使用当前 minMax
    // 子类可以 override 此方法提供自定义实现
    return null;
  }
}

/// 网格线与 Y 轴刻度的绘制能力。
///
/// `resolveXxx` 只产出位置; `paintXxx` 只消费已算好的位置。分开是因为「算了但不画」
/// 是常态——线关掉了仍要产出位置供刻度文本使用, 竖线位置还要跨 pane 供副区对齐。
mixin PaintGridTicksMixin<T extends Indicator> on PaintObject<T> {
  // ---- 算: 只产出位置 ----

  /// 按 [mode] 产出横向网格线的 dy 序列, **含两端**。
  ///
  /// [bounds] 默认 [drawableRect]。落在两端的位置由 [paintHorizontalGridLines] 自行跳过,
  /// 刻度文本按 [paintYAxisTickLabels] 的 includeTop/includeBottom 决定。
  @protected
  List<double> resolveHorizontalDys(GridTickMode mode, {Rect? bounds}) {
    final rect = bounds ?? drawableRect;
    switch (mode) {
      case GridCountTickMode(:final divisions):
        return dividedPositions(divisions, start: rect.top, length: rect.height);
      case GridSizeTickMode(:final spacing):
        return spacedPositions(spacing, start: rect.top, length: rect.height);
      case GridNiceTickMode(:final targetDivisions):
        if (!klineData.canPaintChart || minMax.isZero) {
          return dividedPositions(targetDivisions, start: rect.top, length: rect.height);
        }
        final top = dyToValue(rect.top);
        final bottom = dyToValue(rect.bottom);
        if (top == null || bottom == null) return const [];

        final ticks = computeNiceTicks(
          bottom: bottom,
          top: top,
          targetCount: targetDivisions,
          precision: klineData.precision,
          preferredStep: _niceTickStep,
        );
        _niceTickStep = ticks.step > 0 ? ticks.step : null;
        return [for (final value in ticks.values) valueToDy(value)];
    }
  }

  /// 按 [mode] 产出纵向网格线的 dx 序列, **含两端**。
  ///
  /// `nice` 退化为 `count`: 竖线是几何参考线, 按值取整会让网格随数据漂移。
  @protected
  List<double> resolveVerticalDxs(GridTickMode mode, {Rect? bounds}) {
    final rect = bounds ?? drawableRect;
    switch (mode) {
      case GridCountTickMode(:final divisions):
        return dividedPositions(divisions, start: rect.left, length: rect.width);
      case GridSizeTickMode(:final spacing):
        return spacedPositions(spacing, start: rect.left, length: rect.width);
      case GridNiceTickMode(:final targetDivisions):
        assert(false, '竖线不支持 nice: 已退化为 count($targetDivisions)。');
        return dividedPositions(targetDivisions, start: rect.left, length: rect.width);
    }
  }

  // ---- 画: 只消费已算好的位置 ----

  /// 网格线按调用传入的 [LineConfig] 取样式, 走 `paintSegmentsWith`: 样式与上一帧相等时复用 Paint。
  late final _horizontalGridLines = own(LinePainter());
  late final _verticalGridLines = own(LinePainter());

  /// 画横向网格线。[line] 为 null 则不画; 自动跳过与 [bounds] 顶/底重合的位置。
  @protected
  void paintHorizontalGridLines(
    Canvas canvas, {
    required Iterable<double> dys,
    LineConfig? line,
    Rect? bounds,
  }) {
    final style = line?.toLineStyle(themeColor: theme.gridLineColor);
    if (style == null) return;
    final rect = bounds ?? drawableRect;
    final segments = [
      for (final dy in dys)
        if (dy != rect.top && dy != rect.bottom) ...[Offset(rect.left, dy), Offset(rect.right, dy)],
    ];
    _horizontalGridLines.paintSegmentsWith(canvas, segments, style, shaderRect: rect);
  }

  /// 画纵向网格线。[line] 为 null 则不画; 自动跳过与 [bounds] 左/右重合的位置。
  @protected
  void paintVerticalGridLines(
    Canvas canvas, {
    required Iterable<double> dxs,
    LineConfig? line,
    Rect? bounds,
  }) {
    final style = line?.toLineStyle(themeColor: theme.gridLineColor);
    if (style == null) return;
    final rect = bounds ?? drawableRect;
    final segments = [
      for (final dx in dxs)
        if (dx != rect.left && dx != rect.right) ...[Offset(dx, rect.top), Offset(dx, rect.bottom)],
    ];
    _verticalGridLines.paintSegmentsWith(canvas, segments, style, shaderRect: rect);
  }

  /// 同屏刻度不超过 16 个; [formatTicksValue] 是本对象固定的格式器, key 取 (value, precision) 即可。
  late final _yAxisTicks = own(
    LabelPainter(capacity: 16, style: () => gridConfig.ticksText.toLabelStyle(textColor: theme.ticksTextColor)),
  );

  /// 画 Y 轴刻度文本, 返回本次文本的最大宽度(未画任何文本时为 0)。
  ///
  /// [showTopTick] / [showBottomTick] 控制是否绘制落在 [drawableRect] 顶/底边的刻度文本。
  /// 边框上的文本由 [drawableRect] 夹取推入可见区。
  ///
  /// [yAxisSide] 只接受 left 与 right: 右侧刻度贴 [chartRect] 右边缘; 左侧刻度贴 [drawableRect]
  /// 左边缘, 落在 padding.left 留白内。
  ///
  /// 返回宽度供编排层设定 zoom 滑竿热区。
  @protected
  double paintYAxisTickLabels(
    Canvas canvas, {
    required Iterable<double> dys,
    required int precision,
    bool showTopTick = false,
    bool showBottomTick = true,
    AxisDirection yAxisSide = AxisDirection.right,
  }) {
    if (minMax.isZero) return 0;

    final isLeft = yAxisSide == AxisDirection.left;
    final rect = drawableRect;
    final dx = isLeft ? rect.left : chartRect.right;
    final align = isLeft ? Alignment.bottomLeft : Alignment.bottomRight;
    double maxWidth = 0;
    for (final dy in dys) {
      if (!showTopTick && dy == rect.top) continue;
      if (!showBottomTick && dy == rect.bottom) continue;

      final value = dyToValue(dy);
      if (value == null) continue;

      // 画在刻度线之上。
      final label = _yAxisTicks.paint(
        canvas,
        (value, precision),
        build: () => formatTicksValue(value, precision: precision),
        anchor: Offset(dx, dy),
        align: align,
        bounds: rect,
      );
      if (label.width > maxWidth) maxWidth = label.width;
    }
    return maxWidth;
  }

  /// 如果要定制格式化刻度值. 在PaintObject中覆写此方法.
  @protected
  String formatTicksValue(double value, {required int precision}) {
    return formatPrice(
      value.d,
      precision: precision,
      cutInvalidZero: false,
      defIfZero: '0.00',
    );
  }

  late final _crossTick = own(LabelPainter());

  /// onCross时, 绘制Y轴上的刻度值; [yAxisSide] 为 left 时贴左缘, 否则贴右缘。
  @protected
  Size? paintYAxisTicksOnCross(
    Canvas canvas,
    Offset offset, {
    required int precision,
    Color? textColor,
    Color? bgColor,
    Color? borderColor,
    AxisDirection yAxisSide = AxisDirection.right,
  }) {
    // 只在 dy 落在本窗格时画刻度。
    final value = dyToValue(offset.dy, check: true);
    if (value == null) return null;

    final isLeft = yAxisSide == AxisDirection.left;
    // 颜色由调用方逐帧指定, 走 paintWith 按值比较。
    final label = _crossTick.paintWith(
      canvas,
      (value, precision),
      crossConfig.ticksText.toLabelStyle(
        textColor: textColor ?? theme.crossTextColor,
        backgroundColor: bgColor ?? theme.crossTextBg,
        borderColor: borderColor,
      ),
      build: () => formatTicksValueOnCross(value, precision: precision),
      anchor: isLeft
          ? Offset(drawableRect.left + crossConfig.spacing, offset.dy)
          : Offset(chartRect.right - crossConfig.spacing, offset.dy),
      align: isLeft ? Alignment.centerLeft : Alignment.centerRight,
      bounds: drawableRect,
    );
    return label.size;
  }

  @protected
  String formatTicksValueOnCross(double value, {required int precision}) {
    return formatPrice(
      value.d,
      precision: precision,
      cutInvalidZero: false,
      defIfZero: '0.00',
    );
  }
}

/// 绘制基于蜡烛数据的图表能力。
mixin PaintCandleChartMixin<T extends Indicator> on PaintObject<T> {
  /// 上涨与下跌蜡烛各一个批次, 各自一种颜色。
  late final _longBars = own(_CandleBatch());
  late final _shortBars = own(_CandleBatch());

  /// 绘制柱状蜡烛（实心、空心、涨跌空心与 OHLC 美国线）, 只画下标区间 [start, end) 内的蜡烛。
  ///
  /// [wickWidth] 是实心与空心蜡烛的影线线宽, 不超过蜡烛宽度的一半, 窄蜡烛的影线才与实体分得出粗细;
  /// 不大于 0 时不画影线(画笔线宽 0 在 Flutter 里是 hairline, 不是不画)。实心实体的宽度是 candleWidth,
  /// 空心实体边框固定 1(窄蜡烛下同样不超过一半), OHLC 的竖线与开收短线固定 1, 它们都不受 [wickWidth] 影响; OHLC 总宽为 candleWidth。
  /// [latest] 非空时代替最新一根蜡烛的数据绘制, 如过渡动画的中间值。
  void paintBarChart(
    Canvas canvas, {
    required int start,
    required int end,
    required ChartBarStyle style,
    double wickWidth = 1,
    FlexiCandleModel? latest,
  }) {
    if (!klineData.checkStartAndEnd(start, end)) return;
    final isOhlc = style == ChartBarStyle.ohlc;
    final hollowLong = style.isHollowUp;
    final hollowShort = style.isHollowDown;
    // OHLC 借用影线的缓冲与画笔, 线宽固定 1。
    final wick = isOhlc ? 1.0 : math.min(wickWidth, candleWidth * 0.5);
    final showWick = wick > 0;
    final border = math.min(1.0, candleWidth * 0.5);
    // OHLC 开收短线的长度: 一根美国线总宽为 candleWidth, 相邻两根之间留出蜡烛间距。
    final tick = candleWidth * 0.5;
    // 空心实体边框中线的半宽, 使边框外沿正好是 candleWidth, 与实心实体等宽。
    final hollowHalf = (candleWidth - border) * 0.5;

    final last = klineData.length - 1;
    for (var i = start; i < end; i++) {
      final m = latest != null && i == last ? latest : klineData[i];
      final isLong = m.close >= m.open;
      final bars = isLong ? _longBars : _shortBars;
      final dx = indexToDx(i);
      final high = valueToDy(m.high);
      final low = valueToDy(m.low);
      final (open, close) = ensureMinDistance(valueToDy(m.open), valueToDy(m.close));

      if (isOhlc) {
        bars.wicks
          ..addSegment(dx, high, dx, low)
          ..addSegment(dx - tick, open, dx, open)
          ..addSegment(dx + tick, close, dx, close);
      } else if (isLong ? hollowLong : hollowShort) {
        // 影线只画到实体边缘, 不穿过边框。
        final top = math.min(open, close);
        final bottom = math.max(open, close);
        if (showWick) {
          bars.wicks.addSegment(dx, high, dx, top);
          if (low > bottom) bars.wicks.addSegment(dx, low, dx, bottom);
        }
        bars.addHollowBody(Rect.fromLTRB(dx - hollowHalf, top, dx + hollowHalf, bottom));
      } else {
        if (showWick) bars.wicks.addSegment(dx, high, dx, low);
        bars.bodies.addSegment(dx, open, dx, close);
      }
    }

    final long = _longBars..setPaints(longColor, wickWidth: wick, borderWidth: border, bodyWidth: candleWidth);
    final short = _shortBars..setPaints(shortColor, wickWidth: wick, borderWidth: border, bodyWidth: candleWidth);
    // 按几何分层而非按颜色: 实体盖住任何穿过它的影线(含相邻异色蜡烛的粗影线), 空心边框在最上层。
    long.flushWicks(canvas);
    short.flushWicks(canvas);
    long.flushBodies(canvas);
    short.flushBodies(canvas);
    long.flushHollowBodies(canvas);
    short.flushHollowBodies(canvas);
  }

  /// 下标区间 [start, end) 的收盘价折线图, [line] 画在 [fill] 之上; 渐变铺在 [chartRect] 上, 折线越过其顶边时铺到最高点。
  ///
  /// 线与填充的样式由调用方持有的 Painter 决定; [style] 决定填充的底边与分色:
  /// - [ChartLineStyle.normal]: 填充折线向下投影的区域, 底边取 chart 底边与最低点中更低的那个。
  /// - [ChartLineStyle.updown]: 以最新价为分界, 上方按样式的上方着色、下方按下方着色(如 `LineStyle.belowColor`),
  ///   填充折线与最新价水平线之间的区域。
  ///
  /// [latest] 同 [paintBarChart], 涨跌线图的分界也取它的收盘价。
  void paintLineChart(
    Canvas canvas, {
    required int start,
    required int end,
    required ChartLineStyle style,
    required LinePainter line,
    AreaPainter? fill,
    FlexiCandleModel? latest,
  }) {
    // 区间来自调用方, 不受绘制入口担保, 故校验。
    if (!klineData.checkStartAndEnd(start, end)) return;
    final last = klineData.length - 1;
    final latestClose = (latest ?? klineData[last]).close;
    final points = List.generate(end - start, (k) {
      final i = start + k;
      return Offset(indexToDx(i), valueToDy(i == last ? latestClose : klineData[i].close));
    }, growable: false);
    switch (style) {
      case ChartLineStyle.normal:
        if (fill != null) {
          var baseline = chartRect.bottom;
          var top = chartRect.top;
          for (final point in points) {
            baseline = math.max(baseline, point.dy);
            top = math.min(top, point.dy);
          }
          // 折线越过 chart 顶边时(Y 区间平滑中滞后), 渐变随之铺到最高点, 否则 decal 渐变在顶边之上是透明的。
          final shaderRect = Rect.fromLTRB(chartRect.left, top, chartRect.right, chartRect.bottom);
          fill.paintToBaseline(canvas, points, baseline, shaderRect: shaderRect);
        }
        line.paint(canvas, points, shaderRect: chartRect);
      case ChartLineStyle.updown:
        final split = valueToDy(latestClose);
        fill?.paintToBaseline(canvas, points, split, split: split, shaderRect: chartRect);
        line.paint(canvas, points, split: split, shaderRect: chartRect);
    }
  }
}

/// 同色蜡烛的一帧批次: 逐根攒几何, 每类几何一次绘制, 缓冲与画笔跨帧复用。
final class _CandleBatch implements PaintResource {
  /// 影线与 OHLC 开收短线。
  final wicks = PointBuffer();

  /// 实心实体: 沿中线从开盘到收盘的线段, 以实体宽度为线宽画出。
  final bodies = PointBuffer();

  /// 空心实体的边框; Path 没有廉价的判空, 用 [_hasHollow] 跳过空绘制。
  final _hollowBodies = Path();
  bool _hasHollow = false;

  /// 影线与 OHLC 的竖线、开收短线。
  final _wickPaint = Paint()..style = PaintingStyle.stroke;

  final _borderPaint = Paint()..style = PaintingStyle.stroke;

  /// 端帽保持 butt, 否则实体两端各外延半个线宽。
  final _bodyPaint = Paint()..style = PaintingStyle.stroke;

  void addHollowBody(Rect body) {
    _hollowBodies.addRect(body);
    _hasHollow = true;
  }

  /// 本帧的颜色与线宽, 在各 flush 之前设置。
  void setPaints(
    Color color, {
    required double wickWidth,
    required double borderWidth,
    required double bodyWidth,
  }) {
    _wickPaint
      ..color = color
      ..strokeWidth = wickWidth;
    _borderPaint
      ..color = color
      ..strokeWidth = borderWidth;
    _bodyPaint
      ..color = color
      ..strokeWidth = bodyWidth;
  }

  /// 三类几何分开提交并各自清空, 由调用方决定涨跌两批之间的层级。
  void flushWicks(Canvas canvas) => wicks.flush(canvas, ui.PointMode.lines, _wickPaint);

  void flushBodies(Canvas canvas) => bodies.flush(canvas, ui.PointMode.lines, _bodyPaint);

  void flushHollowBodies(Canvas canvas) {
    if (!_hasHollow) return;
    canvas.drawPath(_hollowBodies, _borderPaint);
    _clearHollow();
  }

  void _clearHollow() {
    _hollowBodies.reset();
    _hasHollow = false;
  }

  @override
  void reset() {
    wicks.reset();
    bodies.reset();
    _clearHollow();
  }

  @override
  void dispose() {
    wicks.dispose();
    bodies.dispose();
    _clearHollow();
  }
}
