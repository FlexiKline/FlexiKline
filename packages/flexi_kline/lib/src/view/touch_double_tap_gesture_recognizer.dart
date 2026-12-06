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

import 'dart:async';

import 'package:flutter/gestures.dart';

import 'gesture_detector_widget.dart';

/// 图表专用双击识别器：只为第二下加入竞技场，第一下的单击不必等双击超时。
///
/// 单击生效后由调用方经 [armFirstTap] 登记第一下；其后 [kDoubleTapMinTime] 到 [kDoubleTapTimeout] 内、
/// 距第一下不超过 [kDoubleTapSlop] 的按下才加入竞技场，就地抬起即回调 [onDoubleTap]；
/// 移动超过 touch slop、按住超过 [kLongPressTimeout] 或被其他识别器赢走则放弃。
///
/// 与 [DoubleTapGestureRecognizer] 不同：窗口内超出 [kDoubleTapSlop] 的按下会作废第一下，距离从第一下抬起处算起。
class TouchDoubleTapGestureRecognizer extends GestureRecognizer {
  TouchDoubleTapGestureRecognizer({super.debugOwner});

  /// 双击回调，参数为第二下按下的本地坐标。为空时 [armFirstTap] 不登记，识别器从不进竞技场。
  FlexiDoubleTapCallback? onDoubleTap;

  /// 已登记、等待第二下的第一下（全局坐标）。
  Offset? _firstTap;

  /// 第一下抬起后未满 [kDoubleTapMinTime]，此时的按下视为抖动。
  Timer? _minTimeTimer;
  Timer? _timeoutTimer;

  /// 正在跟踪的第二下。
  PointerDownEvent? _secondDown;
  GestureArenaEntry? _entry;

  /// 第二下按住超过 [kLongPressTimeout] 即放弃；十字线开启时长按识别器会让开，不能靠它挡住。
  Timer? _longPressTimer;

  /// 是否正在跟踪第二下；期间调用方应让抢占更早的识别器（如拖动）暂缓，免得抖动丢掉双击。
  bool get isTrackingSecondTap => _secondDown != null;

  /// 登记一次已生效的单击，作为双击的第一下。
  void armFirstTap(Offset globalPosition) {
    if (onDoubleTap == null) return;
    _clearFirstTap();
    _firstTap = globalPosition;
    _minTimeTimer = Timer(kDoubleTapMinTime, () => _minTimeTimer = null);
    _timeoutTimer = Timer(kDoubleTapTimeout, _clearFirstTap);
  }

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    final first = _firstTap;
    return onDoubleTap != null &&
        first != null &&
        _minTimeTimer == null &&
        _secondDown == null &&
        (event.position - first).distance <= kDoubleTapSlop &&
        super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _clearFirstTap();
    _secondDown = event;
    _entry = GestureBinding.instance.gestureArena.add(event.pointer, this);
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _handleEvent, event.transform);
    _longPressTimer = Timer(kLongPressTimeout, _reject);
  }

  /// 不在窗口内的按下（含跟踪中落下的另一指）作废已登记的第一下与正在跟踪的第二下。
  @override
  void handleNonAllowedPointer(PointerDownEvent event) {
    _clearFirstTap();
    _reject();
  }

  void _handleEvent(PointerEvent event) {
    final down = _secondDown;
    if (down == null || event.pointer != down.pointer) return;
    if (event is PointerUpEvent) {
      // 先于抬起后的竞技场 sweep 裁决, 否则 Tap 会被 sweep 判赢。
      _entry?.resolve(GestureDisposition.accepted);
    } else if (event is PointerMoveEvent) {
      if ((event.position - down.position).distance > computeHitSlop(event.kind, gestureSettings)) _reject();
    } else if (event is PointerCancelEvent) {
      _reject();
    }
  }

  @override
  void acceptGesture(int pointer) {
    final down = _secondDown;
    _stopTracking();
    if (down == null || onDoubleTap == null) return;
    invokeCallback<void>('onDoubleTap', () => onDoubleTap!(down.localPosition));
  }

  @override
  void rejectGesture(int pointer) => _stopTracking();

  void _reject() {
    final entry = _entry;
    _stopTracking();
    entry?.resolve(GestureDisposition.rejected);
  }

  void _stopTracking() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    final down = _secondDown;
    if (down != null) GestureBinding.instance.pointerRouter.removeRoute(down.pointer, _handleEvent);
    _secondDown = null;
    _entry = null;
  }

  void _clearFirstTap() {
    _firstTap = null;
    _minTimeTimer?.cancel();
    _minTimeTimer = null;
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
  }

  @override
  void dispose() {
    _clearFirstTap();
    _reject();
    super.dispose();
  }

  @override
  String get debugDescription => 'touch double tap';
}
