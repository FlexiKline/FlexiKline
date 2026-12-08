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

import 'package:flexi_kline/flexi_kline.dart';
// 测试走框架的声明更新入口; 该扩展未从库入口导出。
// ignore: implementation_imports
import 'package:flexi_kline/src/framework/export.dart' show PaintDelegateExt;
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'indicator_test_context.dart';
import 'recording_canvas.dart';
import 'reference_forward.dart';

const lineTestLength = 120;

/// 多周期指标的结果是 List, 每个周期一条线。
List<double?> listFields(Object? slot) => slot == null ? const [] : [for (final v in slot as List) v as double?];

/// 第 [i] 项加 1 的变体, 用于验证 tips 缓存的 key 覆盖每个字段。
double bump(double v) => (v.toDouble() + 1).toDouble();
double? bumpOrNull(double? v) => v == null ? null : bump(v);

/// 多周期指标的结果是 List: 第 [i] 项加 1。
List<dynamic Function(dynamic)> listVariants(int count) => [
  for (int i = 0; i < count; i++)
    (r) => [
      for (final (j, v) in (r as List<double?>).indexed) j == i ? bumpOrNull(v) : v,
    ],
];

void changeTicksText(FakeTheme t) => t.ticksTextColor = const Color(0xFF0000AA);

/// Path 存 float32: 按相对误差 1e-6 (至少 1e-3) 比较; OBV 的量级约 1e4。
double tolerance(double v) => v.abs() * 1e-6 + 1e-3;

Matcher nearOffset(Offset o) => isA<Offset>()
    .having((p) => p.dx, 'dx', closeTo(o.dx, tolerance(o.dx)))
    .having((p) => p.dy, 'dy', closeTo(o.dy, tolerance(o.dy)));

/// 路径总长: 点列表不清空时重复的点不改变外框, 但会让长度翻倍。
double pathLength(Path path) => path.computeMetrics().fold(0.0, (sum, m) => sum + m.length);

typedef LineMutate = void Function(FakeTheme theme);

/// tips 文本与对应线的颜色都取 [TipsConfig.style]。
TipsConfig recolor(TipsConfig tips, Color color) => tips.copyWith(style: tips.style.copyWith(color: color));

/// 多周期指标: 第一条线换色, 周期不变(不触发重算)。
List<PeriodParam> recolorFirst(List<PeriodParam> params, Color color) => [
  params.first.copyWith(color: color),
  ...params.skip(1),
];

/// 一个线型指标的绘制用例: 默认配置、画线的入口、线数、各线的值, 以及 tips 缓存的覆盖项。
class LineCase {
  LineCase(
    this.name,
    this.indicator,
    this.create,
    this.paintLines,
    this.lines, {
    required this.fields,
    required this.restyle,
    this.followsKlinePrecision = true,
    this.themeInputs = const [],
    this.variants = const [],
    this.hides = const [],
  });

  final String name;
  final ComputedIndicator indicator;
  final ComputedPaintObject Function() create;
  final void Function(ComputedPaintObject paintObject, Canvas canvas) paintLines;

  /// 默认配置下一帧的 drawPath 次数(每条显示的线一次)。
  final int lines;

  /// 结果里各条线的值, 顺序与 drawPath 一致。
  final List<double?> Function(Object? slot) fields;

  /// 只把第一条线(及其 tips)换成 [Color] 的新声明, 计算参数不变。
  final ComputedIndicator Function(ComputedIndicator indicator, Color color) restyle;

  /// tips 精度是否跟随 klineData.precision(OBV 的 precision 是固定值)。
  final bool followsKlinePrecision;

  /// tips 文本除参数头外读取的主题色: 变化后必须重排。
  final List<LineMutate> themeInputs;

  /// 每个变体只改结果的一个字段: 其余输入不变时也必须重排, 即每个字段都在 key 里。
  final List<dynamic Function(dynamic)> variants;

