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

/// grid 层边框的描边渐变铺在 canvasRect 上, 不随画布裁剪区变化。
///
/// 覆盖边界: 只断言 Paint 上的 shader 是否存在与复用; 渐变的实际颜色未经真机验证。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'GRID-GRADIENT', interval: FlexiTimeInterval(1, TimeUnit.day));

/// 与网格其他线都不同的线宽, 用来从录制里认出边框。
const _width = 2.5;

/// 记下每次绘制所用 Paint 的线宽与 shader; 裁剪区可改。
class _ShaderCanvas extends RecordingCanvas {
  _ShaderCanvas(this.clip);

  final Rect clip;
  final shaders = <Shader?>[];

  @override
  Rect getLocalClipBounds() => clip;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    for (final arg in invocation.positionalArguments) {
      if (arg is Paint && arg.strokeWidth == _width) shaders.add(arg.shader);
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  testWidgets('边框渐变铺在 canvasRect 上: 裁剪区变化时复用同一个 shader', (tester) async {
    final scene = ControllerScenario();
    addTearDown(scene.dispose);
    await scene.initWithData(_spec, genFlatCandleList(high: 107, low: 93), canvasWidth: 400);
    final chart = scene.controller;
    chart.gridConfig = const GridConfig(
      horizontal: GridBorder(
        line: LineConfig(
          paint: PaintConfig(color: Color(0xFF2962FF), strokeWidth: _width),
          gradient: GradientConfig(startAlpha: 1, endAlpha: 0.2),
        ),
      ),
    );

    List<Shader?> paint(Rect clip) {
      final canvas = _ShaderCanvas(clip);
      chart.paintGrid(canvas, chart.canvasRect.size);
      return canvas.shaders;
    }

    final first = paint(chart.mainRect);
    final second = paint(chart.canvasRect);
    expect(first, isNotEmpty);
    expect(first.every((s) => s != null), isTrue);
    expect({...first, ...second}, hasLength(1), reason: '参照矩形不随裁剪区变化, shader 不重建');
  });
}
