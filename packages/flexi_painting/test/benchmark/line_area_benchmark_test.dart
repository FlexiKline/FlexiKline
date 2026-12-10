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

/// 渐变填充的每帧开销: shader 重建、Paint 与 Path 分配, 以及涨跌分色的分段与分界两种画法。
///
/// 用 Flutter 原生 API 直接写出各种画法作为对照, 再与 [LinePainter] + [AreaPainter] 分色的实际开销并列。
/// 录制耗时只含 UI 线程; 光栅化用例在 flutter_tester 的软件光栅上跑, 只看相对差异。
/// 场景: 图表区 377x300, 120 个点, 基准线在中间, 渐变 50% 到 0%。
@Tags(['benchmark'])
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _chart = Rect.fromLTRB(0, 0, 377, 300);
const _baseline = 150.0;
const _pointCount = 120;
const _frames = 500;

/// 取各轮最小值: 预热、GC 与调度只会让某轮变慢。
const _rounds = 7;

const _long = Color(0xFF26A69A);
const _short = Color(0xFFEF5350);

final _longGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [_long.withAlpha(128), _long.withAlpha(0)],
);
final _shortGradient = LinearGradient(
  begin: Alignment.bottomCenter,
  end: Alignment.topCenter,
  colors: [_short.withAlpha(128), _short.withAlpha(0)],
);

/// 绕基准线起伏、穿越约 [crossings] 次的折线。
List<Offset> _wave(int crossings) => [
  for (var i = 0; i < _pointCount; i++)
    Offset(
      _chart.width * i / (_pointCount - 1),
      _baseline - 120 * math.sin(math.pi * crossings * i / (_pointCount - 1) + 0.3) * (0.3 + 0.7 * (i % 7) / 6),
    ),
];

final _strokeOf = <Color, Paint>{
  for (final color in [_long, _short])
    color: Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke,
};

/// 每帧耗时的最小值, 单位微秒。
double _measure(void Function(Canvas canvas) paintFrame) {
  var best = double.infinity;
  for (var round = 0; round < _rounds; round++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..clipRect(_chart);
    final watch = Stopwatch()..start();
    for (var i = 0; i < _frames; i++) {
      paintFrame(canvas);
    }
    watch.stop();
    recorder.endRecording().dispose();
    best = math.min(best, watch.elapsedMicroseconds / _frames);
  }
  return best;
}

/// 录一帧后栅格化, 返回每帧光栅化耗时的最小值, 单位微秒。
Future<double> _measureRaster(void Function(Canvas canvas) paintFrame) async {
  var best = double.infinity;
  for (var round = 0; round < _rounds; round++) {
    final watch = Stopwatch();
    for (var i = 0; i < 20; i++) {
      final recorder = ui.PictureRecorder();
      paintFrame(Canvas(recorder)..clipRect(_chart));
      final picture = recorder.endRecording();
      watch.start();
      final image = picture.toImageSync(_chart.width.toInt(), _chart.height.toInt());
      await image.toByteData();
      watch.stop();
      image.dispose();
      picture.dispose();
    }
    best = math.min(best, watch.elapsedMicroseconds / 20);
  }
  return best;
}

/// 分段画法(现状): 在穿越点切开, 每段新建描边 Path、填充 Path、Paint, shader 按该段包围盒生成。
void _paintSegmented(Canvas canvas, List<Offset> points) {
  void paintSegment(List<Offset> segment, bool isLong) {
    canvas.drawPath(Path()..addPolygon(segment, false), _strokeOf[isLong ? _long : _short]!);
    final area = Path()
      ..addPolygon([...segment, Offset(segment.last.dx, _baseline), Offset(segment.first.dx, _baseline)], true);
    canvas.drawPath(area, Paint()..shader = (isLong ? _longGradient : _shortGradient).createShader(area.getBounds()));
  }

  var isLong = points.first.dy <= _baseline;
  var segment = [points.first];
  for (var i = 1; i < points.length; i++) {
    final (prev, point) = (points[i - 1], points[i]);
    if ((point.dy <= _baseline) != isLong) {
      final t = (_baseline - prev.dy) / (point.dy - prev.dy);
      final cross = Offset(prev.dx + (point.dx - prev.dx) * t, _baseline);
      paintSegment([...segment, cross], isLong);
      isLong = !isLong;
      segment = [cross];
    }
    segment.add(point);
  }
  paintSegment(segment, isLong);
}

/// 以 [split] 为界, 上方用 [above]、下方用 [below] 的竖直渐变; 在分界处放两个同位置的 stop 让颜色突变。
LinearGradient _splitGradient(List<Color> above, List<Color> below, double split) {
  final t = (split - _chart.top) / _chart.height;
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [...above, ...below],
    stops: [0, t, t, 1],
  );
}

/// 分界画法: 描边与填充各提交一次; Path 与 Paint 跨帧复用, [cached] 时 shader 也复用。
final class _Split {
  _Split({required this.cached});

