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

/// 逐帧采样的手势驱动状态(偏移 / 蜡烛宽度 / 十字线 x)的平顺度。
///
/// [stall]: 相邻两帧状态没变的占比 —— 手指一直在动时它就是「这一帧画面没跟手」的比例。
/// [stepCv]: 非零帧间变化量绝对值的变异系数(总体标准差 / 均值), 匀速输入下越小越均匀。
/// 手势起止与换向的那几帧给两者一个固定底数, 对比两个版本时两侧相同。
({double stall, double stepCv}) motionStats(List<double> samples) {
  if (samples.length < 2) return (stall: 0.0, stepCv: 0.0);
  var stalls = 0;
  final steps = <double>[];
  for (var i = 1; i < samples.length; i++) {
    final step = (samples[i] - samples[i - 1]).abs();
    if (step == 0) {
      stalls++;
    } else {
      steps.add(step);
    }
  }
  final stall = stalls / (samples.length - 1);
  if (steps.length < 2) return (stall: stall, stepCv: 0.0);
  final mean = steps.reduce((a, b) => a + b) / steps.length;
  final variance = steps.map((s) => (s - mean) * (s - mean)).reduce((a, b) => a + b) / steps.length;
  return (stall: stall, stepCv: math.sqrt(variance) / mean);
}
