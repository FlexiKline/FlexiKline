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

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kMinFlingVelocity;

/// 按比例压缩signal手势数据
///
/// 参考[gesture_test.dart]测试数据.
/// y = Fn(x, k);
double? scaledSignal(double x, double k, {double kMax = 30}) {
  final sign = x.sign;
  x = x.abs();
  if (x < 1) {
    debugPrint('zp::: scaledSignal x must be >= 1');
    return null;
  }

  // 归一化 k
  final kNorm = (k - 1) / (kMax - 1);

  // 使用对数函数处理 x，并结合 Sigmoid 函数
  final y = 1 / (1 + math.exp(-kNorm * (math.log(x) - 1)));

  return y * sign;
}

/// 指数追随在 [elapsedMs] 内走过的剩余距离比例, [smoothTimeMs] 是时间常数。
///
/// 结果只取决于经过的时间: 两帧 8.33ms 与一帧 16.67ms 走过的比例相同, 所以手感与刷新率无关。
/// [smoothTimeMs] 不大于 0 时返回 1(直接对齐); [elapsedMs] 不大于 0 时返回 0。
double yAxisFollowFactor(double elapsedMs, int smoothTimeMs) {
  if (smoothTimeMs <= 0) return 1;
  if (!(elapsedMs > 0)) return 0;
  return 1 - math.exp(-elapsedMs / smoothTimeMs);
}

/// 缩放减速
/// 主要用于触摸设备上的缩放操作.
double scaledDecelerate(double scale) {
  if (scale == 1) return scale;
  return math.log(scale) + 1;
}

/// 根据平移距离[distance]计算无抬手速度的程序化平移(日期定位、回到初始位置)的时长(ms)
///
/// 使用sqrt函数: 距离越大时长越长, 距离小时时长更短(避免拖沓).
/// 当[maxDuration]等于2000时, [distance]带入后结果变化为:
/// 500 > 447; 1000 > 632; 2000 > 894; 3000 > 1095; 5000 > 1414; 10000 > 2000
int calcuMoveDuration(double distance, {required int maxDuration}) {
  assert(maxDuration > 0);
  final d = math.max(1, distance.abs());
  if (d == 1) return 0;
  return (math.sqrt(d) * maxDuration / 100).round().clamp(0, maxDuration);
}

/// 惯性平移距离以此速度为基准: 抬手速度等于它时, 距离 = 速度 × distanceFactor。
const double _kReferenceFlingVelocity = 2000;

/// 按抬手速度[velocity]计算惯性平移的距离(带符号)与时长, 让起点斜率为[curveSlope]的曲线动画起点速度等于[velocity]。
///
/// 时长随速度按对数增长, 取整到毫秒; 速度为 2000 px/s 时距离 = 速度 × [distanceFactor];
/// 时长触到[maxDuration](ms)后封顶, 距离按起点速度反推。
/// 速度不超过[kMinFlingVelocity]时距离与时长均为 0。
({double distance, Duration duration}) calcuInertialPan(
  double velocity, {
  required double curveSlope,
  required double distanceFactor,
  required int maxDuration,
}) {
  assert(curveSlope.isFinite && curveSlope >= 1);
  assert(distanceFactor.isFinite && distanceFactor > 0);
  assert(maxDuration > 0);

  final speed = velocity.abs();
  if (speed <= kMinFlingVelocity) return (distance: 0, duration: Duration.zero);

  final weight = math.log(speed / kMinFlingVelocity) / math.log(_kReferenceFlingVelocity / kMinFlingVelocity);
  final durationMs = math.min(
    (curveSlope * distanceFactor * weight * Duration.millisecondsPerSecond).round(),
    maxDuration,
  );
  // 距离按取整后的时长反推, 起点速度 = 斜率 × 距离 / 时长, 与抬手速度严格相等。
  return (
    distance: velocity * durationMs / Duration.millisecondsPerSecond / curveSlope,
    duration: Duration(milliseconds: durationMs),
  );
}

/// 确保两数[d1]和[d2]的距离不小于[minDistance]
(double, double) ensureMinDistance(double d1, double d2, {double minDistance = 1.0}) {
  final dist = d2 - d1;
  if (dist >= 1 || dist <= -1) {
    return (d1, d2);
  }
  final half = dist.sign == 0 ? 0.5 : dist.sign * (1 - dist.abs()) * 0.5;
  return (d1 - half, d2 + half);
}
