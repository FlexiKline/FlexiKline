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

part of 'core.dart';

/// 负责绘制蜡烛图以及相关指标图
mixin ChartBinding on KlineBindingBase, SettingBinding, StateBinding {
  @override
  void init() {
    super.init();
    logd('init chart');
  }

  @override
  void initState() {
    super.initState();
    logd('initState chart');
  }

  @override
  void dispose() {
    cancelPaintObjectDrag();
    super.dispose();
    logd('dispose chart');
    _repaintChart.dispose();
    _isChartStartZoom.dispose();
    _chartZoomSlideBarRect.dispose();
  }

  @override
  void onThemeChanged([covariant IFlexiKlineTheme? oldTheme]) {
    super.onThemeChanged(oldTheme);
    if (!isMounted) return;
    for (final paintObject in [mainPaintObject, ...subPaintObjects]) {
      paintObject.doDidChangeTheme();
    }
    // 主题可换字体与字号, 已收敛的滑竿宽度不再可信, 清零让它下一帧重新收敛。
    _chartZoomSlideBarRect.value = Rect.zero;
  }

  @override
  void onKlineSpecChanged(KlineSpec oldSpec) {
    super.onKlineSpecChanged(oldSpec);
    // 仅 symbol/interval（spec.key）变化才通知 external 重载业务数据。
    if (klineData.spec.key != oldSpec.key) {
      cancelPaintObjectDrag();
      _paintObjectManager.notifySpecChanged(oldSpec);
    }
    // 换标的才交还 Y 轴: 另一个标的的价格区间没有意义。换周期不退出——同一标的的同一段
    // 价格, 用户调过的视野应当保留。判据必须是 symbol 而非 spec.key, 后者把 interval
    // 一起编码, 用它会把换周期误判成换标的。
    if (isMounted && klineData.spec.symbol != oldSpec.symbol) {
      // 滑竿宽度同理: 价格量级与精度都可能变, 沿用上一个标的的宽度会让热区宽出一截、盖住图表。
      _chartZoomSlideBarRect.value = Rect.zero;
      exitChartZoom();
    }
  }

  final ValueNotifier<int> _repaintChart = ValueNotifier(0);
  final _isChartStartZoom = ValueNotifier<bool>(false);
  final _chartZoomSlideBarRect = ValueNotifier(Rect.zero);

  Listenable get repaintChart => _repaintChart;
  void _markRepaintChart() {
    _repaintChart.value++;
  }

  ValueListenable<bool> get isChartZoomingListenable => _isChartStartZoom;

  @override
  bool get isChartZooming => isChartZoomingListenable.value;

  ValueListenable<Rect> get chartZoomSlideBarRectListenable {
    return _chartZoomSlideBarRect;
  }

  @override
  Rect get chartZoomSlideBarRect => _chartZoomSlideBarRect.value;

  /// 本帧主区竖线的 dx 序列, 由 [MainPaintObject.gridVerticalDxs] 持有。
  ///
  /// 只转发, 不缓存: 编排每帧重写它, 缓存一份只会多一个可能过期的副本。
  @override
  List<double> get gridVerticalDxs => mainPaintObject.gridVerticalDxs;

  /// 转发 [CandleBasePaintObject.latestPriceLabelWidth]。
  @override
  double get latestPriceLabelWidth => candlePaintObject.latestPriceLabelWidth;

  /// 下一帧待失效的绘制几何(各 pane 的 Rect); 几何失效蕴含区间失效.
  bool _geometryDirty = false;

  /// 下一帧待重算的可见区间: 可见 start/end 没变而数据或偏移变了时由调用方置位.
  bool _rangeDirty = false;

  /// 上一个追随帧的时间戳; 没有区间在追随时为 null, 下一次追随从一帧的标称间隔起算。
  Duration? _lastYAxisFollowFrame;

  bool _yAxisFollowing = false;

  /// 本帧之后已排了一次追随重绘, 同一帧内不重复排。
  bool _yAxisFollowRepaintScheduled = false;

  /// 自动适配的 Y 轴区间(主区或任一副区)是否还在追随真实值。
  @visibleForTesting
  bool get isYAxisFollowing => _yAxisFollowing;

  /// 本帧 Y 轴区间向真实值走的比例, 见 [SettingConfig.yAxisSmoothTime]。
  ///
  /// 按帧时间戳计算经过的时间; 不在帧内(测试直接调用绘制)或刚开始追随时按一帧的标称间隔算,
  /// 标称间隔每次实时读屏幕刷新率, 冷启动后切到高刷也能跟上。
  /// 单帧最多按 100ms 计, 长时间卡顿后不至于一步跳到底。
  double _resolveYAxisFollowFactor() {
    final binding = SchedulerBinding.instance;
    final now = binding.schedulerPhase == SchedulerPhase.idle ? null : binding.currentFrameTimeStamp;
    final last = _lastYAxisFollowFrame;
    _lastYAxisFollowFrame = now;
    final elapsedMs = now != null && last != null
        ? (now - last).inMicroseconds / 1000
        : 1000 / _displayRefreshRate(binding);
    return yAxisFollowFactor(math.min(elapsedMs, 100), settingConfig.yAxisSmoothTime);
  }

  /// 没有可用视图或平台未上报刷新率(为 0)时按 60Hz 算。
  static double _displayRefreshRate(SchedulerBinding binding) {
    final views = binding.platformDispatcher.views;
    final rate = views.isEmpty ? 0.0 : views.first.display.refreshRate;
    return rate > 0 ? rate : 60;
  }

  /// 区间还在追随时, 帧后请求下一帧重绘: 手指静止、抬手后与惯性结束后都没有别的重绘来源。
  ///
  /// 走帧后回调而不是 Ticker: 绘制停下(图表离屏、数据未就绪)时链条自然断开, 不留常驻的帧回调。
  void _scheduleYAxisFollow(bool following) {
    _yAxisFollowing = following;
    if (!following) {
      _lastYAxisFollowFrame = null;
      return;
    }
    if (_yAxisFollowRepaintScheduled) return;
    _yAxisFollowRepaintScheduled = true;
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((_) {
      _yAxisFollowRepaintScheduled = false;
      if (isMounted && _yAxisFollowing) markRepaintChart();
    });
    // 在帧内绘制时本帧收尾就会执行回调; 不在帧内时(直接调用绘制)要排一帧回调才会执行。
    binding.ensureVisualUpdate();
  }

  /// 主区裁剪区域。区间追随期间延伸到紧贴主区下方的时间轴: 新进入视野的极值在区间追上前
  /// 会越过主区下缘, 让它短暂压在时间轴上, 而不是被切掉或画进副区。
  Rect _mainClipRect({required bool following}) {
    if (!following) return mainRect;
    final time = timeRect;
    if ((time.top - mainRect.bottom).abs() > precisionError || time.height <= 0) return mainRect;
    return mainRect.expandToInclude(time);
  }

  /// 触发重绘蜡烛线.
  @override
  void markRepaintChart({bool geometry = false, bool range = false}) {
    _geometryDirty = _geometryDirty || geometry;
    _rangeDirty = _rangeDirty || range || geometry;
    _markRepaintChart();
  }

  @override
  void requestRepaint() => markRepaintChart();

  void paintChart(Canvas canvas, Size size) {
    if (!isMounted) return;

    // 先算区间再校验: 校验放在前面只能验到上一帧的旧值。
    // 时间线事件的 finishSync 都放在 finally 里: 被包住的调用抛异常时, 事件仍然配对。
    if (kProfileMode) FlutterTimeline.startSync('Flexi-ChartRange');
    try {
      calculatePaintChartRange();
    } finally {
      if (kProfileMode) FlutterTimeline.finishSync();
    }

    if (!klineData.canPaintChart) {
      // 数据未就绪时只画网格(nice 退化为 count, 刻度文本不画)与各指标的占位内容。
      // 副区 paneIndex 尚未分配, 其 drawableRect 是主区区域(见 paintGridLines 契约的 warning)。
      // 主区先于副区: 副区要对齐的 dx 由主区产出, 经 [gridVerticalDxs] 只读。
      // 占位跟在本 pane 网格线之后, 与正常态 doPaintChart 的内部顺序一致。
      mainPaintObject.doPaintGridLines(canvas, size);
      mainPaintObject.doPaintPlaceholder(canvas, size);
      for (final paintObject in subPaintObjects) {
        if (paintObject.height <= 0) continue;
        paintObject.doPaintGridLines(canvas, size);
        paintObject.doPaintPlaceholder(canvas, size);
      }
      logd('chartBinding paintChart data is being prepared!');
      _scheduleYAxisFollow(false);
      return;
    }

    beginRevealIfPending();

    int paneIndex = mainPaneIndex;

    /// overlay 是否允许绘制在主图 rect 之外
    final allowOverlayOutsideMainRect = settingConfig.allowOverlayOutsideMainRect;

    // 缩放态下主区不追随: 区间由用户接管, 不做插值; 副区照常追随。
    final followFactor = _resolveYAxisFollowFactor();
    if (kProfileMode) FlutterTimeline.startSync('Flexi-UpdateMinMax');
    try {
      mainPaintObject.doUpdateVisibleMinMax(
        paneIndex++,
        start: klineData.start,
        end: klineData.end,
        geometry: _geometryDirty,
        range: _rangeDirty,
        followFactor: followFactor,
      );
    } finally {
      if (kProfileMode) FlutterTimeline.finishSync();
    }
    var following = mainPaintObject.isFollowingMinMax;

    try {
      /// 保存画布状态
      canvas.save();
      canvas.clipRect(_mainClipRect(following: following));

      if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintMain');
      try {
        final tipsAreaHeight = mainPaintObject.tipsAreaHeight;
        // 热区宽度来自本帧刻度文本的实测宽度, 所以紧跟主区那一趟。
        final maxTickWidth = mainPaintObject.doPaintChart(canvas, size, progress: revealProgress);
        _syncChartZoomSlideBarRect(maxTickWidth, mainPaintObject.yAxisSide);
        repaintChartIfTipsAreaChanged(tipsAreaHeight);

        if (!allowOverlayOutsideMainRect) {
          mainPaintObject.doPaintOverlay(canvas, size);
        }
      } finally {
        if (kProfileMode) FlutterTimeline.finishSync();
      }
    } finally {
      /// 恢复画布状态
      canvas.restore();
    }

    for (final paintObject in subPaintObjects) {
      /// 更新副区指标可见区间状态.
      if (kProfileMode) FlutterTimeline.startSync('Flexi-UpdateMinMax');
      try {
        paintObject.doUpdateVisibleMinMax(
          paneIndex++,
          start: klineData.start,
          end: klineData.end,
          geometry: _geometryDirty,
          range: _rangeDirty,
          followFactor: followFactor,
        );
      } finally {
        if (kProfileMode) FlutterTimeline.finishSync();
      }
      following = following || paintObject.isFollowingMinMax;

      // 高度为 0 的 pane 没有绘制区域(如隐藏的时间轴), 只参与布局与区间计算。
      if (paintObject.height <= 0) continue;

      /// 绘制副区的指标图。网格线是它的第一步, 此刻 paneIndex 已分配, 副区读到的
      /// drawableRect 才是本 pane 的区域。
      if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintSub');
      try {
        paintObject.doPaintChart(canvas, size, progress: revealProgress);

        paintObject.doPaintOverlay(canvas, size);
      } finally {
        if (kProfileMode) FlutterTimeline.finishSync();
      }
    }

    if (allowOverlayOutsideMainRect) {
      if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintMain');
      try {
        mainPaintObject.doPaintOverlay(canvas, size);
      } finally {
        if (kProfileMode) FlutterTimeline.finishSync();
      }
    }

    _geometryDirty = false;
    _rangeDirty = false;
    _scheduleYAxisFollow(following);
  }

  /// 惯性平移前检查是否需要加载更多
  /// [panDistance] 惯性平移距离, [panDuration] 惯性时长(ms)
  /// 越过 loadMore 阈值 → [KlineLoadingState.loadMore](静默预加载)
  /// 越过 max → [KlineLoadingState.loadingMore](展示 loading)
  void checkAndLoadMoreCandlesWhenPanEnd({
    double? panDistance,
    int? panDuration,
  }) {
    final oldState = klineData.loadingState;
    if (oldState == KlineLoadingState.initLoading) {
      logw('checkAndLoadMoreCandlesWhenPanEnd currently in init, no loadMore');
      return;
    }

    panDistance ??= 0;
    // 计算提前触发LoadMore的偏移量
    final loadMoreDistanceOffset =
        gestureConfig.loadMoreWhenNoEnoughDistance ?? gestureConfig.loadMoreWhenNoEnoughCandles * candleActualWidth;

    logd(
      'checkAndLoadMoreCandlesWhenPanEnd(panDistance:$panDistance, panDuration:$panDuration) => length:${klineData.length}, paintDxOffset:$paintDxOffset, maxPaintDxOffset:$maxPaintDxOffset, loadMoreDistanceOffset:$loadMoreDistanceOffset',
    );

    final destination = paintDxOffset + panDistance;
    final loadMoreMinPaintDxOffset = maxPaintDxOffset - loadMoreDistanceOffset;

    KlineLoadingState newState;
    if (destination > loadMoreMinPaintDxOffset) {
      if (destination >= maxPaintDxOffset) {
        newState = KlineLoadingState.loadingMore;
      } else {
        newState = KlineLoadingState.loadMore;
      }
    } else if (oldState.isLoadMore) {
      newState = KlineLoadingState.loadMore;
    } else {
      newState = KlineLoadingState.none;
    }

    klineData.updateState(state: newState);
    logd('checkAndLoadMoreCandlesWhenPanEnd new loading state:$newState');

    if (newState == KlineLoadingState.loadingMore && panDuration != null) {
      Future.delayed(
        // Duration(milliseconds: panDuration),
        Duration.zero,
        _notifyLoadingState,
      );
    } else {
      _notifyLoadingState();
    }

    if (!oldState.isLoadMore && newState.isLoadMore) {
      dispatchInteractionEvent(FlexiKlineEventType.loadMoreHistory, {'length': klineData.length});
      if (settingConfig.autoLoadMoreData) {
        onLoadMoreCandles?.call(klineData.getLoadMoreSpec());
      }
    }
  }

  /// 从 [position] 起手的拖动是否平移价格区间：Y 轴已由用户接管，且起手点在主区内。
  ///
  /// 副区与时间轴起手的拖动只平移蜡烛。
  bool canShiftZoomPrice(Offset position) => isChartZooming && mainRect.include(position);

  /// 有结束事件的连续平移: 按帧间位移增量移动图表。
  ///
  /// [delta] 是本帧相对上一帧的位移, 由手势层的 session 差分得出 —— 帧间增量的基准属于
  /// 一轮手势, 只有手势层知道它何时开始与结束。无结束事件的离散平移走 [onChartPanStep],
  /// 两者的分工判据是有没有结束事件, 不是量纲(见该方法注释)。
  void onChartMove(Offset delta) {
    if (delta == Offset.zero) return;

    bool changed = _setPaintDxOffset(paintDxOffset + delta.dx);

    // 消费 dy 的条件是「Y 轴已由用户接管」这个模型状态, 而不是手势类型或输入设备: 自动模式
    // 下纵向位移对图表没有意义, 缩放态下它平移价格区间。守卫放在这里而非手势层, 于是同一条
    // 平移路径在两种模式、所有输入设备下都成立。
    if (isChartZooming && delta.dy != 0) {
      changed = _shiftZoomMinMaxByDy(delta.dy) || changed;
    }

    if (changed) {
      markRepaintChart();
      markRepaintDraw();
    }
  }

  /// 按像素位移平移主区可见价格区间; 跨度不变, 加法可精确累加。
  ///
  /// 向下拖动(dyDelta > 0)时区间上移——`valueToDy` 里固定价格的 dy 要增大, 需 min 增大。
  bool _shiftZoomMinMaxByDy(double dyDelta) {
    final object = mainPaintObject;
    final factor = object.dyFactor;
    if (factor <= 0 || !factor.isFinite) return false;

    final priceDelta = dyDelta / factor;
    if (priceDelta == 0 || !priceDelta.isFinite) return false;

    final next = object.minMax.clone();
    next.shift(priceDelta);
    object.setZoomMinMax(next);
    return true;
  }

  /// 平移结束(包括惯性平移完成后), 触发一次区间重算并派发平移事件。
  ///
  /// 不打断 Y 轴追随: 区间按 [SettingConfig.yAxisSmoothTime] 继续收敛到真实值, 抬手不跳。
  void onChartPanEnd() {
    logd('onChartPanEnd');
    markRepaintChart(range: true);
    dispatchInteractionEvent(FlexiKlineEventType.pan);
  }

  /// signal 通道(横向滚轮、Web 触控板双指横滑)的一次性横向平移: 每个事件自成一段。
  ///
  /// 与 [onChartMove] 的分工在于有没有结束事件: 后者留 loadMore 给手势层在 [onChartPanEnd] 后调,
  /// signal 无结束事件, 检查收在这里。
  ///
  /// 返回 [paintDxOffset] 是否变化; 调用方据此跳过 Cross 重吸附。
  bool onChartPanStep(double dxDelta) {
    if (!dxDelta.isFinite || dxDelta == 0) return false;

    final changed = _setPaintDxOffset(paintDxOffset + dxDelta);
    if (changed) {
      markRepaintChart();
      markRepaintDraw();
    }

    // 不按 [changed] 收窄: 贴在历史边界上继续左滑恰恰是最该加载的时刻, 那时 offset 已被夹住
    // 不变; 反向滑离阈值区也要走一遍, 否则 loading 状态退不回 none。
    checkAndLoadMoreCandlesWhenPanEnd();
    return changed;
  }

  /// X 轴缩放: 按**累积比例的帧间增量**调整蜡烛宽度。
  ///
  /// 输入是「相对手势起点的累积比例」的连续流, 调用方差分后传入本帧增量。双指捏合与桌面
  /// 触控板 `PointerPanZoom` 走这条 —— 判据是口径而非设备: 同一块触控板在 Web 上给出的是
  /// 单次比值, 那边走 [onChartScaleTo]。
  ///
  /// 增量口径下不需要方向短路: 已在界上还继续同向时 clamp 使宽度不变, 由下面的等值检查
  /// 拦住; 而按累积比例判方向会在「累积放大后开始收拢」的第一帧误挡反向缩放。
  ///
  /// [position] 缺省取 [GestureConfig.scalePosition]; [focalDx] 是缩放焦点的横坐标, 只在
  /// [ScalePosition.auto] 时作为锚点, 缺省取主图中心。
  void onChartScaleBy(
    double scaleDelta, {
    ScalePosition? position,
    double? focalDx,
  }) {
    if (!gestureConfig.enableScale) return;
    _applyCandleWidth(
      candleWidth + scaleDelta * gestureConfig.scaleSpeed,
      anchorDx: _scaleAnchorDx(position, focalDx),
    );
  }

  /// X 轴缩放: 按**单次比值倍率**调整蜡烛宽度。
  ///
  /// 输入是「本次事件的独立比值」, 每个事件自成一次完整缩放。滚轮(`exp(-dy/signalScaleFactor)`
  /// 产出)与 Web 触控板 `PointerScaleEvent` 走这条。[position] 与 [focalDx] 同 [onChartScaleBy]。
  void onChartScaleTo(
    double factor, {
    ScalePosition? position,
    double? focalDx,
  }) {
    if (!gestureConfig.enableScale) return;
    _applyCandleWidth(
      candleWidth * factor,
      anchorDx: _scaleAnchorDx(position, focalDx),
    );
  }

  /// 缩放锚点的横坐标: 锚点下的内容在缩放前后保持不动。
  double _scaleAnchorDx(ScalePosition? position, double? focalDx) {
    return switch (position ?? gestureConfig.scalePosition) {
      ScalePosition.auto => focalDx ?? mainChartRect.center.dx,
      ScalePosition.left => mainChartLeft,
      ScalePosition.middle => mainChartRect.center.dx,
      // 最新蜡烛在屏内时锚定它的右缘, 右侧空白随之不变。
      ScalePosition.right => mainChartRight + math.min(paintDxOffset, 0),
    };
  }

  /// 两条缩放链共用的应用点: 夹取目标宽度, 并让 [anchorDx] 下的内容保持不动。
  ///
  /// 收敛成一个方法而不是让两条链各写一遍, 是为了让「界与锚定行为一致」成为结构保证。
  void _applyCandleWidth(double target, {required double anchorDx}) {
    final newWidth = target.clamp(candleMinWidth, candleMaxWidth);
    if (newWidth == candleWidth) return;

    final oldActualWidth = candleActualWidth;
    _setCandleWidth(newWidth);
    // 间距可能按宽度派生, 比例要取更新宽度之后的实际宽度。
    final scaleFactor = candleActualWidth / oldActualWidth;

    // [paintDxOffset] 是最新蜡烛右缘越过主图右缘的距离; 锚点到最新蜡烛右缘的距离随蜡烛
    // 实际宽度等比伸缩, 锚点下的内容即保持不动。
    final anchorToRight = mainChartRight - anchorDx;
    final newDxOffset = (anchorToRight + paintDxOffset) * scaleFactor - anchorToRight;

    _setPaintDxOffset(newDxOffset);

    markRepaintChart();
    markRepaintDraw();
  }

  // 蜡烛图缩放结束
  void onChartScaleEnd() {
    _setCandleWidth(candleWidth, sync: true);
    dispatchInteractionEvent(FlexiKlineEventType.scale, {'candleWidth': candleWidth});
  }

  /// 退出指标图的缩放, Y 轴交还给可见数据自动适配。
  ///
  /// [isChartZooming] 置 false 的唯一入口 —— 它与清除缩放区间是同一件事, 不能分开发生,
  /// 否则会留下「按钮已消失、Y 轴仍锁着」的失同步状态。
  void exitChartZoom() {
    _isChartStartZoom.value = false;
    _zoomFactor = 1.0;
    _endChartZoomSession();
    // 没有缩放区间可清就没有画面变化, 直接返回省掉一次空重绘。
    if (!mainPaintObject.hasZoomMinMax) return;
    mainPaintObject.clearZoomMinMax();
    markRepaintChart(range: true);
    markRepaintDraw();
  }

  /// 触摸端本轮 zoom 手势的锚点: 按下时的区间快照、手指距主图区底部的距离、按下时的累计倍率。
  ///
  /// 三者同生同灭, 打包成 record: 非空即代表「本轮可以缩放」。
  /// 每帧基于快照重算而不逐帧累乘 —— 累乘会随事件合并漂移, 也表达不了「拖回起点即还原」。
  ({MinMax minMax, double distanceFromBottom, double factor})? _chartZoomAnchor;

  /// 可见价格跨度相对「用户接管 Y 轴那一刻的自动跨度」的倍率, [exitChartZoom] 归 1。
  ///
  /// 界只读这个账本, 不读实时区间: 后者无论在哪个时刻读都可能已被缩过(触摸先缩、滚轮后缩
  /// 就会), 那正是基准污染的来源。缩放态下平移不改跨度, 所以倍率与跨度互为常数倍。
  double _zoomFactor = 1.0;

  /// 本轮已应用的缩放系数, 用于跳过重复的同系数更新。
  ///
  /// 不能改成「系数接近 1 就跳过」: 快照口径下 `coeff == 1` 恰恰表示「手指回到起点、
  /// 区间应还原为快照」, 跳过会把上一帧的区间留下。
  double? _chartZoomAppliedCoeff;

  void _endChartZoomSession() {
    _chartZoomAnchor = null;
    _chartZoomAppliedCoeff = null;
  }

  double _clampZoomFactor(double factor) {
    return factor.clamp(minZoomSpanRatio, maxZoomSpanRatio);
  }

  /// 缩放区间的唯一写入点, 触摸与非触摸共用。
  ///
  /// [from] 与 [fromFactor] 必须同源(非触摸传当前, 触摸传快照)。
  /// 越界钳制而非拒绝, 避免不动点阻塞反向输入。
  bool _applyZoomFactor(
    double target, {
    required MinMax from,
    required double fromFactor,
  }) {
    if (!target.isFinite || target <= 0) return false;
    if (from.isZero || from.isSame) return false;

    final clamped = _clampZoomFactor(target);
    final next = from.clone();
    next.scaleAroundCenter(clamped / fromFactor);

    // 有界倍率已经保证候选有限, 这里只是让唯一写入点的契约不依赖界配得是否合理。
    if (!next.isFinite) return false;

    _zoomFactor = clamped;
    mainPaintObject.setZoomMinMax(next);
    markRepaintChart();
    markRepaintDraw();
    return true;
  }

  /// 设置指标图中用于缩放操作的滑竿区域。
  ///
  /// [rect] 必须是 canvas 坐标, 与手势位置同一坐标系(主区 topLeft 恒为原点), 会被夹取到
  /// [canvasRect] 内。传入其他坐标系的矩形不会被转换、只会被夹坏 —— 判定滑竿命中的地方有
  /// 四处(落点归属、滚轮缩放、光标提示、[onChartZoomStart]), 坐标系必须在这里就对齐, 任何
  /// 单点补偿都救不回来: 落点归属在最前面, 它判不中就走不到后面。
  void setChartZoomSlideBarRect(Rect rect) {
    if (rect.isEmpty || rect.isInfinite) return;
    assert(
      rect.overlaps(mainRect),
      'chartZoomSlideBarRect must be in canvas coordinates and overlap mainRect. '
      'Got $rect, mainRect=$mainRect.',
    );
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!isMounted) return;
      _chartZoomSlideBarRect.value = rect.clampRect(canvasRect);
    });
  }

  /// 按本帧刻度文本宽度同步 zoom 滑竿热区; null 表示这帧没画文本。
  ///
  /// 宽度只增不减(热区回缩会导致「刚能拖, 现在拖不到」), 上界收敛于该 precision 最长文本;
  /// 清零点只有换标的与换主题两处。比整个 Rect: 主区高度变化时 top/height 要跟上。
  ///
  /// [GestureConfig.useCustomZoomRect] 的短路在这里而非蜡烛侧: 该矩形从哪来是 controller 配置。
  void _syncChartZoomSlideBarRect(double? maxTickWidth, AxisDirection yAxisSide) {
    if (maxTickWidth == null || gestureConfig.useCustomZoomRect) return;
    final width = math.max(chartZoomSlideBarRect.width, maxTickWidth);
    // 热区贴着刻度列: 刻度在左侧时热区从主区左边缘开始, 否则贴右边缘。
    final left = yAxisSide == AxisDirection.left ? mainRect.left : mainRect.right - width;
    final rect = Rect.fromLTWH(left, mainRect.top, width, mainRect.height);
    if (rect == chartZoomSlideBarRect) return;
    setChartZoomSlideBarRect(rect);
  }

  /// 检测是否开始指标图缩放, 命中滑竿则同时取本轮的区间快照与起点。
  ///
  /// 返回 false 时**不改** [isChartZooming]: 置 false 会在「已处于缩放态、本轮又没抓到滑竿」
  /// 时留下 `isChartZooming == false` 而缩放区间还在的失同步状态 —— 退出按钮消失、Y 轴却
  /// 锁着, 用户看不到复位入口。交还 Y 轴只有 [exitChartZoom] 一条路径。
  bool onChartZoomStart(Offset position) {
    if (!gestureConfig.enableZoom || chartZoomSlideBarRect.isEmpty) return false;
    if (!chartZoomSlideBarRect.include(position)) return false;

    final distanceFromBottom = mainChartRect.distanceFromBottom(position.dy);
    final current = mainPaintObject.minMax;
    // 取不到锚点就不算开始: 本轮缩放注定是空操作, 不该让退出按钮亮起来。
    if (distanceFromBottom == null || current.isZero) return false;

    _chartZoomAnchor = (
      minMax: current.clone(),
      distanceFromBottom: distanceFromBottom,
      factor: _zoomFactor,
    );
    _isChartStartZoom.value = true;
    return true;
  }

  /// 非触摸端(滚轮、Web 触控板捏合)的增量口径缩放: 直接对当前区间乘系数, 不需要 anchor。
  ///
  /// 无 pointer session 的设备每个事件自成一次完整手势, 累乘天然成立 —— signal 通道不节流,
  /// 每事件完整送达, 不存在丢帧漂移。
  bool onChartZoomStep(double coeff) {
    if (!gestureConfig.enableZoom) return false;
    if (!coeff.isFinite || coeff <= 0) return false;

    final target = _zoomFactor * coeff;
    // 已贴在界上还继续同向滚: 目标被夹回当前倍率, 区间不会变, 省掉一次空重绘。反向输入的
    // 目标一定落回界内, 走不到这里。快照口径不能照抄这个早退: 那里系数为 1 表示要还原为快照。
    if (_clampZoomFactor(target) == _zoomFactor && mainPaintObject.hasZoomMinMax) {
      return false;
    }

    if (!_applyZoomFactor(target, from: mainPaintObject.minMax, fromFactor: _zoomFactor)) return false;
    _isChartStartZoom.value = true;
    return true;
  }

  /// 非触摸端 Y 轴滚轮的每像素灵敏度(对数空间)。
  ///
  /// 由触摸端口径派生: 手指走完主图区高度得到 [GestureConfig.maxZoomPerGesture] 倍率,
  /// 每像素 = `ln(M) / H`。与触摸端共用一个旋钮, 避免两端手感漂移。
  double get signalZoomCoeffPerPixel {
    final height = mainChartHeight;
    if (height <= 0) return 1 / gestureConfig.signalScaleFactor;
    return math.log(gestureConfig.maxZoomPerGesture) / height;
  }

  /// 触摸端滑竿拖拽: 按手指相对起点的位移缩放可见价格区间。
  ///
  /// 系数取 TradingView price scale 口径: 「距底部距离」的比值(与主图区高度无关)。
  /// 软化项 `s = H / (M - 1)` 使比值不在贴边时除零、保住「回到起点即系数为 1」的不动点。
  /// 缩放不动点是区间中点而非手指位置。
  void onChartZoomUpdate(double dy) {
    final anchor = _chartZoomAnchor;
    if (anchor == null) return;

    final distanceFromBottom = mainChartRect.distanceFromBottom(dy);
    if (distanceFromBottom == null) return;

    final soften = mainChartHeight / (gestureConfig.maxZoomPerGesture - 1);
    final coeff = (anchor.distanceFromBottom + soften) / (distanceFromBottom + soften);
    if (_chartZoomAppliedCoeff == coeff) return;

    // 记账在写入成功之后: 候选被挡掉时若已记下系数, 用户略微回拖会因「这个系数见过」被跳过。
    if (_applyZoomFactor(anchor.factor * coeff, from: anchor.minMax, fromFactor: anchor.factor)) {
      _chartZoomAppliedCoeff = coeff;
    }
  }

  /// 结束本轮 zoom 手势。
  ///
  /// 只清会话, 不退出缩放态 —— 用户接管 Y 轴之后只有显式复位(退出按钮)才交还自动模式。
  /// 例外是本轮没有产生任何缩放(点一下滑竿就抬手): 那种情况不该留下一个需要复位的状态。
  void onChartZoomEnd() {
    dispatchInteractionEvent(FlexiKlineEventType.zoomY);
    if (mainPaintObject.hasZoomMinMax) {
      _endChartZoomSession();
      return;
    }
    exitChartZoom();
  }

  /// 按位置把点击分派给主区或副区，首个消费者终止分发。
  ///
  /// 主区子对象在几何上层叠, 顺序由 [MainPaintObject.doHandleTap] 按反向绘制顺序决定;
  /// 副区各占独立 subRect, 同一位置只可能落进一个, 因此正序遍历即可。
  ///
  /// Cross 自身的点击（tooltip 项）由 CrossBinding.onTap 在本方法之前消费, 不会到这里,
  /// 所以「PaintObject 消费点击 => 关闭 crossing」可以无条件成立。
  @override
  bool onTap(Offset position) {
    if (super.onTap(position)) return true;
    final handled = mainRect.include(position)
        ? mainPaintObject.doHandleTap(position)
        : subPaintObjects.any((object) => object.handleTap(position));
    if (handled) requestCancelCross();
    return handled;
  }

  /// PaintObject 拖动 ///

  PaintObject? _draggingObject;

  /// 是否有绘制对象正在被拖动。手势层据此短路蜡烛图平移与 cross 更新。
  bool get isPaintObjectDragging => _draggingObject != null;

  /// 询问 [position] 是否存在可拖动的绘制对象，不产生任何状态变更。
  ///
  /// 命中规则与 [onPaintObjectDragStart] 严格同源，只是不认领。
  bool hitTestPaintObjectDrag(Offset position) {
    if (_draggingObject != null) return false;
    return mainRect.include(position)
        ? mainPaintObject.doHitTestDragStart(position)
        : subPaintObjects.any((object) => object.hitTestDragStart(position));
  }

  /// 询问可绘制对象是否认领 [position] 位置发起的拖动，命中规则与 [onTap] 一致。
  bool onPaintObjectDragStart(Offset position) {
    if (_draggingObject != null) return false;
    final object = mainRect.include(position)
        ? mainPaintObject.doHandleDragStart(position)
        : subPaintObjects.firstWhereOrNull((object) => object.handleDragStart(position));
    if (object == null) return false;
    logd('onPaintObjectDragStart ${object.key} > $position');
    _draggingObject = object;
    requestCancelCross();
    return true;
  }

  void onPaintObjectDragUpdate(Offset position, Offset delta) {
    _draggingObject?.handleDragUpdate(position, delta);
  }

  void onPaintObjectDragEnd() {
    final object = _draggingObject;
    _draggingObject = null;
    object?.handleDragEnd();
    if (object != null) {
      dispatchInteractionEvent(FlexiKlineEventType.paintObjectDrag, {'key': object.key.toString()});
    }
  }

  @override
  void cancelPaintObjectDrag() {
    final object = _draggingObject;
    if (object == null) return;
    _draggingObject = null;
    object.handleDragCancel();
  }

  /// 释放 ChartBinding 对 [object] 的持有：当前只有拖动归属。
  @override
  void requestReleasePaintObject(PaintObject object) {
    super.requestReleasePaintObject(object);
    // 带对象守卫: 传入对象不是当前拖动所有者时不能误取消他人的拖动。
    if (identical(_draggingObject, object)) cancelPaintObjectDrag();
  }
}
