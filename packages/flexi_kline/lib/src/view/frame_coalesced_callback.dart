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

import 'package:flutter/scheduler.dart';

/// 按帧合并高频输入：下一帧绘制前只执行最后一次。
///
/// 双指事件分开到达，逐个处理会用到单指移动的中间状态；Timer 节流不能和 vsync 对齐。
///
/// 手势收尾前用 [flush] 应用最后一次输入，销毁时用 [cancel]。
final class FrameCoalescedCallback<T extends Object> {
  FrameCoalescedCallback(this._callback);

  final void Function(T value) _callback;

  T? _pending;
  int? _frameCallbackId;

  void call(T value) {
    _pending = value;
    _frameCallbackId ??= SchedulerBinding.instance.scheduleFrameCallback(_onFrame);
  }

  void _onFrame(Duration _) {
    _frameCallbackId = null;
    flush();
  }

  void flush() {
    _unschedule();
    final value = _pending;
    if (value == null) return;
    _pending = null;
    _callback(value);
  }

  void cancel() {
    _unschedule();
    _pending = null;
  }

  void _unschedule() {
    final id = _frameCallbackId;
    if (id == null) return;
    _frameCallbackId = null;
    SchedulerBinding.instance.cancelFrameCallbackWithId(id);
  }
}
