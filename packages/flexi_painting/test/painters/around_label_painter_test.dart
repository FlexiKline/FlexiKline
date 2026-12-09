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

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recording_canvas.dart';

void main() {
  const red = Color(0xFFFF0000);
  const arrowSize = Size(10, 6);
  const target = Rect.fromLTWH(96, 10, 8, 20);
  const bounds = Rect.fromLTWH(0, 0, 200, 100);

  // FlutterTest 字体: 每个字形宽高都等于字号。气泡位于某侧时箭头指向反方向。
  LabelStyle styleOf(AxisDirection side) => LabelStyle(
    text: const TextStyle(fontSize: 10),
    padding: const EdgeInsets.all(4),
    decoration: ShapeDecoration(
      color: red,
      shape: BubbleBorder(arrowSize: arrowSize, direction: flipAxisDirection(side)),
    ),
  );

  late RecordingCanvas canvas;
  late List<AxisDirection> resolved;
  var builds = 0;

  Object Function() counted(Object content) => () {
    builds++;
    return content;
  };

  AroundLabelPainter create() {
    final painter = AroundLabelPainter(
      styleOf: (side) {
        resolved.add(side);
        return styleOf(side);
      },
    );
    addTearDown(painter.dispose);
    return painter;
  }

  setUp(() {
    canvas = RecordingCanvas();
    resolved = [];
    builds = 0;
  });

  test('首选侧放得下时贴在该侧, 箭头尖端在锚点', () {
    final body = create().paint(
      canvas,
      'k',
      build: counted('abc'),
      target: const Rect.fromLTWH(96, 50, 8, 20),
      side: AxisDirection.up,
      spacing: 4,
      bounds: bounds,
    );
    expect(body.bottom + arrowSize.height, 50 - 4);
    expect(body.center.dx, 100);
    expect(resolved, [AxisDirection.up]);
  });

  test('首选侧放不下时换到对侧并用该侧样式, 只 build 一次', () {
    final body = create().paint(
      canvas,
      'k',
      build: counted('abc'),
      target: target,
      side: AxisDirection.up,
      spacing: 4,
      bounds: bounds,
    );
    expect(body.top - arrowSize.height, target.bottom + 4);
    expect(builds, 1);
    // 实际所在侧的箭头朝上指向目标。
    expect(canvas.pathBounds.single.top, target.bottom + 4);
  });

  test('每侧样式只取值一次, reset 后重新取值', () {
    final painter = create();
    void paint() => painter.paint(
      canvas,
      'k',
      target: target,
      side: AxisDirection.up,
      spacing: 4,
      bounds: bounds,
    );

    paint();
    paint();
    expect(resolved, [AxisDirection.up, AxisDirection.down]);

    painter.reset();
    paint();
    expect(resolved, [AxisDirection.up, AxisDirection.down, AxisDirection.up, AxisDirection.down]);
  });
}
