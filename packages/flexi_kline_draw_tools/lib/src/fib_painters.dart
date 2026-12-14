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

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 斐波那契类工具的各档线与填充: 每档一个 Painter, 档数随 [DrawToolsConfig] 变化时按下标惰性补齐。
///
/// 样式在首次绘制与资源 reset(换线样式、主题或配置变化)后取值。
mixin FibPaintersMixin on DrawObject {
  /// 各档颜色, 按下标循环取用; 为空时取线色, 线色未设置时取主题的 drawToolColor。
  @protected
  List<Color> get fibColors;

  /// 档间填充的透明度, 不大于 0 时不填充。
  @protected
  double get fibBgOpacity;

  Color? _drawToolColor;

  @override
  void didChangeTheme(IFlexiKlineTheme theme) {
    super.didChangeTheme(theme);
    _drawToolColor = theme.drawToolColor;
  }

  /// 第 [index] 档的颜色, 取色规则见 [fibColors]; 都取不到时为 null。
  @protected
  Color? fibColorAt(int index) {
    final colors = fibColors;
    return colors.isNotEmpty ? colors[index % colors.length] : line.paint.color ?? _drawToolColor;
  }

  /// 第 i 档的线: 线型与线宽取 [line], 颜色取 [fibColorAt]。
  @protected
  late final fibLinePainters = own(
    PaintResourceList(
      (i) => LinePainter(
        style: () => line.copyWith(paint: line.paint.copyWith(color: fibColorAt(i))).toLineStyle(),
      ),
    ),
  );

  /// 第 i 档与上一档之间的填充。
  @protected
  late final fibFillPainters = own(
    PaintResourceList(
      (i) => AreaPainter(
        style: () {
          final color = fibColorAt(i);
          if (fibBgOpacity <= 0 || color == null) return null;
          return AreaStyle(color: color.withAlpha(fibBgOpacity.alpha));
        },
      ),
    ),
  );

  /// 绘制点之间的虚线连接线。
  @protected
  late final fibConnectingLinePainter = own(
    LinePainter(style: () => line.copyWith(type: LineType.dashed).toLineStyle()),
  );
}
