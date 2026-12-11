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

/// [ToleranceConfig] 的曲线起点斜率与起点过缓曲线的校验。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('curveSlope', () {
    test('Cubic 取起点切线', () {
      expect(ToleranceConfig(curvestr: 'easeOutCubic').curveSlope, closeTo(0.61 / 0.215, 1e-9));
      expect(ToleranceConfig(curvestr: 'easeOutQuart').curveSlope, closeTo(0.84 / 0.165, 1e-9));
      // 首个控制点在原点: 切线落在第二个控制点 (0.58, 1)。
      expect(ToleranceConfig(curvestr: 'easeOut').curveSlope, closeTo(1 / 0.58, 1e-9));
    });

    test('非 Cubic 曲线按差分求斜率', () {
      expect(ToleranceConfig(curvestr: 'decelerate').curveSlope, closeTo(2, 0.01));
      expect(ToleranceConfig(curvestr: 'linear').curveSlope, closeTo(1, 1e-9));
    });
  });

  test('起点过缓的曲线断言失败', () {
    expect(() => ToleranceConfig(curvestr: 'easeIn'), throwsAssertionError);
    expect(() => ToleranceConfig(curvestr: 'fastOutSlowIn'), throwsAssertionError);
    expect(ToleranceConfig(curvestr: 'linear').curve, Curves.linear);
  });
}
