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

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../extension/geometry_ext.dart';
import '../framework/draw/overlay.dart';
import '../utils/algorithm_util.dart';
import 'frame_coalesced_callback.dart';
import 'gesture_detector_widget.dart';
import 'touch_double_tap_gesture_recognizer.dart';
import 'touch_gesture_owner.dart';
import 'touch_long_press_gesture_recognizer.dart';
import 'touch_scale_gesture_recognizer.dart';

/// 双指缩放时减速后比例的最小可感知增量; 按默认 `scaleSpeed` 10 折合蜡烛宽度约 0.01 px。
const double _kScaleUpdateEpsilon = 0.001;

class TouchGestureDetector extends GestureDetectorWidget {
  const TouchGestureDetector({
    super.key,
    required super.controller,
    super.onDoubleTap,
    this.immediateTouchTap = false,
  });

  /// 见 [FlexiKlineWidget.immediateTouchTap]。
  final bool immediateTouchTap;

  @override
  GestureDetectorState<TouchGestureDetector> createState() => _TouchGestureDetectorState();
}

class _TouchGestureDetectorState extends GestureDetectorState<TouchGestureDetector> {
  @override
  String get logTag => 'TouchGesture';

  /// 一次触摸序列（第一指按下 → 全部指针离开）的全部状态。
  ///
  /// 收进一个对象而不是平铺成十来个字段：这批状态的生命周期一致，收尾时整个丢弃即可，
  /// 不必逐个核对标志位是否都复位了。「有手势在进行」的判据见 [_TouchSession.isActive]。
  _TouchSession? _session;

  /// 第一指按下时停止了惯性动画，本轮点击和长按不生效。
  bool _pressStoppedAnimation = false;

  /// 长按的上一帧位置，帧间增量的基准；非空即代表长按已向业务侧认领。
  ///
  /// 不进 [_session] 有两个理由：长按赢下竞技场即意味着 Scale 被 reject，与归属驱动互斥；
  /// 它的收尾在 [onLongPressEnd]，晚于活跃指针归零。
  Offset? _longPressLast;

  /// immediateTouchTap 下的双击识别器，由 [RawGestureDetector] 创建并持有，[onTapUp] 经它登记第一下。
  TouchDoubleTapGestureRecognizer? _doubleTap;

  /// 移动类更新按帧合并, 见 [FrameCoalescedCallback]; 各自的收尾回调先 flush。
  late final _scaleUpdate = FrameCoalescedCallback<ScaleUpdateDetails>(onScaleUpdate);
  late final _longPressMoveUpdate = FrameCoalescedCallback<LongPressMoveUpdateDetails>(onLongPressMoveUpdate);

