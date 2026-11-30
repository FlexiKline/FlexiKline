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

/// `dashPath` 按 bounds 切段, `drawDashPath` 取 bounds 的方式。
///
/// 契约: 只是少切 bounds 外的段, 与 bounds 相交的每一段与全量结果完全相同, 虚线相位不变。
/// 观察点是产出的每个 dash 的起止点。
library;

import 'dart:ui';

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

const _bounds = Rect.fromLTRB(0, 0, 400, 300);

/// 线宽为 0, 裁剪区不外扩, 便于与全量结果按同一矩形比对。
final _hairline = Paint()
  ..strokeWidth = 0
  ..color = const Color(0xFF448AFF);

typedef _Dash = ({Offset start, Offset end});

List<_Dash> _dashes(Path source, List<double> intervals, {Rect? bounds}) {
  return _metrics(dashPath(source, dashArray: CircularIntervalList<double>(intervals), bounds: bounds));
}

bool _touches(_Dash dash, Rect bounds) {
  return Rect.fromPoints(dash.start, dash.end).inflate(1e-6).overlaps(bounds) ||
      bounds.contains(dash.start) ||
      bounds.contains(dash.end);
}

List<_Dash> _inBounds(List<_Dash> dashes) => dashes.where((d) => _touches(d, _bounds)).toList();

/// 不传 bounds 的全量结果中与 [bounds] 相交的那些段。
List<_Dash> _visibleOfFull(Path source, List<double> intervals, Rect bounds) {
  return _dashes(source, intervals).where((d) => _touches(d, bounds)).toList();
}

Matcher _sameDashes(List<_Dash> expected) => predicate<List<_Dash>>((actual) {
  if (actual.length != expected.length) return false;
  for (var i = 0; i < actual.length; i++) {
    if ((actual[i].start - expected[i].start).distance > 1e-3) return false;
    if ((actual[i].end - expected[i].end).distance > 1e-3) return false;
  }
  return true;
}, 'the same ${expected.length} dashes');

