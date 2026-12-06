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

/// 画线工具的描边渐变铺在 draw 层的裁剪区(mainRect)上, 跨帧复用 shader。
///
/// 覆盖边界: 只断言 Paint 上的 shader 是否存在与复用; 渐变的实际颜色未经真机验证。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_draw_tools/flexi_kline_draw_tools.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/draw_object_scenario.dart';

void main() {
  final context = FakeDrawContext();

  const gradientLine = LineConfig(
    type: LineType.dashed,
    paint: PaintConfig(color: Color(0xFF448AFF), strokeWidth: 1),
    gradient: GradientConfig(begin: Alignment.centerLeft, end: Alignment.centerRight, startAlpha: 1, endAlpha: 0.2),
  );

  test('趋势线带渐变: 裁剪区不变时跨帧复用同一个 shader', () {
    final object = buildEditingObject(
      TrendLineDrawObject.new,
      type: trendLine,
      offsets: const [Offset(100, 200), Offset(200, 100)],
      line: gradientLine,
    );

    List<Shader?> draw(Rect clip) {
      final canvas = RecordingCanvas()..clipBounds = clip;
      object.draw(context, canvas, context.mainRect.size);
      return canvas.shaders;
    }

    final first = draw(context.mainRect);
    final second = draw(context.mainRect);
    expect(first, isNotEmpty);
    expect(first.every((s) => s != null), isTrue);
    expect({...first, ...second}, hasLength(1), reason: '参照矩形取裁剪区, 裁剪区不变时 shader 不重建');
  });
}