  @override
  void dispose() {
    _scaleUpdate.cancel();
    _longPressMoveUpdate.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(TouchGestureDetector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 关闭后识别器随之销毁，不留悬空引用；开启时由工厂在 build 里重新赋值。
    if (!widget.immediateTouchTap) _doubleTap = null;
  }

  /// 外层可滚动容器的裁决阈值，也是兜底归属的抢占阈值。
  ///
  /// 不能降到落点归属那个更小的 claimSlop：[TapGestureRecognizer] 的
  /// `preAcceptSlopTolerance` 就是同一个 `touchSlop`，提前抢占会在它自我 reject 之前把它
  /// 踢出竞技场，「点图表看十字线」就变成了平移。
  double get _hitSlop => MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;

  @override
  Widget build(BuildContext context) {
    // [RawGestureDetector] 不像 [GestureDetector] 那样自动注入 gestureSettings, 必须
    // 逐个识别器手动注入: 漏了会让所有识别器退回框架常量, 丢掉平台适配, 并让
    // [TouchScaleGestureRecognizer] 的抢占阈值按 kTouchSlop 而非设备值计算。
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    return Listener(
      key: const ValueKey('TouchListener'),
      behavior: HitTestBehavior.translucent,
      onPointerDown: onPointerDown,
      onPointerMove: onPointerMove,
      onPointerUp: onPointerUp,
      onPointerCancel: onPointerCancel,
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,

        /// map 的插入顺序即竞技场加入顺序，保持与 [GestureDetector] 一致：Tap 在最前。
        gestures: <Type, GestureRecognizerFactory>{
          /// 点击
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            () => TapGestureRecognizer(debugOwner: this),
            (instance) => instance
              ..onTapUp = onTapUp
              ..gestureSettings = gestureSettings,
          ),

          /// 双击
          if (widget.immediateTouchTap)
            /// 第一下由 [onTapUp] 登记, 只有第二下进竞技场, 单击不等超时。
            TouchDoubleTapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TouchDoubleTapGestureRecognizer>(
              () => TouchDoubleTapGestureRecognizer(debugOwner: this),
              (instance) {
                _doubleTap = instance
                  ..onDoubleTap = widget.onDoubleTap
                  ..gestureSettings = gestureSettings;
              },
            )
          else
            /// 第一下抬起后占住竞技场, 单击等双击超时才确认。
            DoubleTapGestureRecognizer: GestureRecognizerFactoryWithHandlers<DoubleTapGestureRecognizer>(
              () => DoubleTapGestureRecognizer(debugOwner: this),
              (instance) => instance
                ..onDoubleTapDown = widget.onDoubleTap == null ? null : onDoubleTapDown
                ..onDoubleTap = widget.onDoubleTap == null ? null : onDoubleTap
                ..gestureSettings = gestureSettings,
            ),

          /// 长按
          TouchLongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<TouchLongPressGestureRecognizer>(
            () => TouchLongPressGestureRecognizer(
              debugOwner: this,
              // 无副作用: deadline 到点时只读已判定的归属。
              shouldYieldToOwner: () => _session?.owner?.suppressesLongPress == true,
            ),
            (instance) => instance
              ..onLongPressStart = onLongPressStart
              ..onLongPressMoveUpdate = _longPressMoveUpdate.call
              ..onLongPressEnd = onLongPressEnd
              ..onLongPressCancel = onLongPressEnd
              ..gestureSettings = gestureSettings,
          ),

          /// 移动 缩放
          TouchScaleGestureRecognizer: GestureRecognizerFactoryWithHandlers<TouchScaleGestureRecognizer>(
            () => TouchScaleGestureRecognizer(
              debugOwner: this,
              claimSlopFactor: gestureConfig.dragClaimSlopFactor,
              // 回调必须无副作用: 归属只由 [onPointerDown] / [onPointerMove] 按第一指写入, 在此
              // 顺手记会让非第一指也能改写它(外层赢下本轮后 recognizer 放掉全部指针, 之后落下
              // 的指针会被当成新的第一指再问一次)。
              shouldClaimOnSlop: () => _session?.owner != null && _doubleTap?.isTrackingSecondTap != true,
            ),
            (instance) => instance
              ..onStart = onScaleStart
              ..onUpdate = _scaleUpdate.call
              ..onEnd = onScaleEnd
              // [GestureDetector] 会显式设为 start, 而 [ScaleGestureRecognizer] 构造默认是
              // down: down 不在 accept 时重置 _initialSpan, 双指缩放首帧的 scale 已偏离 1.0,
              // 表现为缩放一上手跳一下。
              ..dragStartBehavior = DragStartBehavior.start
              ..gestureSettings = gestureSettings,
          ),
        },
        child: const SizedBox.expand(),
      ),
    );
  }

  void onPointerDown(PointerDownEvent event) {
    final position = event.localPosition;
    final current = _session;
    // 归属与位置基准只认第一指: 归属独占整个 pointer session, 后续指针既不重判归属,
    // 也不改写锚点。
    if (current != null && current.isActive) {
      current.pointers[event.pointer] = position;
      current.initialSpan = current.span;
      return;
    }

    // 判据是 isActive 而非 `!= null`: 图表兜底在指针归零后仍留着 session 等最终一次
    // [onScaleEnd], 而那次 onEnd 可能缺席。残留在这里被新 session 覆盖, 自愈, 不需要
    // 另一条清理路径。
    final session = _session = _TouchSession(event);
    _pressStoppedAnimation = animationController != null;
    if (_pressStoppedAnimation) stopPositionAnimation();
    // initialSpan 保持 0: 单指的 span 恒为 0。
    session.pointers[event.pointer] = position;
    final owner = session.owner = TouchGestureOwner.resolveLanded(controller, position);
    if (owner != null) logd('onPointerDown owner:${owner.name} position:$position');
  }

  /// 原始移动：记录第一指位置，落点无归属时判定兜底归属。不驱动任何业务。
  ///
  /// 位置不取 [ScaleUpdateDetails.localFocalPoint]：多指时它是质心，第二指落下会把位置拽
  /// 到两指中点，而归属独占整个 session、本就不该受第二指影响。
  ///
  /// 兜底判定放在这里而非 recognizer：外层 [Listener] 在命中路径中先于 `GestureBinding`
  /// 收到同一个 move 事件，「本事件判定、本事件抢占」因此成立；而外层 Scrollable 的识别器
  /// 在 `pointerRouter` 里排在图表之后，同一事件内图表先赢。判定出归属即满足
  /// [TouchScaleGestureRecognizer] 的抢占条件（[_hitSlop] 恒大于它的 claimSlop）。竞技场
  /// 已被外层赢下时判定照样执行，此时抢占是空操作、`onScaleStart` 也不会来。
  void onPointerMove(PointerMoveEvent event) {
    final session = _session;
    // 卸载不取消指针, 后续 move 仍沿缓存的命中路径送达, 此时已不能读 context。
    if (session == null || !mounted) return;
    session.pointers[event.pointer] = event.localPosition;
    if (event.pointer == session.pointer) session.latestPosition = event.localPosition;
    if (session.owner != null) return;

    final owner = TouchGestureOwner.resolveChartFallback(
      controller,
      downPosition: session.downPosition,
      delta: session.delta,
      spanDelta: session.spanDelta,
      hitSlop: _hitSlop,
    );
    if (owner == null) return;
    session.owner = owner;
    logd('onPointerMove fallback owner:${owner.name}');
  }

  void onPointerUp(PointerUpEvent event) => _pointerEnd(event);

  void onPointerCancel(PointerCancelEvent event) => _pointerEnd(event);

  void _pointerEnd(PointerEvent event) {
    // 抬手前最后一次移动先生效, 落点族的收尾要用到它。
    _scaleUpdate.flush();
    final session = _session;
    if (session == null) return;
    session.pointers.remove(event.pointer);
    session.initialSpan = session.span;
    session.canceled = session.canceled || event is PointerCancelEvent;
    if (session.isActive) return;

    // 卸载后迟到的抬手仍要收尾拖动, 但 controller 可能已随宿主一起销毁。
    if (!controller.isMounted) {
      _session = null;
      return;
    }

    final owner = session.owner;
    if (owner != null && owner.isChartFallback) {
      // 兜底族的收尾要用 recognizer 维护的抬手速度, 交给紧随其后的 [onScaleEnd]。锚点为空
      // 说明上一段已提交、剩余指针又没再移动, 不会再有 onScaleEnd。惯性不可能
      // 发生, 但 session 级的 loadMore 仍要在这里补上。
      if (session.anchor != null) return;
      controller.checkAndLoadMoreCandlesWhenPanEnd();
    } else if (session.anchor != null) {
      // 落点族就地收尾。锚点为空即归属已定却没抢赢竞技场(落点被双击吃掉、down 后立即
      // cancel), 无需收尾, session 随下面一行整体丢弃。
      _finishSession(session, velocity: Offset.zero);
    }
    _session = null;
  }

  /// 点击
  void onTapUp(TapUpDetails details) {
    if (_pressStoppedAnimation) return;
    if (controller.isDrawVisible) {
      switch (drawState) {
        case Drawing():
          final pointerOffset = drawState.pointerOffset;
          if (pointerOffset != null && pointerOffset.isFinite) {
            logd('onTapUp draw(drawing) confirm pointer:$pointerOffset');
            controller.onDrawConfirm(pointerOffset);
          }
          return;
        case Editing():
          final offset = details.localPosition;
          final object = controller.hitTestDrawObject(offset);
          if (object != null && object != drawState.object) {
            logd('onTapUp draw(editing) switch object:$object');
            controller.onDrawSelect(object);
          } else {
            logd('onTapUp draw(editing) confirm offset:$offset');
            controller.onDrawConfirm(offset);
          }
          return;
        case Exited():
        case Prepared():
          break;
      }
    }

    // 指标控件(如最后价标签)先于绘制对象选中, 避免被命中区较大的绘制对象遮挡。
    if (controller.onTap(details.localPosition)) {
      logd('onTapUp handled! :$details');
      return;
    }

    if (controller.isDrawVisible) {
      final selectable = drawState is Prepared || (drawState is Exited && controller.drawConfig.allowSelectWhenExit);
      final object = selectable ? controller.hitTestDrawObject(details.localPosition) : null;
      if (object != null) {
        logd('onTapUp draw select object:$object');
        controller.onDrawSelect(object);
        return;
      }
    }

    logd('onTapUp cross toggle details:$details');
    // 只有空白画布上的单击才算双击的第一下，画线与指标控件消费的点击连点仍是单击。
    _doubleTap?.armFirstTap(details.globalPosition);
    // 点击语义: 未开则开、已开则关。跟随类输入走 onCrossFollow, 不是这里。
    controller.onCrossToggle(details.localPosition);
  }

  /// 平移/缩放开始：为当前归属建立驱动状态。
  void onScaleStart(ScaleStartDetails details) {
    _scaleUpdate.flush();
    final session = _session;
    if (session == null) return;
    final focalPoint = details.localFocalPoint;

    final landed = session.owner;
    if (landed != null && !landed.isChartFallback) {
      // [ScaleGestureRecognizer] 在指针增减时会先派发一次 onEnd、再于下一次 move 重新
      // onStart, 一轮手势因此被拆成多段。归属独占整个序列, 锚点与业务认领只做第一次。
      if (session.anchor != null) return;
      if (_claim(session, landed, focalPoint)) return;
      // 目标在 down 与 start 之间消失(数据刷新令 overlay 或 PaintObject 不复存在)。
      // 竞技场已抢到、外层已被 reject, 废掉手势等于白拿, 降级为图表兜底。
      logd('onScaleStart owner:${landed.name} claim failed, fallback to chart.');
    }

    // 落点无归属，或原目标在 down 与 start 之间消失时，沿用既有图表兜底。
    stopPositionAnimation();
    // 按意图分派而非按指数(`pointerCount > 1`): 双指同向横向移动时 span 未变, 判成缩放会让
    // `details.scale` 恒等于 1.0, 图表赢了竞技场却原地不动。
    //
    // 每一段 start 都重判: [ScaleGestureRecognizer] 在指针增减时把手势拆成多段 start/end,
    // 上一段已由 [onScaleEnd] 提交, 沿用旧归属会让「双指缩放后抬起一指」卡在缩放态上
    // (单指 span 恒为 0, 缩放再不响应, 也不肯退回平移)。
    //
    // 判定不出来时仍归平移: 竞技场已由原生阈值赢下, 平移好过原地不动。
    final owner =
        TouchGestureOwner.resolveChartFallback(
          controller,
          downPosition: session.downPosition,
          delta: session.delta,
          spanDelta: session.spanDelta,
          hitSlop: _hitSlop,
        ) ??
        TouchGestureOwner.chartPan;
    session.owner = owner;
    _claim(session, owner, focalPoint);
  }

  /// 为 [owner] 解析锚点并向业务侧认领目标，成功则写入 [_TouchSession.anchor]。
  ///
  /// 返回 false 表示锚点或目标已失效（只发生在落点族），调用方应降级为图表兜底。
  ///
  /// case 顺序与 [TouchGestureOwner] 的声明顺序一致，而声明顺序就是归属优先级；
  /// [onScaleUpdate] 与 [_finishSession] 的 switch 同序，任一归属的三段生命周期落在同一位置。
  ///
  /// [owner] 恒为 `session.owner` 的非空形式；[fallbackOrigin] 只有兜底族会用到。
  bool _claim(
    _TouchSession session,
    TouchGestureOwner owner,
    Offset fallbackOrigin,
  ) {
    final down = session.downPosition;
    // 兜底族的锚点是多指质心(缩放必须如此, 平移用质心也更抗抖); 落点族的锚点由归属自己给出,
    // 为 null 即目标已消失。
    final origin = owner.isChartFallback ? fallbackOrigin : owner.resolveAnchor(controller, down);
    if (origin == null) return false;

    switch (owner) {
      case TouchGestureOwner.drawDrawing:
      case TouchGestureOwner.cross:
      case TouchGestureOwner.zoomSlider:
        break;
      case TouchGestureOwner.drawEditing:
        // 命中与位移基准都取按下位置, 两个理由缺一不可:
        // 1. 命中准: 识别时刻位置距按下点相差一个 slop, 远超
        //    [DrawConfig.hitTestMinDistance] 的 10px, 沿线方向之外必然脱靶。
        // 2. 跟手: [DrawBinding.onDrawMoveUpdate] 整体平移吃的是帧间增量, 以按下位置为
        //    基准时首帧增量恰好补上按下到识别之间的真实位移; 换成识别位置则首帧为 0,
        //    线永久滞后一个 slop。
        logd('onScaleStart draw > down:$down');
        if (!controller.onDrawMoveStart(origin)) return false;
      case TouchGestureOwner.paintObject:
        if (!controller.onPaintObjectDragStart(down)) return false;
        logd('onScaleStart paintObject drag down:$down');
        stopPositionAnimation();
      case TouchGestureOwner.chartScale:
        logd('onScaleStart scale focal:$origin');
      case TouchGestureOwner.chartPan:
        logd('onScaleStart pan focal:$origin');
    }

    session.anchor = origin;
    session.lastDrive = origin;
    session.lastScale = 1.0;
    return true;
  }

  /// 平移/缩放中...
  void onScaleUpdate(ScaleUpdateDetails details) {
    final session = _session;
    final anchor = session?.anchor;
    final owner = session?.owner;
    if (session == null || anchor == null || owner == null) {
      logd('onScaleUpdate not claimed! details:$details');
      return;
    }

    if (!owner.isChartFallback) {
      // 落点族的坐标恒为「锚点 + 第一指总位移」, 不累加增量: 同一帧的中间事件已被合并掉。
      final newOffset = anchor + session.delta;
      switch (owner) {
        case TouchGestureOwner.drawDrawing:
          controller.onDrawUpdate(newOffset);
          session.lastDrive = newOffset;
        case TouchGestureOwner.drawEditing:
          controller.onDrawMoveUpdate(newOffset, newOffset - session.lastDrive);
          session.lastDrive = newOffset;
        case TouchGestureOwner.cross:
          final clamped = newOffset.clamp(controller.canvasRect);
          controller.onCrossUpdate(clamped);
          session.lastDrive = clamped;
        case TouchGestureOwner.paintObject:
          // 不做区域钳制: 是否限制在图表内由绘制对象自行决定.
          controller.onPaintObjectDragUpdate(newOffset, newOffset - session.lastDrive);
          session.lastDrive = newOffset;
        case TouchGestureOwner.zoomSlider:
          final dyDelta = newOffset.dy - session.lastDrive.dy;
          session.lastDrive = newOffset;
          if (session.zoomStarted) {
            controller.onChartZoomUpdate(newOffset.dy);
          } else if (dyDelta.abs() >= gestureConfig.zoomStartMinDistance && controller.onChartZoomStart(newOffset)) {
            // 抢占决定「手势归 zoom」, zoomStartMinDistance 决定「缩放何时真正开始」,
            // 两个阈值语义不同, 不合并。
            stopPositionAnimation();
            session.zoomStarted = true;
          }
        // 到不了这里: 兜底归属的位置来源是多指质心, 由下面的分支驱动。
        case TouchGestureOwner.chartScale || TouchGestureOwner.chartPan:
          break;
      }
      return;
    }

    // 兜底族的位置来源是多指质心, 不是第一指。
    final position = details.localFocalPoint;

    // chartPan 单向切到 chartScale: 双指刚落下、还没张开就横向移了一点会被判为 chartPan,
    // 而指针数量没变就不会重新派发 start, 不在这里切换的话用户随后张开手指想缩放就永久
    // 失效。反向不切: 缩放一旦开始, 中途转平移会让 initialSpan 基准失去意义; 抬起一指
    // 是另一回事, 指针数量变化会重新派发 start 由 [onScaleStart] 重判。
    //
    // 阈值用 [kScaleSlop] 而非 [TouchGestureOwner.resolveChartFallback] 的抢占判据: 两者
    // 语义不同, 不要合并。抢占要跟外层可滚动容器赛跑、必须灵敏; 族内切换要稳, 过敏会让
    // 平移中途乱缩放 —— 此刻竞技场早已赢下, 没有赛跑对手。
    if (owner == TouchGestureOwner.chartPan && gestureConfig.enableScale && session.spanDelta.abs() > kScaleSlop) {
      logd('onScaleUpdate pan > scale focal:$position');
      session.owner = TouchGestureOwner.chartScale;
      // 平移这一段到此结束, 派发平移事件; Y 轴区间照常平滑。
      controller.onChartPanEnd();
      session.anchor = position;
      session.lastDrive = position;
      // 以切换时刻的实际缩放为基准: 从 1.0 起算会把按下到切换之间的间距变化一次性吃掉。
      session.lastScale = scaledDecelerate(details.scale);
      // 本帧只切换: 增量基准刚重设, 本帧增量恒为 0, 算不出任何宽度变化, 驱动要等下一帧。
      return;
    }

    // 按归属分派, 不按输入设备或指针数: 归属已在 [onScaleStart] 判定, 再照别的判据分派
    // 一次只会多出一套要保持同步的判据。
    if (owner == TouchGestureOwner.chartScale) {
      final newScale = scaledDecelerate(details.scale);
      // 两侧都用减速后的比例, 缩小方向的小增量才不会被阈值整帧跳过。
      if ((newScale - session.lastScale).abs() > _kScaleUpdateEpsilon) {
        controller.onChartScaleBy(newScale - session.lastScale, focalDx: position.dx);
        session.lastScale = newScale;
        session.lastDrive = position;
      }
    } else {
      final clamped = position.clamp(controller.canvasRect);
      final step = clamped - session.lastDrive;
      // 副区起手的拖动只平移蜡烛: dy 不交给图表。
      controller.onChartMove(
        controller.canShiftZoomPrice(session.downPosition) ? step : Offset(step.dx, 0),
      );
      session.lastDrive = clamped;
    }
  }

  /// 图表兜底手势（平移 / 缩放）的结束。
  ///
  /// 这里结束的是 [ScaleGestureRecognizer] 的一个 **segment**，不是一轮 pointer session：
  /// 任何指针增减都会让它先派发一次 onEnd、退回 accepted，下一次移动再重新 onStart。所以
  /// [ScaleEndDetails.pointerCount] 大于 0 时只提交本段写进业务的状态，惯性平移与 loadMore
  /// 属于整个 session，只在最后一段做。混用两者的后果是双指同向平移抬起一指就启动惯性，
  /// 而剩余手指还在屏幕上继续拖，两个源同时改 `paintDxOffset`。
  ///
  /// 落点归属不走这里，收尾在活跃指针归零处（原因见 [_finishSession]）。
  void onScaleEnd(ScaleEndDetails details) {
    _scaleUpdate.flush();
    final session = _session;
    if (session == null) return;
    final owner = session.owner;
    if (owner == null || !owner.isChartFallback || session.anchor == null) return;

    // candleWidth 按段落库: 双指缩放后抬起一指, 本段缩放的结果就该定下来。
    final isScale = owner == TouchGestureOwner.chartScale;
    if (isScale) controller.onChartScaleEnd();

    if (details.pointerCount > 0) {
      logd('onScaleEnd segment end, ${details.pointerCount} pointer(s) left.');
      // 平移事件同样按段派发; 下一段由 [onScaleStart] 重判归属并重新认领。
      if (!isScale) controller.onChartPanEnd();
      // 置空即宣告「本段已提交」: 指针随后归零时 [_pointerEnd] 据此知道不会再有最终 onEnd。
      session.anchor = null;
      return;
    }

    // <0: 从右向左滑动; >0: 从左向右滑动。
    _finishSession(session, velocity: details.velocity.pixelsPerSecond);
    _session = null;
  }

  /// 收尾整轮 pointer session：按归属提交或回滚业务状态。
  ///
  /// 两个调用点：落点归属在活跃指针归零时（[_pointerEnd]，[velocity] 恒为零），图表兜底在
  /// 最终一次 [onScaleEnd] 时（带系统维护的抬手速度）。
  ///
  /// 落点归属不挂 [onScaleEnd]：指针增减会把一轮 session 拆成多段，挂在那里会让第二指落下
  /// 就提前提交；而最终一次 onEnd 还可能缺席（上一段结束后剩余指针没再移动就抬起）。它的
  /// 收尾又不需要抬手速度，所以指针归零是更可靠的落点。
  ///
  /// case 顺序与 [_startDrive]、[onScaleUpdate] 一致，即 [TouchGestureOwner] 的声明顺序。
  void _finishSession(_TouchSession session, {required Offset velocity}) {
    final owner = session.owner;
    if (session.anchor == null || owner == null) return;

    switch (owner) {
      case TouchGestureOwner.drawDrawing:
        // 拖动只移动当前绘制点, 不确认它: 确认是独立的一次点击, 由 Tap 赢下竞技场后经
        // [onTapUp] 完成。抢占前也是这个语义 —— [TapGestureRecognizer] 的
        // `postAcceptSlopTolerance` 就是 `touchSlop`, 位移越过它之后 Tap 会自我 reject 并
        // 停止跟踪, `onTapUp` 根本不会来, 所以拖完从来不确认。
        break;
      case TouchGestureOwner.drawEditing:
        controller.onDrawMoveEnd();
      case TouchGestureOwner.cross:
        // 不关闭十字线: cross 是「点击进入、再次点击退出」的模式, 中间的平移只移动十字线。
        break;
      case TouchGestureOwner.paintObject:
        // 本轮出现过 Cancel 即回滚: 系统接管了手势, 用户并未确认这次拖动。
        if (session.canceled) {
          controller.cancelPaintObjectDrag();
        } else {
          controller.onPaintObjectDragEnd();
        }
      case TouchGestureOwner.zoomSlider:
        if (session.zoomStarted) controller.onChartZoomEnd();
      case TouchGestureOwner.chartScale:
        controller.checkAndLoadMoreCandlesWhenPanEnd();
      case TouchGestureOwner.chartPan:
        _finishChartPan(session, velocity.dx);
    }
  }

  /// chartPan 的 session 收尾：够条件就按抬手速度做惯性平移，否则就地结束。
  ///
  /// 两条路径都要检查 loadMore，惯性路径额外把预测的终点传进去，让预加载提前发生。
  void _finishChartPan(_TouchSession session, double velocity) {
    final inertial = resolveInertialPan(velocity, canceled: session.canceled);

    if (inertial == null) {
      logd('_finishChartPan no inertial movement, velocity:$velocity canceled:${session.canceled}');
      controller.onChartPanEnd();
      controller.checkAndLoadMoreCandlesWhenPanEnd();
      return;
    }

    final (:distance, :duration) = inertial;
    controller.checkAndLoadMoreCandlesWhenPanEnd(panDistance: distance, panDuration: duration.inMilliseconds);
    logi(
      '_finishChartPan inertial movement, velocity:$velocity distance:$distance duration:${duration.inMilliseconds}',
    );
    // 动画自带差分游标驱动 onChartMove, 不消费 session 的状态。
    final from = session.lastDrive.dx;
    animateToPosition(
      from,
      from + distance,
      panDuration: duration,
      tolerance: gestureConfig.tolerance,
      onCompleted: controller.onChartPanEnd,
    );
  }

  /// 长按
  ///
  /// 如果当前正在crossing中时, 不触发后续的长按逻辑.
  void onLongPressStart(LongPressStartDetails details) {
    if (_pressStoppedAnimation) return;
    if (!gestureConfig.enableLongPress || controller.isCrossing) {
      logd('onLongPressStart ignore! > crossing:${controller.isCrossing}');
      return;
    }

    final position = details.localPosition;
    if (controller.isDrawVisible && drawState.isOngoing) {
      if (drawState.isDrawing) {
        // 未完成的暂不允许移动
        return;
      }
      if (drawState.object?.lock == true) return;
      logd('onLongPressStart draw > details:$details');
      if (controller.onDrawMoveStart(position)) _longPressLast = position;
    } else if (!controller.isCrossing && controller.onGridResizeStart(position)) {
      logd('onLongPressStart move > details:$details');
      _longPressLast = position;
    } else {
      logd('onLongPressStart cross > details:$details');
      // 长按到此处必然未在 crossing(方法开头已守卫), 所以 toggle 恒为「开启」。
      if (controller.onCrossToggle(position)) _longPressLast = position;
    }
  }

  void onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final last = _longPressLast;
    if (!gestureConfig.enableLongPress || last == null) {
      return;
    }
    // 三条分支共用同一个差分基准, 位置更新与分派无关, 提到分支之前。
    final position = details.localPosition;
    _longPressLast = position;
    if (controller.isDrawVisible && drawState.isOngoing) {
      controller.onDrawMoveUpdate(position, position - last);
    } else if (controller.isStartDragGrid) {
      controller.onGridResizeUpdate(position.dy - last.dy);
    } else {
      controller.onCrossUpdate(position);
    }
  }

  /// 长按抬起或被系统取消时收尾。
  void onLongPressEnd([LongPressEndDetails? details]) {
    _longPressMoveUpdate.flush();
    if (!gestureConfig.enableLongPress || _longPressLast == null) return;
    if (controller.isDrawVisible && drawState.isOngoing) {
      controller.onDrawMoveEnd();
    } else if (controller.isStartDragGrid) {
      controller.onGridResizeEnd();
    } else if (!gestureConfig.keepCrossAfterLongPress) {
      // 长按结束, 尝试取消Cross事件.
      controller.requestCancelCross();
    }
    _longPressLast = null;
  }
}

