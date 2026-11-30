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

/// 端点远在屏幕外的虚线画线: 虚线段数只随可见长度增长。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_draw_tools/flexi_kline_draw_tools.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/draw_object_scenario.dart';

const _dashedLine = LineConfig(
  type: LineType.dashed,
  dashes: [5, 3],
  paint: PaintConfig(color: Color(0xFF448AFF), strokeWidth: 1),
);

void main() {
  final context = FakeDrawContext();
  final mainRect = context.mainRect;

  test('fibRetracement 端点在屏幕外 20 万像素: 虚线只在裁剪区内切段', () {
    final object = FibRetracementDrawObject(
      Overlay.fromType(key: 'test', type: fibRetracement, line: _dashedLine),
      const DrawConfig(enable: true),
    );
    object.addPointer(Point.pointer(0, const Offset(-200000, 250)));
    object.addPointer(Point.pointer(1, const Offset(200, 50)));
    final canvas = RecordingCanvas()..clipBounds = mainRect;

    object.draw(context, canvas, mainRect.size);

    // 每条线在主区内最长为对角线, 8px 一个周期; 背景是半透明整块 drawPath, 只看不透明的线条。
    final dashes = canvas.drawn.where((p) => p.color.a == 1).toList();
    final lines = 1 + FibRetracementDrawObject.drawParam.fibRates.length;
    expect(dashes, isNotEmpty);
    expect(dashes.length, lessThanOrEqualTo(lines * 70));
    final visible = mainRect.inflate(8);
    for (final dash in dashes) {
      expect(visible.contains(dash.start) && visible.contains(dash.end), isTrue, reason: '$dash');
    }
  });
}
