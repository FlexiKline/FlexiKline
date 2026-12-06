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

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../framework/chart/indicator.dart';
import '../framework/logger.dart';
import '../kline_controller.dart';
import '../model/layout_mode.dart';
import '../utils/platform_util.dart';
import 'flexi_kline_prefabs.dart';
import 'gesture_detector_widget.dart';
import 'non_touch_gesture_detector.dart';
import 'touch_gesture_detector.dart';

/// 通用定制 builder 签名.
typedef FlexiKlineWidgetBuilder = Widget Function(BuildContext context, FlexiKlineController controller);

class FlexiKlineWidget extends StatefulWidget {
  const FlexiKlineWidget({
    super.key,
    required this.controller,
    required this.candle,
    required this.time,
    this.mainIndicators = const [],
    this.subIndicators = const [],
    this.alignment,
    this.decoration,
    this.foregroundDecoration,
    this.isTouchDevice,
    this.onDoubleTap,
    this.immediateTouchTap = false,
    this.mainBackgroundBuilder,
    this.mainForegroundBuilder,
    this.loadingBuilder,
    this.exitZoomButtonBuilder,
    this.drawToolbarBuilder,
    this.drawToolbar,
    this.magnifierBuilder,
    this.magnifierDecorationShapeBuilder,
  });

  final FlexiKlineController controller;

  /// 蜡烛图指标
  final CandleBaseIndicator candle;

  /// 时间轴指标
  final TimeBaseIndicator time;

  /// 主区可选指标列表
  final List<Indicator> mainIndicators;

  /// 副区可选指标列表
  final List<Indicator> subIndicators;

  /// Container属性配置
  final AlignmentGeometry? alignment;
  final BoxDecoration? decoration;
  final Decoration? foregroundDecoration;

  /// 是否是触摸设备.
  final bool? isTouchDevice;

  /// 整个图表（含价格轴滑竿区）的双击。框架不提供默认行为，如双击滑竿退出缩放需宿主按落点自行处理。
  ///
  /// 设了本回调时单击要等双击超时（[kDoubleTapTimeout]）才响应，触摸端可用 [immediateTouchTap] 去掉这段等待。
  final FlexiDoubleTapCallback? onDoubleTap;

  /// 设了 [onDoubleTap] 时，触摸端单击是否不等双击超时、立即响应。
  ///
  /// 为 true 时第一下照常按单击处理（如开关十字线），第二下才回调 [onDoubleTap]，需要撤销第一下效果的由宿主处理
  /// （如调 [FlexiKlineController.requestCancelCross]）；被画线或指标控件消费的点击不算双击的第一下。
  final bool immediateTouchTap;

  /// 主区背景(logo/watermark等静态View, IgnorePointer).
  final FlexiKlineWidgetBuilder? mainBackgroundBuilder;

  /// 主区前景扩展(按钮组/标注层等业务UI).
  /// 与 loading 解耦, 两者独立叠加.
  final FlexiKlineWidgetBuilder? mainForegroundBuilder;

  /// Loading指示器. 为null时使用内置默认实现 [FlexiLoading].
  /// 业务可监听 controller.loadingStateListenable 自行控制.
  final FlexiKlineWidgetBuilder? loadingBuilder;

  /// 退出缩放按钮. 为null时使用内置默认(仅isChartZooming时展示).
  /// 业务完全控制展示逻辑: 始终展示/自动展示/隐藏.
  final FlexiKlineWidgetBuilder? exitZoomButtonBuilder;

  /// 完全替换绘制工具条区域(含拖拽/展示逻辑).
  /// 提供此参数则忽略 [drawToolbar].
  final FlexiKlineWidgetBuilder? drawToolbarBuilder;

  /// 绘制工具条UI内容(轻量定制).
  /// 框架负责展示时机(isEditing)和拖拽定位.
  /// 仅在 [drawToolbarBuilder] 为null时生效.
  final Widget? drawToolbar;