/// 一次触摸序列（第一指按下 → 全部指针离开）的状态，字段按「输入 → 归属 → 业务」三组排列。
class _TouchSession {
  _TouchSession(PointerDownEvent event)
    : pointer = event.pointer,
      downPosition = event.localPosition,
      latestPosition = event.localPosition;

  // ── 输入 ──

  /// 第一指。归属与位移基准只认它：多指质心会在第二指落下时突跳，而归属独占整个序列。
  final int pointer;
  final Offset downPosition;

  /// 第一指的最新位置。
  ///
  /// 必须独立存字段而不是读 [pointers]：第一指抬起而其他指针仍在屏幕上时，[pointers] 里
  /// 已经没有它，位移基准会突然归零。
  Offset latestPosition;

  /// 全部活跃指针的最新位置。`length` 即活跃指针数，`values` 用于算指间距。
  final Map<int, Offset> pointers = <int, Offset>{};

  /// 指针集合上次变化时的指间距，[spanDelta] 的基准。
  ///
  /// 与 [ScaleGestureRecognizer] 的 `_reconfigure` 同步：任何指针增减都重设，否则第二指
  /// 落下那一刻的既有间距会被算成用户张开的量。
  double initialSpan = 0;

  // ── 归属 ──

  /// 当前归属：落点归属在 `onPointerDown` 判定，兜底归属在 `onPointerMove` 判定。
  ///
  /// 本轮内不因业务状态或指针数变化而改变，两处例外都在图表兜底族内：`onScaleStart` 认领
  /// 失败时降级，`onScaleUpdate` 允许 chartPan 单向切到 chartScale。
  TouchGestureOwner? owner;

