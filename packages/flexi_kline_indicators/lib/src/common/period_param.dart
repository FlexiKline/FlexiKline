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
import 'package:equatable/equatable.dart';
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';

part 'period_param.g.dart';

/// 多周期指标中的一条线: 计算周期加展示样式.
///
/// [period] 是计算用的窗口长度(K 线根数), 指标的 `calcParam` 为其有序列表。
/// [color]、[label]、[lineWidth] 只影响绘制与 tips, 不参与计算。
@CopyWith()
@FlexiSerializable
final class PeriodParam extends Equatable {
  final int period;
  final Color color;
  final String? label;
  final double? lineWidth;

  const PeriodParam({
    required this.period,
    required this.color,
    this.label,
    this.lineWidth,
  });

  /// 这条线的实线样式: 线宽取 [lineWidth], 为空时取 [width]。
  LineStyle toLineStyle({required double width}) => LineStyle.solid(color: color, width: lineWidth ?? width);

  static int? getMaxPeriodByList(List<PeriodParam> list) {
    if (list.isEmpty) return null;
    int? period;
    for (final param in list) {
      period ??= param.period;
      period = param.period > period ? param.period : period;
    }
    return period;
  }

  static int? getMinPeriodByList(List<PeriodParam> list) {
    if (list.isEmpty) return null;
    int? period;
    for (final param in list) {
      period ??= param.period;
      period = param.period < period ? param.period : period;
    }
    return period;
  }

  static bool isValid(List<PeriodParam> list, int klineDataLen) {
    if (list.isEmpty) return false;
    for (final param in list) {
      if (param.period <= klineDataLen) {
        return true;
      }
    }
    return false;
  }

  /// 两个列表的 `period` 序列是否逐项相同(有序, 长度也必须一致).
  static bool hasSamePeriods(List<PeriodParam> a, List<PeriodParam> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].period != b[i].period) return false;
    }
    return true;
  }

  factory PeriodParam.fromJson(Map<String, dynamic> json) => _$PeriodParamFromJson(json);
  Map<String, dynamic> toJson() => _$PeriodParamToJson(this);

  @override
  bool? get stringify => true;

  @override
  List<Object?> get props => [period, color, label, lineWidth];
}

/// 以 `List<PeriodParam>` 为计算参数的指标的重算判断.
///
/// 核心库默认对 calcParam 做 `!=`, List 只比较引用: 内容相同的新列表(如每次 build 从 JSON
/// 重建、设置页按原值重新组装)也会触发整段重算. 是否算"参数变化"由指标自己决定, 核心库保持
/// 引用比较.
///
/// 这里只比较有序的 `period` 序列, 不比较 [PeriodParam.color]、[PeriodParam.label]、
/// [PeriodParam.lineWidth]: 计算器只读 `period`, 其余字段只影响绘制与 tips, 而绘制读取的是最新
/// 声明里的 calcParam(核心库在 `shouldRecompute` 为 false 时仍会更新注册表并通知 PaintObject),
/// 所以改颜色/线宽不需要重算也能立即生效.
///
/// 必须按顺序逐项比较而不是集合比较: 计算结果按参数槽位下标存放, 顺序、长度、重复值的变化都会
/// 让槽位与周期的对应关系改变, 需要重算.
mixin PeriodListRecompute on ComputedIndicator {
  @override
  List<PeriodParam> get calcParam;

  @override
  bool shouldRecompute(covariant ComputedIndicator oldIndicator) {
    final oldParam = oldIndicator.calcParam;
    return oldParam is! List<PeriodParam> || !PeriodParam.hasSamePeriods(oldParam, calcParam);
  }
}