void main() {
  group('dashPath bounds', () {
    test('左端远在区外: 只产出可见段, 且与全量结果的可见部分逐段相同', () {
      final line = Path()
        ..moveTo(-20003, 150)
        ..lineTo(200, 150);

      final clipped = _dashes(line, const [5, 3], bounds: _bounds);

      expect(clipped.length, lessThan(30), reason: '可见长度 200px, 8px 一个周期');
      expect(clipped, _sameDashes(_visibleOfFull(line, const [5, 3], _bounds)));
    });

    test('奇数个间隔: draw 每轮翻转, 跳过后相位仍对齐', () {
      final line = Path()
        ..moveTo(-10001, 10)
        ..lineTo(1000, 290);

      final clipped = _dashes(line, const [5, 3, 2], bounds: _bounds);

      expect(clipped, _sameDashes(_visibleOfFull(line, const [5, 3, 2], _bounds)));
    });

    test('完全在区外的轮廓不产出, 也不改变后一条轮廓的相位', () {
      final source = Path()
        ..moveTo(-5003, -50)
        ..lineTo(-10, -50)
        ..moveTo(10, 100)
        ..lineTo(390, 100);

      final clipped = _dashes(source, const [7, 4, 3], bounds: _bounds);

      expect(clipped, isNotEmpty);
      expect(clipped, _sameDashes(_visibleOfFull(source, const [7, 4, 3], _bounds)));
    });

    test('矩形左边远在区外: 只切可见段, 与全量结果的可见部分逐段相同', () {
      final rect = Path()..addRect(const Rect.fromLTRB(-30000, 50, 200, 250));

      final clipped = _dashes(rect, const [5, 3], bounds: _bounds);

      expect(clipped.length, lessThan(400), reason: '全长切段有 4 万段, 分块裁剪最多多留相邻块');
      expect(_inBounds(clipped), _sameDashes(_visibleOfFull(rect, const [5, 3], _bounds)));
    });

    test('折线一端远在区外: 只切可见段, 奇数个间隔相位仍对齐', () {
      final polyline = Path()..addPolygon(const [Offset(-30001, 50), Offset(200, 50), Offset(200, 250)], false);

      final clipped = _dashes(polyline, const [5, 3, 2], bounds: _bounds);

      expect(clipped.length, lessThan(400), reason: '全长切段有 4 万段, 分块裁剪最多多留相邻块');
      expect(_inBounds(clipped), _sameDashes(_visibleOfFull(polyline, const [5, 3, 2], _bounds)));
    });

    test('短轮廓整体可见: 与不传 bounds 的结果相同', () {
      final polyline = Path()..addPolygon(const [Offset(10, 50), Offset(200, 50), Offset(200, 250)], false);

      expect(
        _dashes(polyline, const [5, 3], bounds: _bounds),
        _sameDashes(_dashes(polyline, const [5, 3])),
      );
    });
  });

  test('间隔为空、总和为 0 或 NaN 时返回空路径', () {
    final line = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 0);

    expect(_dashes(line, const [0, 0]), isEmpty);
    expect(_dashes(line, const []), isEmpty);
    expect(_dashes(line, const [double.nan, 3]), isEmpty);
  });

  test('矩形一边远在区外 10 亿像素: 可见性按倍增步长探测, 单次切段不随长度线性增长', () {
    final rect = Path()..addRect(const Rect.fromLTRB(-1e9, 50, 200, 250));
    final canvas = _ClippedCanvas(_bounds);

    final watch = Stopwatch()..start();
    canvas.drawDashPath(rect, _hairline);
    watch.stop();

    expect(canvas.drawn!.computeMetrics().length, inInclusiveRange(1, 400));
    // 固定 512px 分块需要约 390 万次 extractPath, 耗时在秒级。
    expect(watch.elapsedMilliseconds, lessThan(100));
  });

  group('drawDashPath', () {
    final line = Path()
      ..moveTo(-20003, 150)
      ..lineTo(200, 150);
    const narrow = Rect.fromLTRB(100, 0, 200, 300);

    /// 跨边界的 dash 整段保留, 加上按线宽外扩, 最多越过边界一个 dash 加一个线宽。
    const edge = 5.0 + 1.0;

    test('不传 bounds 时取画布裁剪区并按线宽外扩: 紧贴裁剪区外的粗线仍切出可见段', () {
      // 线心在裁剪区下沿外 1px, 4px 线宽有一半落在区内。
      final below = Path()
        ..moveTo(0, _bounds.bottom + 1)
        ..lineTo(_bounds.right, _bounds.bottom + 1);
      final thick = Paint()
        ..strokeWidth = 4
        ..color = const Color(0xFF448AFF);

      final canvas = _ClippedCanvas(_bounds)..drawDashPath(below, thick);

      expect(canvas.clipQueries, 1);
      expect(_metrics(canvas.drawn!), isNotEmpty);
    });

    test('优先用传入的 bounds, 不读画布裁剪区', () {
      final canvas = _ClippedCanvas(_bounds)..drawDashPath(line, _hairline, bounds: narrow);

      expect(canvas.clipQueries, 0);
      expect(_metrics(canvas.drawn!), _sameDashes(_visibleOfFull(line, const [5, 3], narrow)));
    });

    test('drawLineByConfig 把 bounds 传到虚线与点线', () {
      for (final type in [LineType.dashed, LineType.dotted]) {
        final canvas = _ClippedCanvas(_bounds)
          ..drawLineByConfig(
            line,
            LineConfig(
              type: type,
              paint: const PaintConfig(color: Color(0xFF448AFF), strokeWidth: 1),
            ),
            bounds: narrow,
          );

        expect(canvas.clipQueries, 0, reason: '$type');
        final bounds = Rect.fromPoints(
          _metrics(canvas.drawn!).first.start,
          _metrics(canvas.drawn!).last.end,
        );
        expect(bounds.left, greaterThanOrEqualTo(narrow.left - edge), reason: '$type');
        expect(bounds.right, lessThanOrEqualTo(narrow.right + edge), reason: '$type');
      }
    });
  });
}

List<_Dash> _metrics(Path path) => [
  for (final metric in path.computeMetrics())
    (start: metric.getTangentForOffset(0)!.position, end: metric.getTangentForOffset(metric.length)!.position),
];

/// 裁剪区固定、记录最近一次 `drawPath` 的 [Canvas]。
class _ClippedCanvas implements Canvas {
  _ClippedCanvas(this.clip);

  final Rect clip;
  Path? drawn;

  /// [getLocalClipBounds] 被调用的次数。
  int clipQueries = 0;

  @override
  Rect getLocalClipBounds() {
    clipQueries++;
    return clip;
  }

  @override
  void drawPath(Path path, Paint paint) => drawn = path;

  @override
  void noSuchMethod(Invocation invocation) {}
}