  /// 第 i 项返回只隐藏第 i 条线的新声明; 为空时不注册显隐用例。
  final List<ComputedIndicator Function(ComputedIndicator indicator)> hides;
}

KlineData lineTestData(ComputedIndicator indicator, {int precision = 2}) {
  final data = buildKlineDataFromOhlcv(randomWalkForward(lineTestLength), precision: precision);
  computeIndicator(indicator, data);
  data.start = 0;
  data.end = data.length;
  return data;
}

/// 注册一个线型指标的三组用例: 路径数与复用、左右边界、tips 缓存。
void runLinePaintCase(LineCase c) {
  group('${c.name} 折线与 tips', () {
    test('lines_one_path_per_line: 每条显示的线一次 drawPath, 跨帧不累积', () {
      final paintObject = c.create()..mount(c.indicator, MutablePaintContext(lineTestData(c.indicator)));
      final canvas = RecordingCanvas();
      c.paintLines(paintObject, canvas);

      expect(canvas.paths, hasLength(c.lines));
      for (final p in canvas.paths) {
        expect(p.path.getBounds().isEmpty, isFalse);
      }

      final again = RecordingCanvas();
      c.paintLines(paintObject, again);
      expect(
        [for (final p in again.paths) pathLength(p.path)],
        [for (final p in canvas.paths) pathLength(p.path)],
        reason: '复用的点列表与 Path 每帧清空',
      );
    });

    // 窗口两侧各多画一根; 子窗口里左右边缘都落在有值区内, 全窗口里左缘就是暖机后的首个值。
    for (final (start, end) in [(0, lineTestLength), (50, 80)]) {
      test('lines_left_to_right: 窗口 [$start, $end) 的点从左到右, 首尾是窗口外各一根与暖机边界', () {
        final data = lineTestData(c.indicator)
          ..start = start
          ..end = end;
        final paintObject = c.create()..mount(c.indicator, MutablePaintContext(data));
        final canvas = RecordingCanvas();
        c.paintLines(paintObject, canvas);

        for (final (line, recorded) in canvas.paths.indexed) {
          final points = <Offset>[
            for (var i = start == 0 ? 0 : start - 1; i < (end + 1).clamp(0, lineTestLength); i++)
              if (c.fields(data.list[i][0]).elementAtOrNull(line) case final v?)
                // 与 FixedLineGeometry 同口径: 最新根中心 496, 蜡烛宽 8。
                Offset(496 - (lineTestLength - 1 - i) * 8.0, 100 - v.toDouble()),
          ];
          final metrics = recorded.path.computeMetrics().toList();
          expect(metrics, hasLength(1), reason: 'line $line 应是一条连续折线');
          final metric = metrics.single;
          final reason = 'line $line';
          expect(metric.getTangentForOffset(0)!.position, nearOffset(points.first), reason: '$reason 起点');
          expect(metric.getTangentForOffset(metric.length)!.position, nearOffset(points.last), reason: '$reason 终点');
          var expected = 0.0;
          for (var k = 1; k < points.length; k++) {
            expected += (points[k] - points[k - 1]).distance;
          }
          expect(metric.length, closeTo(expected, tolerance(expected)), reason: '$reason 长度: 点集或点序不同');
        }
      });
    }

    test('indicator_update_resets_tips_and_line_styles: 声明更新后 tips 重排, 线色取新声明', () {
      final context = MutablePaintContext(lineTestData(c.indicator));
      final paintObject = c.create()..mount(c.indicator, context);
      const rect = Rect.fromLTWH(0, 0, 800, 100);
      final latest = context.klineData.list.last;
      void paintTips() => paintObject.paintTips(RecordingCanvas(), model: latest, tipsRect: rect);
      int firstLineColor() {
        final canvas = RecordingCanvas();
        c.paintLines(paintObject, canvas);
        return canvas.paths.first.color;
      }

      expect(layoutMisses(paintTips), 1);
      expect(layoutMisses(paintTips), 0);
      const color = Color(0xFF12AB34);
      expect(firstLineColor(), isNot(color.toARGB32()));

      // tips key 不含声明里的颜色: 靠框架在声明更新时 reset 资源。
      paintObject.doDidUpdateIndicator(c.restyle(c.indicator, color));
      expect(layoutMisses(paintTips), 1, reason: '声明更新后重排');
      expect(firstLineColor(), color.toARGB32(), reason: '线样式在 reset 后重新取值');
    });

    for (final (line, hide) in c.hides.indexed) {
      test('hidden_line_skipped: 隐藏第 $line 条线后不画它, Y 轴不计入它, tips 不含它', () {
        final shownData = lineTestData(c.indicator);
        final hidden = hide(c.indicator);
        final hiddenData = lineTestData(hidden);
        final shown = c.create()..mount(c.indicator, MutablePaintContext(shownData));
        final paintObject = c.create()..mount(hidden, MutablePaintContext(hiddenData));

        List<double> lengths(ComputedPaintObject p) {
          final canvas = RecordingCanvas();
          c.paintLines(p, canvas);
          return [for (final r in canvas.paths) pathLength(r.path)];
        }

        expect(lengths(paintObject), [...lengths(shown)]..removeAt(line), reason: '其余线不变');

        var lo = double.infinity, hi = double.negativeInfinity;
        for (final m in hiddenData.list) {
          for (final (j, v) in c.fields(m[0]).indexed) {
            if (j == line || v == null) continue;
            if (v < lo) lo = v;
            if (v > hi) hi = v;
          }
        }
        final range = paintObject.computeVisibleMinMax(0, hiddenData.length)!;
        expect((range.min, range.max), (lo, hi), reason: 'Y 轴只计入显示中的线');

        const rect = Rect.fromLTWH(0, 0, 800, 100);
        final shownTips = shown.paintTips(RecordingCanvas(), model: shownData.list.last, tipsRect: rect)!;
        final hiddenTips = paintObject.paintTips(RecordingCanvas(), model: hiddenData.list.last, tipsRect: rect)!;
        expect(hiddenTips.width, lessThan(shownTips.width), reason: 'tips 去掉了这条线的一段');
      });
    }

    test('tips_cached_until_input_changes: 同一输入只排版一次, 数值、精度或主题色变化各重排一次', () {
      final context = MutablePaintContext(lineTestData(c.indicator));
      final paintObject = c.create()..mount(c.indicator, context);
      final canvas = RecordingCanvas();
      const rect = Rect.fromLTWH(0, 0, 800, 100);
      void paint(FlexiCandleModel model) => paintObject.paintTips(canvas, model: model, tipsRect: rect);
      final list = context.klineData.list;
      // 最新两根: 所有指标都已过暖机期.
      final latest = list.last, previous = list[list.length - 2];

      expect(layoutMisses(() => paint(latest)), 1);
      expect(layoutMisses(() => paint(latest)), 0);
      expect(layoutMisses(() => paint(previous)), 1, reason: '数值变化');
      expect(layoutMisses(() => paint(latest)), 1, reason: '容量 1, 换回来要重排');

      for (final variant in c.variants) {
        final model = latest;
        final original = model[context.dataIndex];
        model[context.dataIndex] = variant(original!);
        expect(layoutMisses(() => paint(model)), 1, reason: '只改一个字段');
        model[context.dataIndex] = original;
        expect(layoutMisses(() => paint(model)), 1, reason: '还原后与上一次文本不同');
      }

      for (final mutate in c.themeInputs) {
        mutate(context.theme);
        expect(layoutMisses(() => paint(latest)), 1, reason: '主题色变化');
        expect(layoutMisses(() => paint(latest)), 0);
      }

      if (c.followsKlinePrecision) {
        context.klineData = lineTestData(c.indicator, precision: 4);
        expect(layoutMisses(() => paint(context.klineData.list.last)), 1, reason: '精度变化');
      }
    });
  });
}
