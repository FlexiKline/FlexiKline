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

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recording_canvas.dart';

/// 裁剪区固定为 (0, 0, 100, 100) 的记录画布。
///
/// [LinePainter] 跨调用复用缓冲与 Path, 这里在记录时复制坐标与路径, 断言读到的是调用当时的内容。
class _ClippedCanvas extends RecordingCanvas {
  /// 每次 drawPath 收到的原始 Path, 用来断言复用的是同一个对象。
  final List<Path> rawPaths = [];

  @override
  Rect getLocalClipBounds() => const Rect.fromLTRB(0, 0, 100, 100);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final args = invocation.positionalArguments;
    if (invocation.memberName == #drawRawPoints) {
      final points = Float32List.fromList(args[1] as Float32List);
      return super.noSuchMethod(Invocation.method(#drawRawPoints, [args[0], points, args[2]]));
    }
    if (invocation.memberName == #drawPath) {
      final path = args[0] as Path;
      rawPaths.add(path);
      return super.noSuchMethod(Invocation.method(#drawPath, [Path.from(path), args[1]]));
    }
    return super.noSuchMethod(invocation);
  }

  List<(ui.PointMode, Float32List, Paint)> get rawPoints => [
    for (final i in invocations.where((i) => i.memberName == #drawRawPoints))
      (
        i.positionalArguments[0] as ui.PointMode,
        i.positionalArguments[1] as Float32List,
        i.positionalArguments[2] as Paint,
      ),
  ];
}

/// 栅格化 [draw] 画出的 40x40 图, 返回读取某像素 alpha 的函数。
Future<int Function(int x, int y)> _rasterize(void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = recorder.endRecording().toImageSync(40, 40);
  addTearDown(image.dispose);
  final bytes = (await image.toByteData())!;
  return (x, y) => bytes.getUint8((y * 40 + x) * 4 + 3);
}

final _black = Paint()
  ..color = const Color(0xFF000000)
  ..strokeWidth = 2
  ..style = PaintingStyle.stroke;

void main() {
  late _ClippedCanvas canvas;
  late LinePainter line;

  setUp(() {
    canvas = _ClippedCanvas();
    line = LinePainter();
  });

  tearDown(() => line.dispose());

  group('paintSolid', () {
    final paint = Paint()..strokeWidth = 1;

    test('两个点走 drawLine', () {
      line.paintSolid(canvas, const [Offset(1, 2), Offset(3, 4)], paint);
      final [from, to, used] = canvas.invocations.single.positionalArguments;
      expect(canvas.invocations.single.memberName, #drawLine);
      expect([from, to, used], [const Offset(1, 2), const Offset(3, 4), same(paint)]);
    });

    test('多于两个点或 close 时走 drawPath, 跨调用复用同一个 Path', () {
      line
        ..paintSolid(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], paint)
        ..paintSolid(canvas, const [Offset(20, 20), Offset(30, 20)], paint, close: true);
      expect(canvas.pathBounds, const [Rect.fromLTRB(0, 0, 10, 10), Rect.fromLTRB(20, 20, 30, 20)]);
      expect(canvas.rawPaths.first, same(canvas.rawPaths.last));
    });

    test('复用 Path 时栅格化后两条线都在', () async {
      final alpha = await _rasterize(
        (c) => line
          ..paintSolid(c, const [Offset(0, 10), Offset(20, 10), Offset(20, 15)], _black)
          ..paintSolid(c, const [Offset(0, 30), Offset(20, 30), Offset(20, 35)], _black),
      );
      expect(alpha(5, 10), greaterThan(0));
      expect(alpha(5, 30), greaterThan(0));
    });

    test('点数不足时不画', () {
      line
        ..paintSolid(canvas, const [], paint)
        ..paintSolid(canvas, const [Offset(1, 1)], paint);
      expect(canvas.invocations, isEmpty);
    });
  });

  group('paintDash', () {
    test('一次 drawRawPoints(lines), dashes 为空时取 [5, 3], 使用传入的 paint', () {
      final paint = Paint()..strokeWidth = 1;
      line.paintDash(canvas, const [Offset(0, 50), Offset(16, 50)], paint);
      final (mode, points, used) = canvas.rawPoints.single;
      expect(mode, ui.PointMode.lines);
      expect(points, [0, 50, 5, 50, 8, 50, 13, 50]);
      expect(used, same(paint));
    });

    test('bounds 为空时取裁剪区并按线宽外扩', () {
      line.paintDash(canvas, const [Offset(-1e6, 50), Offset(1e6, 50)], Paint()..strokeWidth = 4);
      final points = canvas.rawPoints.single.$2;
      final xs = [for (var i = 0; i < points.length; i += 2) points[i]];
      expect(xs.every((x) => x >= -4 - 5 && x <= 104 + 5), isTrue);
      expect(xs.any((x) => x < 0), isTrue, reason: '外扩区内的段也要画, 线宽的一半才不会在边缘被截掉');
    });

    test('传入 bounds 时只用 bounds, 不读裁剪区', () {
      line.paintDash(
        canvas,
        const [Offset(0, 50), Offset(1000, 50)],
        Paint(),
        bounds: const Rect.fromLTRB(500, 0, 520, 100),
      );
      final points = canvas.rawPoints.single.$2;
      expect(points.first, greaterThanOrEqualTo(490));
      expect(points[points.length - 2], lessThanOrEqualTo(530));
    });

    test('不修改传入的 Paint', () {
      final paint = Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.butt
        ..style = PaintingStyle.fill;
      line
        ..paintSolid(canvas, const [Offset(0, 0), Offset(50, 0), Offset(50, 9)], paint)
        ..paintDash(canvas, const [Offset(0, 0), Offset(50, 0)], paint)
        ..paintDotted(canvas, const [Offset(0, 0), Offset(50, 0)], paint);
      expect([paint.strokeWidth, paint.strokeCap, paint.style], [2, StrokeCap.butt, PaintingStyle.fill]);
    });

    test('复用缓冲时栅格化后两条线都在', () async {
      final alpha = await _rasterize(
        (c) => line
          ..paintDash(c, const [Offset(0, 10), Offset(40, 10)], _black)
          ..paintDash(c, const [Offset(0, 30), Offset(40, 30)], _black),
      );
      expect(alpha(2, 10), greaterThan(0));
      expect(alpha(2, 30), greaterThan(0));
      expect(alpha(6, 10), 0, reason: '空段处无像素');
    });
  });

  group('paintDotted', () {
    test('一次 drawRawPoints(points), spacing 为空时取线宽的 3 倍', () {
      line.paintDotted(canvas, const [Offset(0, 50), Offset(12, 50)], Paint()..strokeWidth = 2);
      final (mode, points, _) = canvas.rawPoints.single;
      expect(mode, ui.PointMode.points);
      expect(points, [0, 50, 6, 50, 12, 50]);
    });

    test('线宽为 0 时按 1 计, 不会因间距为 0 而不画', () {
      line.paintDotted(canvas, const [Offset(0, 50), Offset(6, 50)], Paint()..strokeWidth = 0);
      expect(canvas.rawPoints.single.$2, [0, 50, 3, 50, 6, 50]);
    });

    test('传入 spacing 与 close', () {
      line.paintDotted(canvas, const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], Paint(), spacing: 10, close: true);
      // 周长约 34.1, 点在 0、10、20、30 处, 闭合时首点不在末尾重复。
      final diagonal = closeTo(10 - 10 / math.sqrt2, 1e-4);
      expect(canvas.rawPoints.single.$2, [0, 0, 10, 0, 10, 10, diagonal, diagonal]);
    });
  });

  group('生命周期', () {
    test('reset 与 dispose 后仍可继续画', () {
      line
        ..paintDash(canvas, const [Offset(0, 50), Offset(16, 50)], Paint())
        ..reset()
        ..paintDash(canvas, const [Offset(0, 50), Offset(16, 50)], Paint())
        ..dispose()
        ..paintDash(canvas, const [Offset(0, 50), Offset(16, 50)], Paint())
        ..paintDotted(canvas, const [Offset(0, 50), Offset(6, 50)], Paint()..strokeWidth = 1);
      expect(canvas.rawPoints.map((r) => r.$2.length), [8, 8, 8, 6]);
    });
  });
}