  // ── 业务 ──

  /// 位移锚点，在 Scale 赢下竞技场（`onScaleStart`）后建立。
  ///
  /// 非空即代表「已抢赢且已向业务侧认领」，所以不需要额外的 claimed 标志。
  ///
  /// 落点族的锚点跨 segment 保持；兜底族在 `onScaleEnd(pointerCount > 0)` 置空，
  /// 因此「兜底族锚点非空」正是「当前 segment 仍活着、最终 onEnd 必来」的等价物。
  Offset? anchor;

  /// 上一帧派给业务的驱动位置，帧间增量的基准。
  ///
  /// Controller API 只接受已算好的增量，差分基准因此归手势层持有：一轮手势的起止只有
  /// 这里知道。与 [anchor] 同时赋值（`onScaleStart`），随 session 整体丢弃。
  Offset lastDrive = Offset.zero;

  /// 上一帧的缩放比例（decelerated 口径），`onChartScaleBy` 的增量基准。
  double lastScale = 1.0;

  /// 本轮是否出现过 [PointerCancelEvent]。
  ///
  /// 必须跨整个 session 累积而不是只看最后离场的事件：Cancel 可能发生在非末指，此时末指
  /// 仍是正常的 [PointerUpEvent]，只看它会把被系统打断的手势误当成正常提交。
  bool canceled = false;

