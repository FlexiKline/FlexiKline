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

void main() {
  late PointBuffer buffer;
  late RecordingCanvas canvas;
  final paint = Paint()..strokeWidth = 2;

  /// 全部 drawRawPoints 调用的 (mode, points, paint)。
  List<(ui.PointMode, Float32List, Paint)> rawPoints() => [
    for (final i in canvas.invocations.where((i) => i.memberName == #drawRawPoints))
      (
        i.positionalArguments[0] as ui.PointMode,
        i.positionalArguments[1] as Float32List,
        i.positionalArguments[2] as Paint,
      ),
  ];

  setUp(() {
    buffer = PointBuffer();
    canvas = RecordingCanvas();
  });

  tearDown(() => buffer.dispose());

  test('初始为空, flush 不画', () {
    expect(buffer.isEmpty, isTrue);
    buffer.flush(canvas, ui.PointMode.points, paint);
    expect(canvas.countOf(#drawRawPoints), 0);
  });

  test('超过 256 个 float 时扩容且数据保持', () {
    for (var i = 0; i < 200; i++) {
      buffer.add(i.toDouble(), i + 0.5);
    }
    buffer.flush(canvas, ui.PointMode.points, paint);

    final (_, points, _) = rawPoints().single;
    expect(points.length, 400);
    expect(points.sublist(0, 4), [0, 0.5, 1, 1.5]);
    expect(points.sublist(396), [198, 198.5, 199, 199.5]);
    // 扩容边界(第 128 个点, float 下标 256)前后连续。
    expect(points.sublist(254, 258), [127, 127.5, 128, 128.5]);
  });

  test('flush 以传入的 mode 与 paint 调一次 drawRawPoints, 之后清空', () {
    buffer
      ..addSegment(0, 1, 2, 3)
      ..addSegment(4, 5, 6, 7);
    expect(buffer.isEmpty, isFalse);
    buffer.flush(canvas, ui.PointMode.lines, paint);

    final (mode, points, used) = rawPoints().single;
    expect(mode, ui.PointMode.lines);
    expect(points, [0, 1, 2, 3, 4, 5, 6, 7]);
    expect(used, same(paint));
    expect(buffer.isEmpty, isTrue);

    buffer.flush(canvas, ui.PointMode.lines, paint);
    expect(canvas.countOf(#drawRawPoints), 1);
  });

  test('addSegment 写入 4 个 float', () {
    buffer.addSegment(1, 2, 3, 4);
    buffer.flush(canvas, ui.PointMode.lines, paint);
    expect(rawPoints().single.$2, [1, 2, 3, 4]);
  });

  test('reset 后为空', () {
    buffer.add(1, 2);
    buffer.reset();
    expect(buffer.isEmpty, isTrue);
    buffer.flush(canvas, ui.PointMode.points, paint);
    expect(canvas.countOf(#drawRawPoints), 0);
  });

  test('dispose 后再 add 重新分配并正常画出', () {
    buffer.add(1, 2);
    buffer.dispose();
    expect(buffer.isEmpty, isTrue);

    buffer.add(3, 4);
    buffer.flush(canvas, ui.PointMode.points, paint);
    expect(rawPoints().single.$2, [3, 4]);
  });

  /// flush 后单次 drawRawPoints 的坐标, 按两两成点。
  List<Offset> flushedPoints(ui.PointMode mode) {
    buffer.flush(canvas, mode, paint);
    final calls = rawPoints();
    if (calls.isEmpty) return const [];
    final data = calls.single.$2;
    return [for (var i = 0; i < data.length; i += 2) Offset(data[i], data[i + 1])];
  }

  /// 线段两两成对, 把首尾相接的段并起来: 跨转角被拆开的实段还原成一段。
  List<(Offset, Offset)> mergedSegments(List<Offset> points) {
    final merged = <(Offset, Offset)>[];
    for (var i = 0; i < points.length; i += 2) {
      final (a, b) = (points[i], points[i + 1]);
      if (merged.isNotEmpty && (merged.last.$2 - a).distance < 1e-6) {
        merged[merged.length - 1] = (merged.last.$1, b);
      } else {
        merged.add((a, b));
      }
    }
    return merged;
  }

  const everywhere = Rect.fromLTRB(-1e9, -1e9, 1e9, 1e9);

  group('addDashLine', () {
    test('直线与 Path 全量切段逐段相同', () {
      const line = [Offset(3, 7), Offset(203, 57)];
      buffer.addDashLine(line, const [5, 3], everywhere);
      expectSegments(mergedSegments(flushedPoints(ui.PointMode.lines)), referenceDashes(line, const [5, 3]));
    });

    test('折线相位跨边延续, 跨转角的实段拆成两段, 合并后与 Path 全量切段相同', () {
      const polyline = [Offset(0, 0), Offset(23, 0), Offset(23, 31), Offset(-6, 50)];
      buffer.addDashLine(polyline, const [5, 3, 2], everywhere);
      final points = flushedPoints(ui.PointMode.lines);
      final merged = mergedSegments(points);
      expect(points.length ~/ 2, greaterThan(merged.length), reason: '用例须覆盖跨转角的实段');
      expectSegments(merged, referenceDashes(polyline, const [5, 3, 2]));
    });

    test('close 时末点接回首点, 与闭合 Path 全量切段相同', () {
      const rect = [Offset(10, 10), Offset(97, 10), Offset(97, 61), Offset(10, 61)];
      buffer.addDashLine(rect, const [6, 4], everywhere, close: true);
      expectSegments(
        mergedSegments(flushedPoints(ui.PointMode.lines)),
        referenceDashes(rect, const [6, 4], close: true),
      );
    });

    test('只输出与 bounds 相交的实段, 与全量结果的可见部分逐段相同', () {
      const line = [Offset(-20003, 150), Offset(377, 150)];
      const bounds = Rect.fromLTRB(0, 0, 377, 300);
      buffer.addDashLine(line, const [5, 3], bounds);
      final visible = referenceDashes(
        line,
        const [5, 3],
      ).where((s) => math.max(s.$1.dx, s.$2.dx) > bounds.left && math.min(s.$1.dx, s.$2.dx) < bounds.right).toList();
      expectSegments(mergedSegments(flushedPoints(ui.PointMode.lines)), visible);
    });

    test('外推到千万像素时段数只与可见长度有关', () {
      const bounds = Rect.fromLTRB(0, 0, 377, 300);
      buffer
        ..addDashLine(const [Offset(-1e7, 0), Offset(1e7, 300)], const [5, 3], bounds)
        ..addDashLine(const [Offset(-1e7, 100), Offset(1e7, 100), Offset(1e7, -1e7)], const [5, 3], bounds);
      // 斜线可见长度约 377 * 1.0000003, 水平线 377, 各自至多多出首尾两段。
      expect(flushedPoints(ui.PointMode.lines).length ~/ 2, lessThanOrEqualTo(2 * (377 ~/ 8 + 2)));
    });

    test('非法输入不写入: 点数不足、dashes 为空、含负数或非有限值、总长为 0', () {
      const line = [Offset(0, 0), Offset(100, 0)];
      buffer
        ..addDashLine(const [Offset(0, 0)], const [5, 3], everywhere)
        ..addDashLine(line, const [], everywhere)
        ..addDashLine(line, const [0, 0], everywhere)
        ..addDashLine(line, const [-1, 3], everywhere)
        ..addDashLine(line, const [double.nan, 3], everywhere)
        ..addDashLine(line, const [double.infinity, 3], everywhere);
      expect(buffer.isEmpty, isTrue);
    });

    test('含非有限坐标或零长度的边被跳过, 其余边照常写入', () {
      const polyline = [Offset(0, 0), Offset(0, 0), Offset(16, 0), Offset(double.nan, 5)];
      buffer.addDashLine(polyline, const [5, 3], everywhere);
      expectSegments(mergedSegments(flushedPoints(ui.PointMode.lines)), [
        (Offset.zero, const Offset(5, 0)),
        (const Offset(8, 0), const Offset(13, 0)),
      ]);
    });

    test('多条线写入同一缓冲只产生一次 drawRawPoints', () {
      for (var i = 0; i < 12; i++) {
        buffer.addDashLine([Offset(0, i * 10.0), Offset(377, i * 10.0)], const [5, 3], everywhere);
      }
      buffer.flush(canvas, ui.PointMode.lines, paint);
      expect(canvas.countOf(#drawRawPoints), 1);
    });
  });

  group('addDottedLine', () {
    test('点落在沿线距离为 spacing 整数倍处, 相位跨边延续, 不闭合时含末点', () {
      buffer.addDottedLine(const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], 4, everywhere);
      expectOffsets(flushedPoints(ui.PointMode.points), const [
        Offset(0, 0),
        Offset(4, 0),
        Offset(8, 0),
        Offset(10, 2),
        Offset(10, 6),
        Offset(10, 10),
      ]);
    });

    test('close 时首点不重复', () {
      const square = [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)];
      buffer.addDottedLine(square, 5, everywhere, close: true);
      expectOffsets(flushedPoints(ui.PointMode.points), const [
        Offset(0, 0),
        Offset(5, 0),
        Offset(10, 0),
        Offset(10, 5),
        Offset(10, 10),
        Offset(5, 10),
        Offset(0, 10),
        Offset(0, 5),
      ]);
    });

    test('只输出 bounds 内的点, 外推时点数只与可见长度有关', () {
      buffer.addDottedLine(const [Offset(-1e7, 0), Offset(1e7, 0)], 3, const Rect.fromLTRB(0, -1, 30, 1));
      final points = flushedPoints(ui.PointMode.points);
      expect(points.length, inInclusiveRange(10, 11));
      expect(points.every((p) => p.dx >= 0 && p.dx <= 30), isTrue);
    });

    test('末尾是零长度或非有限坐标的边时, 最后一条有效边仍含末点', () {
      const expected = [Offset(0, 0), Offset(4, 0), Offset(8, 0)];
      for (final tail in const [Offset(8, 0), Offset(double.nan, 0)]) {
        buffer.addDottedLine([const Offset(0, 0), const Offset(8, 0), tail], 4, everywhere);
        expectOffsets(flushedPoints(ui.PointMode.points), expected);
        canvas = RecordingCanvas();
      }
    });

    test('close 时末尾的零长度边不影响首点只出现一次', () {
      const square = [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 0)];
      buffer.addDottedLine(square, 5, everywhere, close: true);
      final points = flushedPoints(ui.PointMode.points);
      expect(points.where((p) => p.distance < 1e-6).length, 1);
    });

    test('spacing 不为正或非有限时不写入', () {
      const line = [Offset(0, 0), Offset(100, 0)];
      buffer
        ..addDottedLine(line, 0, everywhere)
        ..addDottedLine(line, -2, everywhere)
        ..addDottedLine(line, double.nan, everywhere)
        ..addDottedLine(line, double.infinity, everywhere);
      expect(buffer.isEmpty, isTrue);
    });
  });
}

/// 参考实现: 按 [PathMetric.extractPath] 的思路对整条折线全量切段, 返回每个实段的起止点。
List<(Offset, Offset)> referenceDashes(List<Offset> points, List<double> dashes, {bool close = false}) {
  final metric = (Path()..addPolygon(points, close)).computeMetrics().single;
  final result = <(Offset, Offset)>[];
  double distance = 0;
  var draw = true;
  for (var i = 0; distance < metric.length; i++) {
    final end = math.min(distance + dashes[i % dashes.length], metric.length);
    if (draw && end > distance) {
      result.add((metric.getTangentForOffset(distance)!.position, metric.getTangentForOffset(end)!.position));
    }
    distance += dashes[i % dashes.length];
    draw = !draw;
  }
  return result;
}

void expectSegments(List<(Offset, Offset)> actual, List<(Offset, Offset)> expected) {
  expect(actual.length, expected.length, reason: '段数');
  for (var i = 0; i < actual.length; i++) {
    expect((actual[i].$1 - expected[i].$1).distance, lessThan(1e-3), reason: '第 $i 段起点');
    expect((actual[i].$2 - expected[i].$2).distance, lessThan(1e-3), reason: '第 $i 段终点');
  }
}

void expectOffsets(List<Offset> actual, List<Offset> expected) {
  expect(actual.length, expected.length, reason: '点数');
  for (var i = 0; i < actual.length; i++) {
    expect((actual[i] - expected[i]).distance, lessThan(1e-6), reason: '第 $i 个点');
  }
}
