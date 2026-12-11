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

import '../../constant.dart';
import '../../extension/style_ext.dart';
import '../../framework/serializers.dart';

part 'tips_config.g.dart';

@CopyWith()
/// 指标图顶部提示文本配置
@FlexiSerializable
class TipsConfig {
  const TipsConfig({
    this.label = '',
    this.precision,
    this.isShow = true,
    this.lineWidth,
    this.style = const TextStyle(
      fontSize: defaultTextSize,
      overflow: TextOverflow.ellipsis,
      height: defaultTipsTextHeight,
    ),
  });

  TipsConfig.style({
    this.label = '',
    this.precision,
    this.isShow = true,
    this.lineWidth,
    Color? color,
    double fontSize = 10,
    TextOverflow overflow = TextOverflow.ellipsis,
    double height = defaultTipsTextHeight,
    String? fontFamily,
    FontWeight? fontWeight,
    TextBaseline? textBaseline,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
  }) : style = TextStyle(
         color: color,
         fontSize: fontSize,
         overflow: overflow,
         height: height,
         fontFamily: fontFamily,
         fontWeight: fontWeight,
         textBaseline: textBaseline,
         decoration: decoration,
         decorationColor: decorationColor,
         decorationStyle: decorationStyle,
       );

  final String label;
  final int? precision;
  final bool isShow;

  /// 指标线宽，仅在绘制 tips 对应的指标线时生效，颜色取自 [style]。
  final double? lineWidth;
  final TextStyle style;

  // 如果未指定精度, 使用默认精度4
  int get p => precision ?? defaultPrecision;

  // 获取展示精度; 如果precision未指定, 使用def值.
  int getP(int def) => precision ?? def;

  double get textHeight => textSize * (style.height ?? defaultTextHeight);

  double get textSize => style.fontSize ?? defaultTextSize;

  /// 确保文本颜色不为空
  TipsConfig ensure(Color? themeTextColor) {
    if (style.color.isValid || themeTextColor.isInvalid) {
      return this;
    }
    return copyWith(
      style: style.copyWith(
        color: style.color.or(themeTextColor),
      ),
    );
  }

  /// tips 对应指标线的实线样式: 颜色取 [style] 的颜色, 无效时取 [themeColor]; 线宽取 [lineWidth], 为空时取 [width]。
  LineStyle toLineStyle({required Color themeColor, required double width}) => LineStyle.solid(
    color: style.color.ensure(themeColor),
    width: lineWidth ?? width,
  );

  factory TipsConfig.fromJson(Map<String, dynamic> json) => _$TipsConfigFromJson(json);

  Map<String, dynamic> toJson() => _$TipsConfigToJson(this);
}