  /// zoom slider 拖拽是否已正式开始（通过了最小距离检查且 onChartZoomStart 返回 true）。
  bool zoomStarted = false;

  /// 是否还有活跃指针。
  ///
  /// 「有手势在进行」的判据走这里而不是 `_session != null`：图表兜底在指针归零后仍要留着
  /// session 等最终一次 `onScaleEnd`——那是唯一能拿到系统抬手速度的地方——那段窗口里 session
  /// 非空却已无活跃指针。
  bool get isActive => pointers.isNotEmpty;

  /// 第一指从按下点到最新点的累计位移。
  Offset get delta => latestPosition - downPosition;

  /// 各指到质心的平均距离，口径与 [ScaleGestureRecognizer] 一致（两指时等于间距的一半）。
  ///
  /// 同口径才能让 [kScaleSlop] 在 chartPan → chartScale 的切换判据里与原生识别器表达同一
  /// 件事。抢占判据是另一个量纲（指间距变化，见 [TouchGestureOwner.resolveChartFallback]）。
  double get span {
    final count = pointers.length;
    if (count < 2) return 0;
    var focalPoint = Offset.zero;
    for (final position in pointers.values) {
      focalPoint += position;
    }
    focalPoint /= count.toDouble();
    var totalDeviation = 0.0;
    for (final position in pointers.values) {
      totalDeviation += (focalPoint - position).distance;
    }
    return totalDeviation / count;
  }

  /// 指间距相对 [initialSpan] 的变化量，正为张开、负为收拢。
  double get spanDelta => span - initialSpan;
}
