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

/// [LineConfig.toLineStyle]: 线型、颜色回退与线宽的映射。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const red = Color(0xFFFF0000);
  const blue = Color(0xFF0000FF);

  test('实线: 配置色优先, 线宽取 strokeWidth', () {
    const config = LineConfig(paint: PaintConfig(color: red, strokeWidth: 2));
    expect(config.toLineStyle(themeColor: blue), const LineStyle.solid(color: red, width: 2));
  });

  test('配置色为空或全透明时取 themeColor', () {
    expect(const LineConfig().toLineStyle(themeColor: blue)?.color, blue);
    expect(
      const LineConfig(paint: PaintConfig(color: Color(0x00FF0000))).toLineStyle(themeColor: blue)?.color,
      blue,
    );
  });

  test('两者都无效时返回 null', () {
    expect(const LineConfig().toLineStyle(), isNull);
    expect(const LineConfig().toLineStyle(themeColor: const Color(0x00000000)), isNull);
  });

  test('虚线带上 dashes, 点线映射为点线', () {
    const dashed = LineConfig(
      type: LineType.dashed,
      dashes: [4, 2],
      paint: PaintConfig(color: red, strokeWidth: 1),
    );
    expect(dashed.toLineStyle(), const LineStyle.dashed(color: red, dashes: [4, 2]));

    const dotted = LineConfig(
      type: LineType.dotted,
      paint: PaintConfig(color: red, strokeWidth: 1),
    );
    expect(dotted.toLineStyle()?.pattern, LinePattern.dotted);
  });
}