  /// 完全替换放大镜. 提供此参数则忽略 [magnifierDecorationShapeBuilder].
  final FlexiKlineWidgetBuilder? magnifierBuilder;

  /// 放大镜decoration shape定制. 仅在 [magnifierBuilder] 为null时生效.
  final MagnifierDecorationShapeBuilder? magnifierDecorationShapeBuilder;

  @override
  State<FlexiKlineWidget> createState() => _FlexiKlineWidgetState();
}

class _FlexiKlineWidgetState extends State<FlexiKlineWidget> with WidgetsBindingObserver, FlexiLog {
  @override
  String get logTag => 'FlexiKlineWidget';

  bool get isTouchDevice => widget.isTouchDevice ?? PlatformUtil.isTouch;

  FlexiKlineController get controller => widget.controller;

  @override
  void initState() {
    super.initState();

    logger = controller.logger;

    // 挂载指标并恢复已激活的 PaintObject。
    controller.mountIndicators(
      candle: widget.candle,
      time: widget.time,
      mainIndicators: widget.mainIndicators,
      subIndicators: widget.subIndicators,
    );

    // 同步 controller 生命周期。
    controller.initState();

    // 挂载前暂存的数据在本帧结束后处理：此刻处于 build 阶段，处理时发出的 spec、加载状态通知
    // 会让已构建过的兄弟监听者在 build 中被标脏而断言失败。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.flushPendingKlineData();
    });

    _updateTickerModeNotifier();
  }

  @override
  void activate() {
    super.activate();
    // 本 Widget 可能已被搬到新的 TickerMode 祖先下（宿主用 GlobalKey 在 tab 间搬移图表即是）。
    _updateTickerModeNotifier();
  }

  @override
  void didUpdateWidget(covariant FlexiKlineWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    logd('didUpdateWidget');

    // 按 Widget 新旧声明增量同步指标。
    controller.updateIndicators(
      oldCandle: oldWidget.candle,
      newCandle: widget.candle,
      oldTime: oldWidget.time,
      newTime: widget.time,
      oldMainIndicators: oldWidget.mainIndicators,
      newMainIndicators: widget.mainIndicators,
      oldSubIndicators: oldWidget.subIndicators,
      newSubIndicators: widget.subIndicators,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    logd('didChangeDependencies');
  }

  /// Widget 层 [TickerMode] 的 notifier; 供 PaintObject 动画按可见性冻结。
  ValueListenable<TickerModeData>? _tickerModeNotifier;

  /// 把 [TickerMode] 策略原样接到 controller 上。
  ///
  /// 时机是 [initState] 与 [activate] 而非 [didChangeDependencies]:
  /// [TickerMode.getValuesNotifier] 取祖先却不建立依赖, 祖先更换不触发后者, 挂在那里会一直
  /// 读旧 notifier(与 Flutter `TickerProviderStateMixin.activate` 同源)。
  void _updateTickerModeNotifier() {
    final notifier = TickerMode.getValuesNotifier(context);
    // 实例未变即早退: `deactivate` 期间不移除 listener, 同一祖先下的策略变化照常收到。
    if (notifier == _tickerModeNotifier) return;
    _tickerModeNotifier?.removeListener(_handleTickerModeChanged);
    notifier.addListener(_handleTickerModeChanged);
    _tickerModeNotifier = notifier;
    _handleTickerModeChanged();
  }

  void _handleTickerModeChanged() {
    controller.setTickerMode(_tickerModeNotifier!.value);
  }

  @override
  void didHaveMemoryPressure() {
    controller.evictInactiveKlineDataCache();
  }

  @override
  void dispose() {
    _tickerModeNotifier?.removeListener(_handleTickerModeChanged);
    _tickerModeNotifier = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final biggest = constraints.biggest;
        return ValueListenableBuilder<FlexiLayoutMode>(
          valueListenable: controller.layoutModeListenable,
          child: _buildKlineContainer(context),
          builder: (context, layoutMode, child) {
            if (layoutMode == FlexiLayoutMode.adapt) {
              // adapt 只消费父约束宽度。
              if (biggest.width.isFinite) {
                controller.setAdaptLayoutMode(width: biggest.width);
              }
            } else if (layoutMode == FlexiLayoutMode.fixed) {
              // fixed 每个维度独立决策：biggest 优先，fixedSize 补位。
              final userSize = controller.fixedSize;
              final w = biggest.width.isFinite ? biggest.width : userSize?.width;
              final h = biggest.height.isFinite ? biggest.height : userSize?.height;

              if (w != null && w.isFinite && h != null && h.isFinite) {
                controller.setFixedLayoutMode(Size(w, h));
              } else {
                logw(
                  'FlexiLayoutMode.fixed: cannot resolve finite canvas size. '
                  'biggest=$biggest, fixedSize=$userSize',
                );
                assert(
                  false,
                  'FlexiLayoutMode.fixed requires a finite canvas size. '
                  'Use a bounded parent, pass initialFixedSize, or call '
                  'setFixedLayoutMode(size) before first fixed render in scrollable parents.',
                );
              }
            }
            return child!;
          },
        );
      },
    );
  }

  Widget _buildKlineContainer(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller.canvasRectListenable,
      builder: (context, canvasRect, child) {
        return _buildKlineContent(context, canvasRect);
      },
    );
  }

  Widget _buildKlineContent(BuildContext context, Rect canvasRect) {
    final canvasSize = canvasRect.size;
    final mainRect = controller.mainRect;
    return Container(
      alignment: widget.alignment,
      width: canvasRect.width,
      height: canvasRect.height,
      decoration: widget.decoration ?? BoxDecoration(color: controller.theme.chartBg),
      foregroundDecoration: widget.foregroundDecoration,
      child: Stack(
        children: <Widget>[
          // 第0层: 主区背景
          _buildMainBackground(context, mainRect),
          // 第1层: 网格+图表
          RepaintBoundary(
            key: const ValueKey('GridAndChartLayer'),
            child: CustomPaint(
              size: canvasSize,
              painter: GridPainter(
                controller: controller,
              ),
              foregroundPainter: ChartPainter(
                controller: controller,
              ),
              isComplex: true,
            ),
          ),
          // 第2层: 绘制覆盖+十字线
          RepaintBoundary(
            key: const ValueKey('DrawAndCrossLayer'),
            child: CustomPaint(
              size: canvasSize,
              painter: DrawPainter(
                controller: controller,
              ),
              foregroundPainter: CrossPainter(
                controller: controller,
              ),
              isComplex: true,
            ),
          ),
          // 第3层: 手势
          isTouchDevice
              ? TouchGestureDetector(
                  key: const ValueKey('TouchGestureDetector'),
                  controller: controller,
                  onDoubleTap: widget.onDoubleTap,
                  immediateTouchTap: widget.immediateTouchTap,
                )
              : NonTouchGestureDetector(
                  key: const ValueKey('NonTouchGestureDetector'),
                  controller: controller,
                  onDoubleTap: widget.onDoubleTap,
                ),
          // 第4层: 放大镜
          _buildMagnifier(context),
          // 第5层: 绘制工具条
          _buildDrawToolbar(context),
          // 第6层: Loading
          Positioned.fromRect(
            rect: mainRect,
            child: _buildLoading(context),
          ),
          // 第7层: 主区前景
          _buildMainForeground(context, mainRect),
          // 第8层: 退出缩放按钮. 置顶, 宿主前景或工具条盖住它就退不出缩放.
          Positioned.fromRect(
            rect: mainRect,
            child: _buildExitZoomButton(context),
          ),
        ],
      ),
    );
  }

  /// 主区背景
  Widget _buildMainBackground(BuildContext context, Rect mainRect) {
    if (widget.mainBackgroundBuilder == null) return const SizedBox.shrink();
    return Positioned.fromRect(
      key: const ValueKey('MainBackground'),
      rect: mainRect,
      child: IgnorePointer(
        child: widget.mainBackgroundBuilder!(context, controller),
      ),
    );
  }

  /// 主区前景
  Widget _buildMainForeground(BuildContext context, Rect mainRect) {
    if (widget.mainForegroundBuilder == null) return const SizedBox.shrink();
    return Positioned.fromRect(
      rect: mainRect,
      child: widget.mainForegroundBuilder!(context, controller),
    );
  }

  /// Loading指示器
  Widget _buildLoading(BuildContext context) {
    if (widget.loadingBuilder != null) {
      return widget.loadingBuilder!(context, controller);
    }
    return FlexiLoading(controller: controller);
  }

  /// 退出缩放按钮
  Widget _buildExitZoomButton(BuildContext context) {
    if (widget.exitZoomButtonBuilder != null) {
      return widget.exitZoomButtonBuilder!(context, controller);
    }
    return FlexiExitZoomButton(controller: controller);
  }

  /// 绘制工具条. drawToolbarBuilder优先, drawToolbar其次.
  Widget _buildDrawToolbar(BuildContext flexiKlineContext) {
    if (widget.drawToolbarBuilder != null) {
      return widget.drawToolbarBuilder!(flexiKlineContext, controller);
    }
    if (widget.drawToolbar == null) return const SizedBox.shrink();
    return FlexiDraggableDrawToolbar(
      controller: controller,
      klineContext: flexiKlineContext,
      child: widget.drawToolbar!,
    );
  }

  /// 放大镜. magnifierBuilder优先, magnifierDecorationShapeBuilder其次.
  Widget _buildMagnifier(BuildContext context) {
    if (widget.magnifierBuilder != null) {
      return widget.magnifierBuilder!(context, controller);
    }
    return FlexiMagnifier(
      controller: controller,
      shapeBuilder: widget.magnifierDecorationShapeBuilder,
    );
  }
}

