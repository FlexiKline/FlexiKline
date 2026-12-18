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

/// 把高频输入按帧合并: 一帧内只保留最后一次参数, 在下一帧开始时(绘制之前)执行一次。
///
/// 手势更新一帧内会到达多次: 双指捏合每根手指各一个事件, 高采样率屏与鼠标还更多。逐个处理
/// 时第一指已动、第二指未动的中间状态也会参与计算, 让锚定在质心上的内容漂移; 按定时器节流
/// 则与 vsync 不同步, 相邻帧拿到的更新忽多忽少。按帧合并两者都避免, 且只在有输入的帧调度。
///
/// 手势收尾前调用 [flush], 让抬手前最后一次输入先生效; 宿主销毁时调用 [cancel]。
final class FrameCoalescedCallback<T> {
  FrameCoalescedCallback(this._callback);

  final void Function(T value) _callback;

  T? _pending;
  bool _hasPending = false;
  int? _frameCallbackId;

  void call(T value) {
    _pending = value;
    _hasPending = true;
    _frameCallbackId ??= SchedulerBinding.instance.scheduleFrameCallback(_onFrame);
  }

  void _onFrame(Duration _) {
    _frameCallbackId = null;
    flush();
  }

  /// 同步执行待处理的一次; 没有待处理的调用时什么也不做。
  void flush() {
    _unschedule();
    if (!_hasPending) return;
    final value = _pending as T;
    _pending = null;
    _hasPending = false;
    _callback(value);
  }

  /// 丢弃待处理的一次。
  void cancel() {
    _unschedule();
    _pending = null;
    _hasPending = false;
  }

  void _unschedule() {
    final id = _frameCallbackId;
    if (id == null) return;
    _frameCallbackId = null;
    SchedulerBinding.instance.cancelFrameCallbackWithId(id);
  }
}
