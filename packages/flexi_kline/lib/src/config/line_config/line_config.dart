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
import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/painting.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../constant.dart';
import '../../extension/render/types.dart';
import '../../extension/style_ext.dart';
import '../../framework/serializers.dart';
import '../paint_config/paint_config.dart';

part 'line_config.g.dart';

@CopyWith()
@FlexiSerializable
class LineConfig {
  const LineConfig({
    this.type = LineType.solid,
    this.length,
    this.dashes = const [3, 3],
    this.paint = const PaintConfig(
      strokeWidth: defaultAuxiliaryLineWidth,
    ),
  });

  /// 线类型; JSON 中的未知值回退为 [LineType.solid], 与构造默认值一致。
  @JsonKey(unknownEnumValue: LineType.solid)
  final LineType type;

  /// 线长
  final double? length;

  /// 虚线dashes
  final List<double> dashes;

  /// 画笔
  final PaintConfig paint;

  /// 确保画笔颜色不为空
  LineConfig ensure(Color themeColor) {
    if (paint.color.isValid) return this;
    return copyWith(paint: paint.ensure(themeColor));
  }

  /// 获取画笔(考虑颜色)
  Paint getLinePaint(Color themeColor) => paint.getPaint(themeColor);

  /// 获取画笔(使用 paint color 或 transparent)
  Paint get linePaint => paint.paint;

  /// 跨帧绘制用的线样式: 配置色无效时取 [themeColor], 两者都无效时返回 null, 表示不画。
  ///
  /// 点线的点距由 [LineStyle] 按线宽决定, 不读 [dashes]。
  /// shortcut: [PaintConfig.blendMode] 与 [PaintConfig.isAntiAlias] 不带入, 出现非默认值的需求时再给 LineStyle 加字段。
  LineStyle? toLineStyle({Color? themeColor}) {
    final color = paint.color.isValid ? paint.color : themeColor;
    if (color.isInvalid) return null;
    return LineStyle(
      pattern: switch (type) {
        LineType.solid => LinePattern.solid,
        LineType.dashed => LinePattern.dashed,
        LineType.dotted => LinePattern.dotted,
      },
      color: color,
      width: paint.strokeWidth,
      dashes: dashes,
    );
  }

  factory LineConfig.fromJson(Map<String, dynamic> json) => _$LineConfigFromJson(json);

  Map<String, dynamic> toJson() => _$LineConfigToJson(this);
}
