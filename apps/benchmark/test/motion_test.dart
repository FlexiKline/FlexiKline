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

import 'package:flexi_kline_benchmark/src/motion.dart';
import 'package:flutter_test/flutter_test.dart';

/// 手势驱动的状态逐帧采样: 匀速输入下每帧都该变、且变化量均匀。
void main() {
  test('匀速: 无停顿, 波动为 0', () {
    expect(motionStats([0, 1, 2, 3, 4]), (stall: 0.0, stepCv: 0.0));
  });

  test('隔帧不动: 停顿占比为一半', () {
    final r = motionStats([0, 0, 2, 2, 4, 4, 6]);
    expect(r.stall, closeTo(3 / 6, 1e-9));
    expect(r.stepCv, 0.0);
  });

  test('步长 1 与 3 交替: 波动 0.5', () {
    // |d| = 1, 3, 1, 3 → 均值 2, 标准差 1。
    final r = motionStats([0, 1, 4, 5, 8]);
    expect(r.stall, 0.0);
    expect(r.stepCv, closeTo(0.5, 1e-9));
  });

  test('换向不算停顿', () {
    expect(motionStats([0, 2, 0, 2]).stall, 0.0);
  });

  test('不足两个样本时为 0', () {
    expect(motionStats([]), (stall: 0.0, stepCv: 0.0));
    expect(motionStats([1]), (stall: 0.0, stepCv: 0.0));
  });
}
