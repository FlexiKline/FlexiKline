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

/// 生成十字线所指蜡烛 [current] 的 Tooltip 内容, [prev] 是它的前一根。
///
/// 返回 null 时用 [defaultTooltipLabels] 生成; 返回空列表时不画 Tooltip。
typedef TooltipBuilder = List<TooltipInfo>? Function(FlexiCandleModel current, {FlexiCandleModel? prev});

/// 负责Cross图层的绘制
///
/// 处理cross事件.
/// Tooltip的绘制.
mixin CrossBinding on KlineBindingBase, SettingBinding {
  @override
  void initState() {
    super.initState();
    logd('initState cross');
  }

  @override
  void dispose() {
    super.dispose();
    logd('dispose cross');
    _repaintCross.dispose();
    _crossOffsetNotifier.dispose();
  }

  final ValueNotifier<int> _repaintCross = ValueNotifier(0);
  Listenable get repaintCross => _repaintCross;
  void _markRepaintCross() {
    _repaintCross.value++;
  }

  //// Cross ////
  @override
  void markRepaintCross() {
    if (isCrossing) {
      _updateOffset(crossOffset);
      _markRepaintCross();
    }
  }

  @override
  void onLanguageChanged() {
    super.onLanguageChanged();
    markRepaintCross();
  }

  // 是否正在绘制Cross
  @override
  bool get isCrossing => crossOffset?.isFinite == true;
  @override
  Offset? get crossOffset => _crossOffsetNotifier.value;

  /// 对外暴露 Cross 焦点的可监听对象, 供外部订阅焦点变化.
  ValueListenable<Offset?> get crossOffsetListenable => _crossOffsetNotifier;

  /// 当前 Cross 焦点位置, 为 null 时表示未处于 crossing 状态.
  final _crossOffsetNotifier = FlexiStateNotifier<Offset?>(null);
  void _updateOffset(Offset? val) {
    if (val != null) {
      _crossOffsetNotifier.value = _correctCrossOffset(val);
    } else {
      _crossOffsetNotifier.value = null;
      _tooltipStableContentWidth = null;
      _clearTooltipHitTestData();
    }
  }

  final List<_TooltipTapTarget> _tooltipTapTargets = [];

  /// 最近一次绘制的 Tooltip 卡片外框(画布坐标), 与屏幕所见一致, 点击命中按它判定; 十字线关闭或 Tooltip 未显示时为 null。
  Rect? get tooltipRect => _tooltipRect;
  Rect? _tooltipRect;

  late final _tooltip = own(TooltipPainter(style: _tooltipStyle));

  TooltipStyle _tooltipStyle() {
    final config = crossConfig.tooltipConfig;
    return TooltipStyle(
      text: config.style.ensure(theme.tooltipTextColor),
      spacing: config.spacing,
      alignment: config.alignment,
      decoration: config.toDecoration(backgroundColor: theme.tooltipBg),
      padding: config.padding,
    );
  }

  /// 当前 crossing 会话内观测到的最大 Tooltip 内容区宽度（不含 padding）。
  double? _tooltipStableContentWidth;

  void _clearTooltipHitTestData() {
    _tooltipTapTargets.clear();
    _tooltipRect = null;
  }

  /// 矫正Cross
  Offset? _correctCrossOffset(Offset val) {
    if (val.isInfinite) return null;

    // 横轴吸附到蜡烛中心; 最旧根左侧与最新根右侧的空白区未开 moveByCandleInBlank 时不吸附。
    val = val.clamp(canvasRect);
    final index = dxToIndex(val.dx);
    if (!crossConfig.moveByCandleInBlank && !klineData.checkIndex(index)) return val;
    return Offset(indexToDx(index), val.dy);
  }

  /// 点击语义: 未开则开、已开则关。返回开启后是否处于 crossing。
  ///
  /// 服务「点一下进入十字线、再点一下退出」这一族输入(手指 tap、鼠标左键)。跟随类输入
  /// (hover)绝不能走这里 —— 指针每移动一步都会把十字线关掉, 那是 [onCrossFollow]。
  /// 两者在已开状态下做相反的事, 所以是两个方法而不是一个布尔参数。
  bool onCrossToggle(Offset position) {
    // 输入入口的前提是有数据可指, 而非绘制区间已算好, 故不用 canPaintChart。
    if (!crossConfig.enable || klineData.isEmpty) return false;
    if (isCrossing) {
      requestCancelCross();
      dispatchInteractionEvent(FlexiKlineEventType.cross, const {'active': false});
      return false;
    }
    logd('onCrossToggle > $position');
    _openCross(position);
    dispatchInteractionEvent(FlexiKlineEventType.cross, const {'active': true});
    return true;
  }

  /// 跟随语义: 未开则开, 已开则只移动十字线。
  ///
  /// 服务持续跟随的输入(鼠标 hover、手写笔悬停)。已开时刻意走轻量路径:
  /// [cancelPaintObjectDrag] 与 [markRepaintChart](全图重绘)只在「从无到有地开启」时
  /// 才有意义, 指针每移动一步都做一遍太贵。
  void onCrossFollow(Offset position) {
    if (!crossConfig.enable || klineData.isEmpty) return;
    if (isCrossing) {
      _updateOffset(position);
      _markRepaintCross();
      return;
    }
    logd('onCrossFollow open > $position');
    _openCross(position);
  }

  /// 从无到有地开启 cross: 取消可能正在进行的对象拖动, 并清理 Chart 图层的 tips。
  void _openCross(Offset position) {
    cancelPaintObjectDrag();
    // 更新并校正起始焦点.
    _updateOffset(position);
    _markRepaintCross();
    // 当Cross事件启动后, 调用markRepaintChart清理Chart图层的tips信息.
    markRepaintChart();
  }

  /// 已开则移动十字线, 未开不做事。
  ///
  /// 服务「十字线跟着别的手势走」的场景: 图表平移中的跟随、signal 平移后的重吸附、
  /// 落点归属为 cross 的拖动。它不负责开启, 所以未开时是空操作。
  void onCrossUpdate(Offset position) {
    if (crossConfig.enable && isCrossing) {
      _updateOffset(position);
      _markRepaintCross();
    }
  }

  /// 请求取消当前 cross。
  @override
  void requestCancelCross() {
    if (isCrossing || crossOffset != null) {
      _updateOffset(null);
      // 当Cross事件结束后, 调用markRepaintChart触发绘制Chart图层最新一根蜡烛的tips信息.
      markRepaintChart();
      _markRepaintCross();
    }
  }

  /// 绘制最新价与十字线
  void paintCross(Canvas canvas, Size size) {
    if (!crossConfig.enable) return;

    // 与 [isCrossing] 同一判据: 它就是 `crossOffset?.isFinite == true`。
    final offset = crossOffset;
    if (offset == null || !offset.isFinite) return;

    FlexiCandleModel? model;
    if (crossConfig.showLatestTipsInBlank) {
      model = dxToCandle(offset.dx);
      // 落在数据外时: 最新根右侧取最新一根, 最旧根左侧取最旧一根。
      if (model == null && klineData.isNotEmpty) {
        model = dxToIndex(offset.dx) >= klineData.length ? klineData.latest : klineData.list.first;
      }
    }

    // 绘制顺序即层级, 自下而上:
    // 1. 十字线
    _paintCrossLine(canvas, offset);

    // 2. 副区 Tips 与十字线内容
    for (final paintObject in subPaintObjects) {
      if (paintObject.height <= 0) continue;
      paintObject.paintTips(
        canvas,
        offset: offset,
        model: model,
        tipsRect: paintObject.drawableRect,
      );
      paintObject.paintCross(canvas, offset, model: model);
    }

    // 3. 主区 Tips: 先定本帧 Tips 区高度, Tooltip 与指标的 chartRect 依赖它
    final oldTipsAreaHeight = mainPaintObject.tipsAreaHeight;
    mainPaintObject.doPaintTips(canvas, offset: offset, model: model);
    repaintChartIfTipsAreaChanged(oldTipsAreaHeight);

    // 4. Tooltip
    _paintTooltip(canvas, offset, model: model);

    // 5. 主区指标的十字线内容(价格标签等), 压在 Tooltip 之上
    for (final object in mainPaintObject.paintableChildren) {
      object.paintCross(canvas, offset, model: model);
    }
  }

  late final _crosshair = own(
    LinePainter(style: () => crossConfig.crosshair.toLineStyle(themeColor: theme.crosshairColor)),
  );

  void _paintCrossLine(Canvas canvas, Offset offset) {
    _crosshair.paintSegments(
      canvas,
      [
        Offset(mainChartLeft, offset.dy),
        Offset(mainChartRight, offset.dy),
        Offset(offset.dx, 0),
        Offset(offset.dx, canvasHeight),
      ],
    );

    canvas.drawCirclePoint(
      offset,
      crossConfig.crosspoint,
      themeColor: theme.crosshairColor,
      themeBorderColor: theme.crosshairColor,
    );
  }

  void _paintTooltip(Canvas canvas, Offset offset, {FlexiCandleModel? model}) {
    _clearTooltipHitTestData();

    final tooltipConfig = crossConfig.tooltipConfig;
    if (!tooltipConfig.show) return;

    final index = dxToIndex(offset.dx);
    model ??= klineData.get(index);
    final prev = klineData.get(index - 1);
    if (model == null) return;

    final list =
        tooltipBuilder?.call(model, prev: prev) ??
        generateTooltipInfoListByLabels(defaultTooltipLabels, model: model, prev: prev);
    if (list.isEmpty) return;

    /// 开始绘制
    final double top = tooltipConfig.margin.top + mainPadding.top;

    // offset 是画布坐标, chartRect 左侧可能有 padding, 须与图表区中线比。
    final drawOnLeft = offset.dx > mainChartRect.center.dx;
    // 缩放滑竿热区宽即刻度列宽。
    final ticksWidth = tooltipConfig.avoidYAxisTicks && settingConfig.showYAxisTick ? chartZoomSlideBarRect.width : 0.0;
    final yAxisSide = mainPaintObject.yAxisSide;
    // 左侧刻度落在 padding.left 留白内, 取留白与刻度列中更宽的一个; 右侧刻度贴 chartRect 右缘。
    final leftEdge = ticksWidth > 0 && yAxisSide == AxisDirection.left
        ? math.max(mainChartRect.left, mainRect.left + ticksWidth)
        : mainRect.left;
    final rightEdge = ticksWidth > 0 && yAxisSide == AxisDirection.right
        ? mainChartRect.right - ticksWidth
        : mainRect.right;
    final tooltipOffset = Offset(
      drawOnLeft ? leftEdge + tooltipConfig.margin.left : rightEdge - tooltipConfig.margin.right,
      top,
    );

    final availableWidth = drawOnLeft ? mainChartRect.right - tooltipOffset.dx : tooltipOffset.dx - mainChartRect.left;
    final maxContentWidth = math.max(
      0.0,
      availableWidth - tooltipConfig.padding.horizontal,
    );

    final card = _tooltip.paint(
      canvas,
      [
        for (final info in list)
          (label: info.label, labelStyle: info.labelStyle, value: info.value, valueStyle: info.valueStyle),
      ],
      anchor: tooltipOffset,
      align: drawOnLeft ? Alignment.topLeft : Alignment.topRight,
      bounds: mainChartRect,
      minContentWidth: _tooltipStableContentWidth,
      maxContentWidth: maxContentWidth,
    );
    _tooltipRect = card.bounds;
    for (int index = 0; index < list.length; index++) {
      final onTap = list[index].onTap;
      if (onTap == null) continue;
      _tooltipTapTargets.add(_TooltipTapTarget(bounds: card.rows[index], onTap: onTap));
    }

    final contentWidth = card.bounds.width - tooltipConfig.padding.horizontal;
    _tooltipStableContentWidth = math.max(
      _tooltipStableContentWidth ?? 0,
      contentWidth,
    );
  }

  /// Tooltip 的内容来源; 为 null 时用 [defaultTooltipLabels] 生成。
  ///
  /// 多语言文案可在 builder 里调用 [generateTooltipInfoListByLabels]。
  TooltipBuilder? tooltipBuilder;

  /// 根据TooltipLabels生成TooltipInfoList.
  List<TooltipInfo> generateTooltipInfoListByLabels(
    Map<TooltipLabel, String> tooltipLabels, {
    required FlexiCandleModel model,
    FlexiCandleModel? prev,
  }) {
    if (tooltipLabels.isEmpty) return const [];
    final p = klineData.precision;

    final tooltipTextStyle = crossConfig.tooltipConfig.style;

    /// [signum] 为 null(值无法表示) 或 0 时用中性色。
    TextStyle getValueStyle(num? signum) {
      if (signum == null || signum == 0) return tooltipTextStyle.ensure(theme.tooltipTextColor);
      return tooltipTextStyle.ensure(signum > 0 ? theme.longColor : theme.shortColor);
    }

    final list = <TooltipInfo>[];
    tooltipLabels.forEach((key, label) {
      String? value;
      TextStyle? valueStyle;
      switch (key) {
        case TooltipLabel.time:
          final interval = klineData.interval;
          value = model.formatDateTime(interval);
          break;
        case TooltipLabel.open:
          value = formatPrice(model.open.d, precision: p, cutInvalidZero: false);
          break;
        case TooltipLabel.high:
          value = formatPrice(model.high.d, precision: p, cutInvalidZero: false);
          break;
        case TooltipLabel.low:
          value = formatPrice(model.low.d, precision: p, cutInvalidZero: false);
          break;
        case TooltipLabel.close:
          value = formatPrice(model.close.d, precision: p, cutInvalidZero: false);
          break;
        case TooltipLabel.chg:
          value = formatPrice(model.change.d, precision: p, cutInvalidZero: false);
          valueStyle = getValueStyle(model.change.sign);
          break;
        case TooltipLabel.chgRate:
          final rate = model.changeRate.d;
          value = formatPercentage(rate, precision: 2);
          valueStyle = getValueStyle(rate?.sign);
          break;
        case TooltipLabel.range:
          if (prev != null) {
            final rate = model.rangeRate(prev).d;
            value = formatPercentage(rate, precision: 2);
            valueStyle = getValueStyle(rate?.sign);
          } else {
            value = formatPrice(model.range.d, precision: p, cutInvalidZero: false);
            valueStyle = getValueStyle(model.range.sign);
          }
          break;
        case TooltipLabel.amount:
          value = formatAmount(model.vol.d, precision: 2);
          break;
        case TooltipLabel.turnover:
          if (model.turnover != null) {
            value = formatAmount(model.turnover!.d, precision: 2);
          }
          break;
      }
      if (value != null) {
        list.add(
          TooltipInfo(label: label, value: value, valueStyle: valueStyle),
        );
      }
    });
    return list;
  }

  @override
  bool onTap(Offset position) {
    if (_handleTooltipTap(position)) return true;
    return super.onTap(position);
  }

  /// 点在 Tooltip 卡片上: 命中带回调的行时执行回调, 点击一律吞掉, 不穿透到被卡片盖住的指标与画线。
  ///
  /// 不改变十字线状态; 需要关闭时由行的回调自行调用 [requestCancelCross]。
  bool _handleTooltipTap(Offset position) {
    final rect = _tooltipRect;
    if (!isCrossing || rect == null) return false;

    // 行的命中区左右各外扩 hitTestMargin, 越出卡片; 卡片同样外扩, 才不会先把这段排除掉。
    final hitTestMargin = crossConfig.tooltipConfig.hitTestMargin;
    if (!rect.inflate(hitTestMargin).contains(position)) return false;

    for (final target in _tooltipTapTargets.reversed) {
      if (target.bounds.inflate(hitTestMargin).contains(position)) {
        target.onTap();
        break;
      }
    }
    return true;
  }
}

/// 最近一次 Cross Tooltip 绘制产生的单项点击目标。
class _TooltipTapTarget {
  const _TooltipTapTarget({
    required this.bounds,
    required this.onTap,
  });

  final Rect bounds;
  final VoidCallback onTap;
}
