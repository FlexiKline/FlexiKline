import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';

import '../config/gesture_config/gesture_config.dart';
import '../config/tolerance_config/tolerance_config.dart';
import '../constant.dart';
import '../framework/draw/overlay.dart';
import '../framework/logger.dart';
import '../kline_controller.dart';
import '../utils/algorithm_util.dart';

/// 双击回调，[position] 为第二下按下的落点（画布坐标）。
typedef FlexiDoubleTapCallback = void Function(Offset position);

abstract class GestureDetectorWidget extends StatefulWidget {
  const GestureDetectorWidget({
    super.key,
    required this.controller,
    this.onDoubleTap,
  });

  final FlexiKlineController controller;
  final FlexiDoubleTapCallback? onDoubleTap;

  @override
  GestureDetectorState<GestureDetectorWidget> createState();
}

abstract class GestureDetectorState<T extends GestureDetectorWidget> extends State<T>
    with TickerProviderStateMixin, FlexiLog {
  AnimationController? animationController;

  FlexiKlineController get controller => widget.controller;

  GestureConfig get gestureConfig => widget.controller.gestureConfig;

  DrawState get drawState => controller.drawState;

  @override
  void initState() {
    super.initState();
    logger = controller.logger;
    controller.moveToPositionCallback = moveToPosition;
    controller.interruptPositionAnimationCallback = _interruptPositionAnimation;
  }

  @override
  void dispose() {
    cancelPositionAnimation();
    // 新 detector 的 initState 可能早于本 dispose, 只清自己登记的回调。
    if (controller.moveToPositionCallback == moveToPosition) controller.moveToPositionCallback = null;
    if (controller.interruptPositionAnimationCallback == _interruptPositionAnimation) {
      controller.interruptPositionAnimationCallback = null;
    }
    super.dispose();
  }

  /// 数据整段替换复位偏移前打断位置动画; 与 [stopPositionAnimation] 不同, 不取消展开动画。
  void _interruptPositionAnimation() {
    if (animationController == null) return;
    cancelPositionAnimation();
    controller.onChartPanEnd();
  }

  Offset? _doubleTapPosition;

  /// [DoubleTapGestureRecognizer] 的回调。宿主未设 [GestureDetectorWidget.onDoubleTap] 时不挂，识别器不进竞技场，
  /// 单击不必等双击超时。
  @protected
  void onDoubleTapDown(TapDownDetails details) => _doubleTapPosition = details.localPosition;

  @protected
  void onDoubleTap() {
    final position = _doubleTapPosition;
    _doubleTapPosition = null;
    if (position != null) widget.onDoubleTap?.call(position);
  }

  /// 惯性平移的准入判定：够条件则返回预测的平移距离与时长，否则返回 null。
  ///
  /// [canceled] 为本轮是否出现过 `PointerCancel`。cancel 意味着系统接管了手势（来电、
  /// 应用切后台、父级抢占），指针并非被主动甩出，继续滚动是错的——这条判据与输入设备
  /// 无关，两端同源。
  ///
  /// 判定与后续流程分开：抬手后要不要复位光标、清哪个 session，是两端各自的事。
  @protected
  ({double distance, Duration duration})? resolveInertialPan(
    double velocity, {
    required bool canceled,
  }) {
    if (canceled || !gestureConfig.enableInertialPan) return null;
    if (controller.klineData.isEmpty) return null;
    if (velocity < 0 && !controller.canPanRTL) return null;
    if (velocity > 0 && !controller.canPanLTR) return null;

    final tolerance = gestureConfig.tolerance;
    final (:distance, :duration) = calcuInertialPan(
      velocity,
      curveSlope: tolerance.curveSlope,
      distanceFactor: tolerance.distanceFactor,
      maxDuration: tolerance.maxDuration,
    );
    // 平移距离为 0 或不足 1ms, 无需继续平移。
    if (distance.abs() < precisionError || duration.inMilliseconds <= 1) return null;
    return (distance: distance, duration: duration);
  }

  /// 取消当前的位置动画。
  @protected
  void cancelPositionAnimation() {
    final current = animationController;
    animationController = null;
    current?.dispose();
  }

  /// 打断进行中的位置动画（惯性平移或指定日期定位），并归位它写下的平移平滑因子。
  ///
  /// [animateToPosition] 的 `onCompleted` 只在动画自然跑完时执行，被打断时不会。而动画每帧
  /// 都经 [ChartBinding.onChartMove] 写入 `_panSmoothFactor`，不归位会让 Y 轴的 minMax 一直
  /// 走插值、且 `clipRect` 停在 `canvasRect` 而非 `mainRect`。
  @protected
  void stopPositionAnimation() {
    controller.cancelReveal();
    if (animationController == null) return;
    cancelPositionAnimation();
    controller.onChartPanEnd();
  }

  /// 以动画的形式从[begin]移动到[end]指定位置。
  /// [duration] 为零时同步完成: 打断进行中的动画后一次性平移, 不经过 ticker 与帧等待。
  /// [duration] 为空时按位移距离计算时长, 见 [calcuMoveDuration].
  Future<bool> moveToPosition(double begin, double end, {Duration? duration}) {
    if (!mounted || !controller.isMounted) return Future.value(false);

    if (duration == Duration.zero) {
      cancelPositionAnimation();
      controller.onChartMove(Offset(end - begin, 0));
      controller.onChartPanEnd();
      return Future.value(true);
    }

    duration ??= Duration(
      milliseconds: calcuMoveDuration(
        (end - begin).abs(),
        maxDuration: gestureConfig.tolerance.maxDuration,
      ),
    );
    return animateToPosition(
      begin,
      end,
      panDuration: duration,
      onCompleted: controller.onChartPanEnd,
    );
  }

  /// 以动画的形式在[panDuration]内从[begin]移动到[end]指定位置
  /// [tolerance] 惯性平移参数
  /// [onCompleted] 动画完成回调
  @protected
  Future<bool> animateToPosition(
    double begin,
    double end, {
    required Duration panDuration,
    ToleranceConfig? tolerance,
    FutureOr<void> Function()? onCompleted,
  }) async {
    cancelPositionAnimation();
    if (!mounted || !controller.isMounted) return false;

    if ((begin - end).abs() < precisionError) {
      logd('animateToPosition begin:$begin end:$end no need to move!');
      await onCompleted?.call();
      await WidgetsBinding.instance.endOfFrame;
      return mounted && controller.isMounted;
    }

    final effectiveTolerance = tolerance ?? gestureConfig.tolerance;
    final current = AnimationController(
      vsync: this,
      duration: panDuration,
    );
    animationController = current;

    logd('animateToPosition begin:$begin end:$end panDuration:${panDuration.inMilliseconds}');
    final animation = Tween(
      begin: begin,
      end: end,
    ).chain(CurveTween(curve: effectiveTolerance.curve)).animate(current);

    // 差分基准: 动画每帧把位移增量交给 [ChartBinding.onChartMove], 纵向恒为 0。
    var last = begin;
    animation.addListener(() {
      final value = animation.value;
      final delta = value - last;
      last = value;
      final progress = current.value;
      final sf = effectiveTolerance.panSmoothFactor;
      final tp = effectiveTolerance.convergenceRatio;
      final smoothFactor = progress < tp ? sf : lerpDouble(sf, 1.0, (progress - tp) / (1.0 - tp))!;
      controller.onChartMove(Offset(delta, 0), smoothFactor: smoothFactor);
    });

    try {
      await current.forward().orCancel;
      await onCompleted?.call();
      await WidgetsBinding.instance.endOfFrame;
      return mounted && controller.isMounted;
    } on TickerCanceled {
      return false;
    } finally {
      if (identical(animationController, current)) {
        animationController = null;
        current.dispose();
      }
    }
  }
}