  final bool cached;
  final _stroke = Paint()
    ..strokeWidth = 1
    ..style = PaintingStyle.stroke;
  final _fill = Paint();
  final _path = Path();
  bool _ready = false;

  void paint(Canvas canvas, List<Offset> points) {
    if (!cached || !_ready) {
      _stroke.shader = _splitGradient([_long, _long], [_short, _short], _baseline).createShader(_chart);
      _fill.shader = _splitGradient(
        [_long.withAlpha(128), _long.withAlpha(0)],
        [_short.withAlpha(0), _short.withAlpha(128)],
        _baseline,
      ).createShader(_chart);
      _ready = true;
    }
    _path
      ..reset()
      ..addPolygon(points, false);
    canvas.drawPath(_path, _stroke);
    _path
      ..lineTo(points.last.dx, _baseline)
      ..lineTo(points.first.dx, _baseline)
      ..close();
    canvas.drawPath(_path, _fill);
  }
}

void main() {
  group('单色折线图面积填充', () {
    final points = _wave(2);
    final bottom = _chart.bottom;

    test('现状: 每帧新建 Path、Paint, shader 按包围盒重建', () {
      final us = _measure((canvas) {
        canvas.drawPath(Path()..addPolygon(points, false), _strokeOf[_long]!);
        final area = Path()
          ..addPolygon([...points, Offset(points.last.dx, bottom), Offset(points.first.dx, bottom)], true);
        canvas.drawPath(area, Paint()..shader = _longGradient.createShader(area.getBounds()));
      });
      debugPrint('area / current: ${us.toStringAsFixed(1)}µs');
    });

    test('复用 Path 与 Paint, 每帧按固定矩形重建 shader', () {
      final path = Path();
      final fill = Paint();
      final us = _measure((canvas) {
        path
          ..reset()
          ..addPolygon(points, false);
        canvas.drawPath(path, _strokeOf[_long]!);
        path
          ..lineTo(points.last.dx, bottom)
          ..lineTo(points.first.dx, bottom)
          ..close();
        canvas.drawPath(path, fill..shader = _longGradient.createShader(_chart));
      });
      debugPrint('area / reuse path+paint, rebuild shader: ${us.toStringAsFixed(1)}µs');
    });

    test('复用 Path、Paint 与 shader', () {
      final path = Path();
      final fill = Paint()..shader = _longGradient.createShader(_chart);
      final us = _measure((canvas) {
        path
          ..reset()
          ..addPolygon(points, false);
        canvas.drawPath(path, _strokeOf[_long]!);
        path
          ..lineTo(points.last.dx, bottom)
          ..lineTo(points.first.dx, bottom)
          ..close();
        canvas.drawPath(path, fill);
      });
      debugPrint('area / reuse all: ${us.toStringAsFixed(1)}µs');
    });

    test('单独一次 createShader 与一次 Paint 分配', () {
      final shaderUs = _measure((_) => _longGradient.createShader(_chart));
      final paintUs = _measure((_) => Paint()..shader = null);
      debugPrint('micro / createShader: ${shaderUs.toStringAsFixed(2)}µs, Paint(): ${paintUs.toStringAsFixed(2)}µs');
    });
  });

  group('涨跌分色', () {
    for (final crossings in [2, 10, 30]) {
      final points = _wave(crossings);

      test('穿越约 $crossings 次: 分段(现状) / 分界每帧重建 shader / 分界复用 shader', () {
        final segmented = _measure((canvas) => _paintSegmented(canvas, points));
        final rebuild = _Split(cached: false);
        final split = _measure((canvas) => rebuild.paint(canvas, points));
        final reuse = _Split(cached: true);
        final cached = _measure((canvas) => reuse.paint(canvas, points));
        final line = LinePainter(
          style: () => const LineStyle.solid(color: _long, belowColor: _short),
        );
        final area = AreaPainter(
          style: () => AreaStyle(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [_long.withAlpha(0), _long.withAlpha(128)],
            ),
            belowGradient: LinearGradient(colors: [_short.withAlpha(0), _short.withAlpha(128)]),
          ),
        );
        final painters = _measure((canvas) {
          area.paintToBaseline(
            canvas,
            points,
            _baseline,
            shaderRect: _chart,
            split: _baseline,
          );
          line.paint(canvas, points, shaderRect: _chart, split: _baseline);
        });
        var actual = 0;
        for (var i = 1; i < points.length; i++) {
          if ((points[i].dy <= _baseline) != (points[i - 1].dy <= _baseline)) actual++;
        }
        debugPrint(
          'updown x$crossings (actual $actual) / segmented: ${segmented.toStringAsFixed(1)}µs, '
          'split rebuild: ${split.toStringAsFixed(1)}µs, split cached: ${cached.toStringAsFixed(1)}µs, '
          'painters: ${painters.toStringAsFixed(1)}µs',
        );
        expect(painters, lessThan(5));
      });
    }

    test('穿越约 30 次, 含光栅化: 分段(现状) / 分界复用 shader', () async {
      final points = _wave(30);
      final segmented = await _measureRaster((canvas) => _paintSegmented(canvas, points));
      final reuse = _Split(cached: true);
      final cached = await _measureRaster((canvas) => reuse.paint(canvas, points));
      debugPrint(
        'updown x30 raster / segmented: ${segmented.toStringAsFixed(1)}µs, split cached: ${cached.toStringAsFixed(1)}µs',
      );
    });
  });

  group('平滑曲线', () {
    final points = _wave(10);
    final fillGradient = LinearGradient(colors: [_long.withAlpha(128), _long.withAlpha(0)]);

    /// 同一组点按 [smoothness] 画实线 + 填充、虚线, 返回 (实线 + 填充, 虚线) 每帧录制耗时。
    (double, double) measure(double smoothness) {
      final line = LinePainter(
        style: () => LineStyle.solid(color: _long, smoothness: smoothness),
      );
      final area = AreaPainter(
        style: () => AreaStyle(gradient: fillGradient, smoothness: smoothness),
      );
      final dashed = LinePainter(
        style: () => LineStyle.dashed(color: _long, smoothness: smoothness),
      );
      final solid = _measure((canvas) {
        area.paintToBaseline(canvas, points, _chart.bottom, shaderRect: _chart);
        line.paint(canvas, points, shaderRect: _chart);
      });
      final dash = _measure((canvas) => dashed.paint(canvas, points, bounds: _chart));
      return (solid, dash);
    }

    test('录制: smoothness 0 / 0.35 / 1 的实线 + 填充与虚线', () {
      final results = {
        for (final s in [0.0, 0.35, 1.0]) s: measure(s),
      };
      for (final MapEntry(key: s, value: (solid, dash)) in results.entries) {
        debugPrint('smooth $s / line+fill: ${solid.toStringAsFixed(1)}µs, dashed: ${dash.toStringAsFixed(1)}µs');
      }
    });

    /// 实线 + 填充的两种建路径方式: addTo(弯曲段 cubicTo、近似直线段 lineTo), 或先按容差切成折线再一次 addPolygon。
    void Function(Canvas canvas) curvePainter(List<Offset> points, {required bool polygon}) {
      final stroke = Paint()
        ..color = _long
        ..style = PaintingStyle.stroke;
      final fill = Paint()..shader = fillGradient.createShader(_chart);
      final path = Path();
      void addEdge() {
        if (polygon) {
          path.addPolygon(SmoothCurve.flatten(points, 0.35), false);
        } else {
          SmoothCurve.addTo(path, points, 0.35);
        }
      }

      return (canvas) {
        path.reset();
        addEdge();
        canvas.drawPath(path, stroke);
        path.reset();
        addEdge();
        path
          ..lineTo(points.last.dx, _chart.bottom)
          ..lineTo(points.first.dx, _chart.bottom)
          ..close();
        canvas.drawPath(path, fill);
      };
    }

    test('O2 录制与光栅化: addTo / 切折线 addPolygon, 120 与 500 点', () async {
      for (final count in [120, 500]) {
        final dense = [
          for (var i = 0; i < count; i++)
            Offset(_chart.width * i / (count - 1), _baseline - 120 * math.sin(i / 3) * (0.3 + 0.7 * (i % 7) / 6)),
        ];
        final cubic = curvePainter(dense, polygon: false);
        final polygon = curvePainter(dense, polygon: true);
        final vertices = SmoothCurve.flatten(dense, 0.35).length;
        debugPrint(
          'O2 $count pts (flatten $vertices) / record addTo: ${_measure(cubic).toStringAsFixed(1)}µs, '
          'addPolygon: ${_measure(polygon).toStringAsFixed(1)}µs; '
          'raster addTo: ${(await _measureRaster(cubic)).toStringAsFixed(1)}µs, '
          'addPolygon: ${(await _measureRaster(polygon)).toStringAsFixed(1)}µs',
        );
      }
    });

    test('光栅化: 折线 / smoothness 0.35 的实线 + 填充', () async {
      Future<double> raster(double smoothness) {
        final line = LinePainter(
          style: () => LineStyle.solid(color: _long, smoothness: smoothness),
        );
        final area = AreaPainter(
          style: () => AreaStyle(gradient: fillGradient, smoothness: smoothness),
        );
        return _measureRaster((canvas) {
          area.paintToBaseline(
            canvas,
            points,
            _chart.bottom,
            shaderRect: _chart,
          );
          line.paint(canvas, points, shaderRect: _chart);
        });
      }

      final polyline = await raster(0);
      final smooth = await raster(0.35);
      debugPrint('smooth raster / polyline: ${polyline.toStringAsFixed(1)}µs, 0.35: ${smooth.toStringAsFixed(1)}µs');
    });
  });
}
