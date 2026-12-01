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

/// 顶点版虚线的每帧录制耗时: 画线坐标外推到画布外很远时, 耗时应只随可见长度增长。
///
/// 画布是 `PictureRecorder`, 只测 UI 线程的录制开销, 不含光栅化。裁剪区 377x300, 虚线 `[5, 3]`、1px;
/// 跨度 n 天按 1 分钟周期、蜡烛宽 8px 换算成线长 `n * 1440 * 8`。
@Tags(['benchmark'])
library;

import 'dart:ui' as ui;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _clip = Rect.fromLTRB(0, 0, 377, 300);
const _frames = 500;

/// 取各轮最小值: 预热、GC 与调度只会让某轮变慢。
const _rounds = 7;

/// 像指标那样跨帧持有实例, 样式在首次绘制时取值。
final _dash = LinePainter(style: () => const LineStyle.dashed(color: Color(0xFF000000)));
final _dotted = LinePainter(style: () => const LineStyle.dotted(color: Color(0xFF000000)));

double _lineLength(int days) => days * 1440 * 8.0;

/// 每帧耗时的最小值, 单位微秒。
double _measure(void Function(Canvas canvas) paintFrame) {
  var best = double.infinity;
  for (var round = 0; round < _rounds; round++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..clipRect(_clip);
    final watch = Stopwatch()..start();
    for (var i = 0; i < _frames; i++) {
      paintFrame(canvas);
    }
    watch.stop();
    recorder.endRecording().dispose();
    final perFrame = watch.elapsedMicroseconds / _frames;
    if (perFrame < best) best = perFrame;
  }
  return best;
}

void main() {
  test('12 条完全可见的 377px 虚线', () {
    final lines = [
      for (var i = 0; i < 12; i++) [Offset(0, 10 + i * 24.0), Offset(377, 10 + i * 24.0)],
    ];
    final us = _measure((canvas) {
      for (final line in lines) {
        _dash.paint(canvas, line);
      }
    });
    debugPrint('visible 12 x 377px: ${us.toStringAsFixed(1)}µs');
    expect(us, lessThan(60));
  });

  for (final days in [1, 30, 365]) {
    test('斐波那契 12 条虚线, 跨度 $days 天', () {
      final left = 377 - _lineLength(days);
      final lines = [
        for (var i = 0; i < 12; i++) [Offset(left, 10 + i * 24.0), Offset(377, 10 + i * 24.0)],
      ];
      final us = _measure((canvas) {
        for (final line in lines) {
          _dash.paint(canvas, line);
        }
      });
      debugPrint('fib 12 lines, $days days: ${us.toStringAsFixed(1)}µs');
      expect(us, lessThan(60));
    });

    test('矩形虚线边框, 跨度 $days 天', () {
      final left = 377 - _lineLength(days);
      final rect = [Offset(left, 50), const Offset(300, 50), const Offset(300, 250), Offset(left, 250)];
      final us = _measure((canvas) => _dash.paint(canvas, rect, close: true));
      debugPrint('rect, $days days: ${us.toStringAsFixed(1)}µs');
      expect(us, lessThan(50));
    });
  }

  test('10 条横向实线网格: 逐条新建 Path / paintSegments 一次提交', () {
    final paint = Paint()
      ..color = const Color(0xFF000000)
      ..style = PaintingStyle.stroke;
    final perLine = _measure((canvas) {
      for (var i = 1; i <= 10; i++) {
        canvas.drawPath(
          Path()
            ..moveTo(0, i * 27.0)
            ..lineTo(377, i * 27.0),
          paint,
        );
      }
    });
    final grid = [
      for (var i = 1; i <= 10; i++) ...[Offset(0, i * 27.0), Offset(377, i * 27.0)],
    ];
    final solid = LinePainter(style: () => const LineStyle.solid(color: Color(0xFF000000)));
    final segments = _measure((canvas) => solid.paintSegments(canvas, grid));
    debugPrint(
      'grid 10 lines / per-line path: ${perLine.toStringAsFixed(1)}µs, paintSegments: ${segments.toStringAsFixed(1)}µs',
    );
  });

  test('斐波那契 12 条点线, 跨度 30 天', () {
    final left = 377 - _lineLength(30);
    final lines = [
      for (var i = 0; i < 12; i++) [Offset(left, 10 + i * 24.0), Offset(377, 10 + i * 24.0)],
    ];
    final us = _measure((canvas) {
      for (final line in lines) {
        _dotted.paint(canvas, line);
      }
    });
    debugPrint('fib 12 dotted lines, 30 days: ${us.toStringAsFixed(1)}µs');
  });
}
