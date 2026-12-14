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

/// LoadMore接口
///
/// 加载[spec]指定范围内的历史数据.
typedef OnLoadMoreCandles = Future<void> Function(KlineSpec spec);

/// 将蜡烛图从[begin]动画移动到[end].
///
/// [duration] 为空时按位移距离与惯性参数计算时长; 非空时直接使用该时长.
typedef MoveToPositionCallback = Future<bool> Function(double begin, double end, {Duration? duration});

/// 状态管理: 负责数据的管理, 缓存, 切换, 计算.
mixin StateBinding on KlineBindingBase, SettingBinding {
  @override
  void init() {
    super.init();
    logd('init state');
    _klineDataCache = FIFOHashMap(capacity: klineDataCacheCapacity);
    _pipeline = _createPipeline(_klineData);
  }

  @override
  void initState() {
    super.initState();
    logd('initState state');
  }

  @override
  void dispose() {
    _pipeline.dispose();
    _revealTicker?.dispose();
    _revealTicker = null;
    super.dispose();
    logd('dispose state');
    _klineSpecNotifier.dispose();
    _loadingStateNotifier.dispose();
    _isLatestCandleOffScreenNotifier.dispose();
    _intervalNotifier.dispose();
    _paintRangeNotifier.dispose();
    _klineDataCache.forEach((key, data) {
      data.dispose();
    });
    _klineData = KlineData.empty;
    _klineDataCache.clear();
    onLoadMoreCandles = null;
    moveToPositionCallback = null;
    interruptPositionAnimationCallback = null;
  }

  /// 当前数据的流水线没有待合并的批次与待计算的区间; 测试与基准用它判断一次数据变更何时完全生效。
  @visibleForTesting
  bool get isDataPipelineIdle => _pipeline.isIdle;

  /// 加载更多回调
  OnLoadMoreCandles? onLoadMoreCandles;

  /// 蜡烛图位置动画回调，由手势Widget在挂载后注入.
  MoveToPositionCallback? moveToPositionCallback;

  /// 打断进行中的位置动画(惯性、定位)的回调, 由手势 Widget 在挂载后注入; 复位绘制偏移前调用,
  /// 否则动画按差分接着推进, 画面跳回初始位置后又继续滑动。
  VoidCallback? interruptPositionAnimationCallback;

  /// 最新一根蜡烛是否移出屏幕 listenable。
  final _isLatestCandleOffScreenNotifier = ValueNotifier(false);
  ValueListenable<bool> get isLatestCandleOffScreenListenable {
    return _isLatestCandleOffScreenNotifier;
  }

  /// 当前 KlineData 的 TimeInterval listenable。
  final _intervalNotifier = ValueNotifier<ITimeInterval?>(null);
  ValueListenable<ITimeInterval?> get intervalListenable => _intervalNotifier;

  /// KlineSpec 变化 notifier。
  final _klineSpecNotifier = ValueNotifier<KlineSpec>(KlineData.empty.spec);

  /// 加载状态变化 notifier。
  final _loadingStateNotifier = ValueNotifier<KlineLoadingState>(KlineLoadingState.none);

  @override
  ValueListenable<KlineSpec> get klineSpecListenable => _klineSpecNotifier;

  @override
  ValueListenable<KlineLoadingState> get loadingStateListenable => _loadingStateNotifier;

  /// 当前 KlineData 绘制范围 listenable。
  final _paintRangeNotifier = ValueNotifier<Range?>(null);

  ValueListenable<Range?> get paintRangeListenable {
    return _paintRangeNotifier;
  }

  /// 广播当前 [klineData] 的 spec 变更。
  ///
  /// 调用前 [klineData] 已切换为新数据，其 spec 即新值；此处捕获旧 spec 供下游 diff，
  /// 先对齐 notifier 与 interval（使两者与 [klineData] 一致），再触发 [onKlineSpecChanged]。
  /// spec 未变时直接返回：只改写最新蜡烛的推送不移动 from/to，无需广播。
  void _notifySpecChange() {
    final oldSpec = _klineSpecNotifier.value;
    final newSpec = klineData.spec;
    if (oldSpec == newSpec) return;
    logd('_notifySpecChange $newSpec');
    _klineSpecNotifier.value = newSpec;
    _intervalNotifier.value = newSpec.interval;
    if (oldSpec.key != newSpec.key) {
      cancelReveal();
      // controllerFirst 的首次展开跨 spec 保留; 其余策略的请求只属于当前 spec。
      if (settingConfig.reveal.trigger != RevealTrigger.controllerFirst) _revealRequested = false;
    }
    onKlineSpecChanged(oldSpec);
  }

  /// 广播当前 [klineData] 的加载状态。
  void _notifyLoadingState() {
    logd('_notifyLoadingState ${klineData.loadingState}');
    _loadingStateNotifier.value = klineData.loadingState;
  }

  /// 展开请求: 数据可绘制时消费一次。初始为 true, 使控制器首次可绘制时展开。
  bool _revealRequested = true;

  /// 展开进度, 1 为终态。绘制层读取它并传给 `doPaintChart`。
  double _revealProgress = 1;

  @override
  double get revealProgress => _revealProgress;

  Ticker? _revealTicker;

  /// 数据可绘制时消费一次待定的展开。消费与可见性无关: 首次到达时不可见则整段不播。
  /// 由绘制层在 [klineData] 可绘制后调用, 此时才有重绘可请求。
  void beginRevealIfPending() {
    if (!_revealRequested || !klineData.canPaintChart) return;
    _revealRequested = false;
    final config = settingConfig.reveal;
    if (!config.enabled || !canAnimateReveal) return;
    final duration = Duration(milliseconds: config.duration);
    final curve = parseCurve(config.curve, Curves.easeInOut);
    _revealProgress = 0;
    _revealTicker?.dispose();
    // 以首个 tick 为零点: start() 若发生在一帧之内, Ticker 会把那一帧的时间戳当作零点,
    // 启动帧的耗时就被计入展开, 首个可见帧的进度会直接跳到 1/4 左右。
    Duration? origin;
    final ticker = _revealTicker = Ticker((elapsed) {
      origin ??= elapsed;
      final sinceStart = elapsed - origin!;
      final t = duration == Duration.zero ? 1.0 : sinceStart.inMicroseconds / duration.inMicroseconds;
      // 到达终态与中途失去播放条件都落在终态, 共用 cancelReveal。
      if (t >= 1 || !settingConfig.reveal.enabled || !canAnimateReveal) {
        cancelReveal();
        return;
      }
      _revealProgress = curve.transform(t);
      markRepaintChart();
    }, debugLabel: 'flexi-reveal');
    ticker.start();
  }

  /// 打断展开, 直接落在终态。拖动、缩放与 spec 切换时调用。
  void cancelReveal() {
    if (_revealProgress == 1) return;
    _revealTicker?.stop();
    _revealProgress = 1;
    markRepaintChart();
  }

  late final FIFOHashMap<String, KlineData> _klineDataCache;
  KlineData _klineData = KlineData.empty;

  @override
  KlineData get klineData => _klineData;

  /// 当前 K 线数据缓存 key。
  String get klineDataKey => klineData.key;

  KlineDataPipeline _createPipeline(KlineData data) {
    return KlineDataPipeline(
      data,
      _paintObjectManager,
      interval: calculationInterval,
      logger: logger,
      onCandlesMerged: _onCandlesMerged,
      onComputed: _onComputed,
    );
  }

  @override
  void evictInactiveKlineDataCache() {
    final retainedKey = klineDataKey;
    _klineDataCache.removeWhere((key, data) {
      if (key != retainedKey) {
        data.dispose();
        return true;
      }
      return false;
    });
  }

  @override
  void constrainPaintDxOffset() {
    // 用当前区间重新约束当前偏移，把越界的旧值收回合法区间。
    _setPaintDxOffset(_paintDxOffset);
  }

  @override
  void syncComputedSlotCapacity() {
    // 当前数据：按最新容量扩容已有蜡烛的 slots。
    klineData.rebuildSlots(computedDataCapacity);
    // 其余缓存：指标声明已变，其 slot 值已陈旧，直接丢弃，下次切换重新加载。
    evictInactiveKlineDataCache();
    _pipeline.invalidateAll();
  }

  /// 设置当前KlineData:
  /// 1. 通知timeInterval变更
  /// 2. 初始化最新一根蜡烛绘制位置于屏幕右侧[getInitPaintDxOffset]指定处.
  /// 3. 重绘图表
  /// 4. 取消Cross绘制(如果有)
  void _setKlineData(KlineData data, {bool resetPaintDxOffset = true}) {
    if (!identical(_klineData, data)) {
      _pipeline.dispose();
      _klineData = data;
      _pipeline = _createPipeline(data);
      if (isMounted) _pipeline.start();
    }
    _notifySpecChange();
    _notifyLoadingState();
    if (resetPaintDxOffset && isMounted) {
      interruptPositionAnimationCallback?.call();
      _setPaintDxOffset(getInitPaintDxOffset());
    }
    markRepaintChart(geometry: true);
    markRepaintDraw();
    requestCancelCross();
  }

  /// 最大绘制宽度
  double get maxPaintWidth => klineData.length * candleActualWidth;

  @override
  FlexiCandleModel? dxToCandle(double dx) {
    final index = dxToIndex(dx);
    return klineData.get(index);
  }

  /// 将[dx]转换为当前绘制区域对应的蜡烛的下标.
  @override
  int dxToIndex(double dx) {
    return mainPaintObject.dxToIndex(dx);
  }

  /// 将[index]转换为蜡烛中心的 X 轴坐标.
  @override
  double indexToDx(num index) {
    return mainPaintObject.indexToDx(index);
  }

  /// 将[dx]精确转换为蜡烛的时间戳ts, 差异部分补充到ts中.
  @override
  int? dxToTimestamp(double dx) {
    final indexValue = mainPaintObject.dxToFloatIndex(dx);
    return klineData.floatIndexToTimestamp(indexValue);
  }

  /// 将时间戳[ts]精确转换为dx坐标, 并将差异部分汇总到dx中.
  @override
  double? timestampToDx(int ts) {
    final indexValue = klineData.timestampToFloatIndex(ts);
    if (indexValue == null) return null;
    return mainPaintObject.indexToDx(indexValue);
  }

  @override
  double valueToDy(double value, {bool correct = false}) {
    return mainPaintObject.valueToDy(value, correct: correct);
  }

  @override
  double? dyToValue(double dy, {bool check = false}) {
    return mainPaintObject.dyToValue(dy, check: check);
  }

  @override
  double candleValueToDy(double value, {bool correct = false}) {
    return candlePaintObject.valueToDy(value, correct: correct);
  }

  @override
  double? dyToCandleValue(double dy, {bool check = false}) {
    return candlePaintObject.dyToValue(dy, check: check);
  }

  /// 画布是否可以从右向左进行平移.
  bool get canPanRTL => paintDxOffset > minPaintDxOffset;

  /// 画布是否可以从左向右进行平移.
  bool get canPanLTR {
    return paintDxOffset < maxPaintDxOffset;
  }

  double _paintDxOffset = 0;

  /// 最新一根蜡烛相对绘制区右缘的偏移量.
  /// 1. 当为零时(默认) : 最新一根贴在 Canvas 右边界展示.
  /// 2. 当为负数时     : 最新一根到 Canvas 右边界的空白距离.
  /// 3. 当为正数时     : 最新一根已向右移出 Canvas.
  ///     移出右边界的蜡烛数量 = (paintDxOffset / candleActualWidth).floor()
  ///     最右可见蜡烛超出右边界的偏移 = paintDxOffset % candleActualWidth;
  @override
  double get paintDxOffset => _paintDxOffset;

  /// 绘制偏移的唯一写入点: 夹取到合法区间, 并同步「最新一根蜡烛已移出屏幕」通知。
  /// 返回偏移是否真的变化: 贴在边界上继续同向平移即为 false, 调用方据此跳过重绘。
  bool _setPaintDxOffset(double value) {
    final newOffset = clampPaintDxOffset(value);
    if (newOffset == _paintDxOffset) return false;
    _paintDxOffset = newOffset;
    _isLatestCandleOffScreenNotifier.value = newOffset > 0;
    return true;
  }

  /// PaintDxOffset的最小值
  double get minPaintDxOffset {
    return math.min(
      maxPaintWidth - mainChartWidth,
      -minPaintBlankWidth,
    );
  }

  /// PaintDxOffset的最大值
  double get maxPaintDxOffset {
    return maxPaintWidth - (mainChartWidth - minPaintBlankWidth);
  }

  /// 矫正PaintDxOffset的范围
  double clampPaintDxOffset(double dxOffset) {
    return dxOffset.clamp(minPaintDxOffset, maxPaintDxOffset);
  }

  double getInitPaintDxOffset() {
    return math.min(
      maxPaintWidth - mainChartWidth, // 不足一屏时取此值, 最旧一根贴绘制区左缘.
      -settingConfig.latestCandleInitOffset, // 满足一屏时, 最新一根到绘制区右缘的留白.
    );
  }

  /// 将视口移动到[target]对应的绘制偏移.
  ///
  /// 优先通过[moveToPositionCallback]走动画; 无回调时立即更新[paintDxOffset]并重绘.
  /// [duration] 透传给回调; 为空时由回调按惯性参数计算时长.
  /// 返回动画是否完整完成.
  Future<bool> _moveToPaintDxOffset(double target, {Duration? duration}) async {
    if (!isMounted) return false;

    final begin = paintDxOffset;
    final end = clampPaintDxOffset(target);

    final callback = moveToPositionCallback;
    if (callback != null) {
      return callback(begin, end, duration: duration);
    }

    if ((begin - end).abs() >= precisionError) {
      _setPaintDxOffset(end);
      markRepaintChart(range: true);
      markRepaintDraw();
    }
    return true;
  }

  /// 移动到不晚于[dateTime]的最近一根已加载蜡烛.
  ///
  /// 按[dateTime]表示的时刻(`millisecondsSinceEpoch`)与蜡烛时间戳比较, 不做时区换算;
  /// 按日历日期跳转时, 由调用方换算成该交易所当日蜡烛的开盘时刻.
  ///
  /// 数据充足时目标蜡烛居中; 靠近数据两端时沿用当前绘制边界.
  /// 未挂载、无数据、动画中断或目标蜡烛发生变化时返回null.
  ///
  /// 成功时返回目标蜡烛在当前[KlineData]中的下标.
  ///
  /// [showDateMark]为false时本次不调用`didMoveToDate`, 蜡烛指标不显示日期气泡;
  /// 用于程序化定位等不需要提示目标日期的场景, `moveToDate`交互事件照常派发.
  ///
  /// [duration]为空时按位移距离计算动画时长, 上限为[ToleranceConfig.maxDuration]; 为[Duration.zero]时同步平移, 调用返回时偏移已到位.
  Future<int?> moveToDateTime(
    DateTime dateTime, {
    bool showDateMark = true,
    Duration? duration,
  }) async {
    if (!isMounted || klineData.isEmpty || mainChartWidth <= 0) {
      return null;
    }

    final data = klineData;
    final index = data.indexAtOrBefore(
      dateTime.millisecondsSinceEpoch,
    );
    if (index == null) return null;
    final targetTimestamp = data.get(index)?.ts;
    if (targetTimestamp == null) return null;

    final barsBack = klineData.length - 1 - index;
    final target = barsBack * candleActualWidth + candleWidthHalf - mainChartWidthHalf;
    requestCancelCross();
    if (!await _moveToPaintDxOffset(target, duration: duration)) return null;
    if (!isMounted || !identical(klineData, data)) return null;
    if (klineData.get(index)?.ts != targetTimestamp) return null;
    dispatchInteractionEvent(FlexiKlineEventType.moveToDate, {'ts': targetTimestamp});
    if (showDateMark) candlePaintObject.didMoveToDate(targetTimestamp);
    return index;
  }

  /// 请求移动蜡烛图回到初始位置。
  ///
  /// [duration] 为空时按位移距离计算时长, 上限为 [ToleranceConfig.maxDuration];
  /// 非空时直接使用该时长, 不受 [ToleranceConfig.maxDuration] 约束.
  @override
  void requestMoveToInitialPosition({Duration? duration}) {
    if (!isMounted) return;
    unawaited(_moveToPaintDxOffset(getInitPaintDxOffset(), duration: duration));
    dispatchInteractionEvent(FlexiKlineEventType.moveToLatest);
  }

  /// 计算绘制蜡烛图的范围
  void calculatePaintChartRange() {
    if (paintDxOffset > 0) {
      final barsBack = (paintDxOffset / candleActualWidth).floor();
      final diff = paintDxOffset % candleActualWidth;
      final maxCount = ((mainChartWidth + diff) / candleActualWidth).round();
      klineData.ensurePaintRange(barsBack: barsBack, count: maxCount);
    } else {
      int maxCount;
      if (settingConfig.alwaysCalculateScreenOfCandlesIfEnough) {
        // 1: 当前[start, end]不足一屏蜡烛时, 向后取一屏蜡烛数据来计算最大最小
        maxCount = maxCandleCount;
      } else {
        // 2: 取当前可见蜡烛来计算最大最小. 四舍五入
        final offsetIndex = (paintDxOffset.abs() / candleActualWidth).round();
        maxCount = maxCandleCount - offsetIndex;
      }
      klineData.ensurePaintRange(barsBack: 0, count: maxCount);
    }

    SchedulerBinding.instance.addPostFrameCallback((_) {
      // dispose 后仍可能有 pending 帧触发本回调（widget 卸载与下一帧之间的窗口）：
      // 生命周期守卫短路对已销毁 notifier 的写入。
      if (!isMounted) return;
      _paintRangeNotifier.value = klineData.paintIndexRange;
    });
  }

  /// 切换[spec]规格指定的蜡烛数据
  /// [spec] 待切换的[KlineSpec]
  /// [useCacheFirst] 是否优先使用缓存. 注: 如果有缓存数据(说明之前加载过), loading不会展示.
  /// [useCachePaintDxOffset] 是否仍使用缓存的绘制位置(如果当前没有切换请求);
  /// return
  ///   1. true:  代表使用了缓存, [klineData] 的加载状态为 [KlineLoadingState.none], 不展示 loading
  ///   2. false: 代表未使用缓存; 且 [klineData] 数据会被清空(如果有).
  bool switchKlineData(
    KlineSpec spec, {
    bool useCacheFirst = true,
    bool useCachePaintDxOffset = false,
  }) {
    dispatchInteractionEvent(FlexiKlineEventType.switchKlineData, {
      'symbol': spec.symbol,
      'interval': spec.interval.toString(),
    });
    KlineData? data = _klineDataCache[spec.key];

    if (useCacheFirst && data != null && data.isNotEmpty) {
      // 如果优先使用缓存且缓存数据不为空时, 设置缓存为当前KlineData, 同时结束loading状态.
      _setKlineData(
        data,
        resetPaintDxOffset: spec.key != klineDataKey ? true : useCachePaintDxOffset,
      );
      return true;
    }

    // 清理历史缓存数据.
    data?.dispose();

    // 重置当前KlineData为[spec]规格指定的KlineData, 并更新到缓存中.
    data = KlineData(
      spec,
      loadingState: KlineLoadingState.initLoading,
      logger: logger,
    );
    final old = _klineDataCache.append(spec.key, data);
    if (old != null) Future(() => old.dispose());
    _setKlineData(data);
    // 未命中缓存的切换是一次新加载。放在 _setKlineData 之后, 使 spec 切换时的清除先于本次置位。
    if (settingConfig.reveal.trigger == RevealTrigger.specFirstLoad) _revealRequested = true;
    return false;
  }

  /// 停止加载状态
  /// [spec] 待停止的[KlineSpec]
  /// [specKey] 待停止的[KlineSpec]的key
  void stopLoading({KlineSpec? spec, String? specKey}) {
    specKey ??= spec?.key;
    if (specKey == null) return;
    if (specKey == klineDataKey) {
      if (klineData.loadingState != KlineLoadingState.none) {
        klineData.updateState(state: KlineLoadingState.none);
        _notifyLoadingState();
      }
    } else {
      _klineDataCache.getItem(specKey)?.updateState(state: KlineLoadingState.none);
    }
  }

  /// 完整替换[spec]对应的蜡烛数据.
  void replaceKlineData(KlineSpec spec, List<ICandleModel> list) {
    if (!_acceptKlineDataUpdate(spec, list)) return;
    _pipeline.replace(list);
  }

  /// 更新[spec]对应的最新方向蜡烛数据.
  void updateLatestKlineData(KlineSpec spec, List<ICandleModel> list) {
    if (!_acceptKlineDataUpdate(spec, list)) return;
    _pipeline.updateLatest(list);
  }

  /// 把[spec]对应的历史蜡烛数据插入头部.
  void prependHistoryKlineData(KlineSpec spec, List<ICandleModel> list) {
    if (!_acceptKlineDataUpdate(spec, list)) return;
    _pipeline.prependHistory(list);
  }

  bool _acceptKlineDataUpdate(KlineSpec spec, List<ICandleModel> list) {
    if (spec.key != klineDataKey) {
      logd('ignore inactive KlineData update: ${spec.key}');
      return false;
    }
    if (list.isEmpty) {
      stopLoading(spec: spec);
      return false;
    }
    stopLoading(spec: klineData.spec);
    return true;
  }

  void _onCandlesMerged({required bool replace}) {
    if (replace) {
      _setKlineData(klineData);
      return;
    }
    _notifySpecChange();
    // start/end 未变但数据内容变了: 区间失效跳过早退, 否则新 high/low 会画出主区。
    markRepaintChart(range: true);
    markRepaintCross();
    markRepaintDraw();
  }

  void _onComputed() {
    // 同 [_onCandlesMerged]。
    markRepaintChart(range: true);
    markRepaintCross();
    markRepaintDraw();
  }

  /// 启动流水线并处理挂载前暂存的数据.
  @override
  void flushPendingKlineData() {
    _pipeline.start();
  }
}