class GridPainter extends CustomPainter {
  GridPainter({
    required this.controller,
  }) : super(repaint: controller.repaintGridBg);

  final FlexiKlineController controller;

  @override
  void paint(Canvas canvas, Size size) {
    if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintGrid');
    try {
      controller.paintGrid(canvas, size);
    } finally {
      if (kProfileMode) FlutterTimeline.finishSync();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }
}

class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.controller,
  }) : super(repaint: controller.repaintChart);

  final FlexiKlineController controller;

  @override
  void paint(Canvas canvas, Size size) {
    if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintChart');
    try {
      controller.paintChart(canvas, size);
    } finally {
      if (kProfileMode) FlutterTimeline.finishSync();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }
}

class DrawPainter extends CustomPainter {
  DrawPainter({
    required this.controller,
  }) : super(repaint: controller.repaintDraw);

  final FlexiKlineController controller;

  @override
  void paint(Canvas canvas, Size size) {
    // 早退在此是为了省掉 save/clipRect; paintDraw 内部同样查这个判据(它是 public, 可能被直接调)。
    if (!controller.shouldPaintDraw) return;

    try {
      canvas.save();
      canvas.clipRect(controller.mainRect);

      if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintDraw');
      try {
        controller.paintDraw(canvas, size);
      } finally {
        if (kProfileMode) FlutterTimeline.finishSync();
      }
    } finally {
      canvas.restore();
    }

    controller.drawStateAxisTicksText(canvas, size);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }
}

class CrossPainter extends CustomPainter {
  CrossPainter({
    required this.controller,
  }) : super(repaint: controller.repaintCross);

  final FlexiKlineController controller;

  @override
  void paint(Canvas canvas, Size size) {
    try {
      canvas.save();
      canvas.clipRect(controller.canvasRect);

      if (kProfileMode) FlutterTimeline.startSync('Flexi-PaintCross');
      try {
        controller.paintCross(canvas, size);
      } finally {
        if (kProfileMode) FlutterTimeline.finishSync();
      }
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }
}
