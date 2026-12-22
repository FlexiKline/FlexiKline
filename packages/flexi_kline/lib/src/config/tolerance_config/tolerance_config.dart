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

import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:flutter/animation.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../framework/serializers.dart';
import '../../utils/convert_util.dart';

part 'tolerance_config.g.dart';

/// 求非 [Cubic] 曲线起点斜率的采样步长。
const double _kSlopeProbe = 0.001;

/// 曲线起点斜率的下限: 低于它的曲线起步过缓, 无法与抬手速度衔接。
const double _kMinCurveSlope = 1;

/// 平移结束后的惯性动画参数。
///
/// 惯性动画的起点速度等于抬手速度; 时长随抬手速度按对数增长, 距离由时长与曲线起点斜率推出,
/// 见 `calcuInertialPan`（utils/algorithm_util.dart）。
@CopyWith()
@FlexiSerializable
class ToleranceConfig {
  factory ToleranceConfig({
    int maxDuration = 3000,
    double distanceFactor = 0.5,
    String curvestr = 'easeOutCubic',
  }) {
    return ToleranceConfig.withCurve(
      maxDuration: maxDuration,
      distanceFactor: distanceFactor,
      curvestr: curvestr,
      curve: parseCurve(curvestr),
    );
  }

  /// 使用自定义惯性曲线 [curve]。
  ///
  /// [curvestr] 用于配置存储标识，无法还原自定义 [curve]；`fromJson` 与 `copyWith` 会按它解析内置曲线。
  /// 使用持久化配置时，每次生成手势配置都需通过本构造传入 [curve]。
  factory ToleranceConfig.withCurve({
    int maxDuration = 3000,
    double distanceFactor = 0.5,
    required String curvestr,
    required Curve curve,
  }) {
    // Cubic.transform 按 0.001 的精度二分求解, 小步长差分会失真, 所以 Cubic 直接取起点切线:
    // 首个控制点在原点时切线落在第二个控制点上。
    var curveSlope = switch (curve) {
      Cubic(:final a, :final b) when a > 0 => b / a,
      Cubic(:final b, :final c, :final d) => b > 0 ? double.infinity : d / c,
      _ => curve.transform(_kSlopeProbe) / _kSlopeProbe,
    };
    if (curveSlope < _kMinCurveSlope || !curveSlope.isFinite) {
      assert(false, 'ToleranceConfig: curve "$curvestr" starts too slowly to follow the fling velocity.');
      curve = Curves.easeOutCubic;
      curveSlope = Curves.easeOutCubic.b / Curves.easeOutCubic.a;
    }
    return ToleranceConfig._(
      maxDuration: maxDuration,
      distanceFactor: distanceFactor,
      curvestr: curvestr,
      curve: curve,
      curveSlope: curveSlope,
    );
  }

  const ToleranceConfig._({
    this.maxDuration = 3000,
    this.distanceFactor = 0.5,
    required this.curve,
    required this.curveSlope,
    required this.curvestr,
  });

  /// 惯性平移的时长上限(ms); 也是日期定位等未指定时长的程序化移动的时长上限。
  ///
  /// 惯性时长达到上限后, 距离随抬手速度线性增长。
  final int maxDuration;

  /// 抬手速度为 2000 px/s 时, 惯性距离与速度之比; 时长未达 [maxDuration] 时, 各速度下的距离与时长都与它成正比。
  final double distanceFactor;

  /// 惯性平移与程序化移动的位移曲线, 取值见 [Curves](https://api.flutter.dev/flutter/animation/Curves-class.html)。
  ///
  /// 曲线起点越陡, 惯性时长越长、收尾越柔; 起点斜率低于 1 的曲线(ease、easeIn 与 easeInOut 系、
  /// fastOutSlowIn、bounce 系等)无法与抬手速度衔接, debug 下断言失败, release 下使用 easeOutCubic。
  final String curvestr;

  @JsonKey(includeFromJson: false, includeToJson: false)
  final Curve curve;

  /// [curve] 在起点的斜率, 供 `calcuInertialPan` 让惯性动画的起点速度等于抬手速度。
  @JsonKey(includeFromJson: false, includeToJson: false)
  final double curveSlope;

  @override
  String toString() {
    return 'Tolerance($maxDuration, $distanceFactor, $curvestr)';
  }

  factory ToleranceConfig.fromJson(Map<String, dynamic> json) => _$ToleranceConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ToleranceConfigToJson(this);
}
