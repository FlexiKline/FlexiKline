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

/// 十字线 Tooltip 的内容来源与卡片装饰。
///
/// 覆盖层级：controller 的 `onCrossFollow` / `onCrossToggle` → `paintCross`。
/// 不覆盖：手势识别与 Widget 坐标转换。
@TestOn('vm')
library;

import 'dart:ui' show PictureRecorder;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/support.dart';

const _spec = KlineSpec(symbol: 'CROSS-TOOLTIP', interval: FlexiTimeInterval(1, TimeUnit.minute));
const _red = Color(0xFFFF0000);

void main() {
  late FlexiKlineController chart;

  Future<void> arrange(WidgetTester tester) async {
    final scene = ControllerScenario();
    addTearDown(scene.dispose);
    await scene.initWithData(_spec, genFlatCandleList(count: 50), canvasWidth: 400);
    chart = scene.controller;
    chart.flushPendingKlineData();
    await paintChartFrame(tester, chart);
  }

  Offset focus() => Offset(chart.indexToDx(chart.klineData.length - 5), chart.mainRect.center.dy);

  RecordingCanvas paintCross() {
    final canvas = RecordingCanvas();
    chart.paintCross(canvas, chart.canvasRect.size);
    return canvas;
  }

  /// 关掉 Tooltip 时 paintCross 画的段落数, 即十字线刻度等其余内容。
  int baseParagraphs() {
    final show = chart.crossConfig.tooltipConfig;
    chart.updateCrossConfig((c) => c.copyWith(tooltipConfig: show.copyWith(show: false)));
    final count = paintCross().countOf(#drawParagraph);
    chart.updateCrossConfig((c) => c.copyWith(tooltipConfig: show));
    return count;
  }

  group('tooltipBuilder', () {
    testWidgets('为 null 或返回 null 时用默认文案生成', (tester) async {
      await arrange(tester);
      chart.onCrossFollow(focus());
      final base = baseParagraphs();
      final model = chart.klineData[chart.klineData.length - 5];
      final rows = chart.generateTooltipInfoListByLabels(defaultTooltipLabels, model: model).length;

      expect(paintCross().countOf(#drawParagraph), base + rows * 2);

      chart.tooltipBuilder = (current, {prev}) => null;
      expect(paintCross().countOf(#drawParagraph), base + rows * 2);
    });

    testWidgets('返回的行原样画出, 返回空列表时不画 Tooltip', (tester) async {
      await arrange(tester);
      chart.onCrossFollow(focus());
      final base = baseParagraphs();

      chart.tooltipBuilder = (current, {prev}) => [TooltipInfo(label: 'L', value: 'V')];
      expect(paintCross().countOf(#drawParagraph), base + 2);

      chart.tooltipBuilder = (current, {prev}) => const [];
      final canvas = paintCross();
      expect(canvas.countOf(#drawParagraph), base);
      expect(canvas.rrectBounds, isEmpty);
    });

    group('默认文案的涨跌幅与振幅', () {
      FlexiCandleModel candle(num open, num close) => FlexiCandleModel.init(
        candle: CandleModel(timestamp: 0, open: open, high: 2, low: 0, close: close, volume: 1),
        count: 0,
      );
      const labels = {TooltipLabel.chgRate: 'chgRate', TooltipLabel.range: 'range'};

      Map<String, (String, Color?)> rows(FlexiCandleModel model, FlexiCandleModel prev) => {
        for (final row in chart.generateTooltipInfoListByLabels(labels, model: model, prev: prev))
          row.label: (row.value, row.valueStyle?.color),
      };

      testWidgets('开盘价或上一根收盘价为 0 时显示空值, 用中性色', (tester) async {
        await arrange(tester);
        final neutral = chart.theme.tooltipTextColor;

        expect(rows(candle(0, 1), candle(1, 0)), {'chgRate': ('--%', neutral), 'range': ('--%', neutral)});
      });

      testWidgets('涨跌幅为 0 时用中性色, 为正时用涨色', (tester) async {
        await arrange(tester);
        final neutral = chart.theme.tooltipTextColor;

        expect(rows(candle(1, 1), candle(1, 1))['chgRate'], ('0.00%', neutral));
        expect(rows(candle(1, 2), candle(1, 1))['chgRate'], ('100.00%', chart.theme.longColor));
      });
    });

    testWidgets('点击关闭十字线时不调用 builder', (tester) async {
      await arrange(tester);
      var calls = 0;
      chart.tooltipBuilder = (current, {prev}) {
        calls++;
        return null;
      };

      expect(chart.onCrossToggle(focus()), isTrue);
      expect(chart.onCrossToggle(focus()), isFalse);

      expect(calls, 0);
    });
  });

  group('跨帧复用', () {
    testWidgets('tooltipBuilder 每帧返回内容相同的新列表时, 卡片复用上一帧的排版', (tester) async {
      await arrange(tester);
      chart.tooltipBuilder = (model, {prev}) => [
        TooltipInfo(label: 'Close', value: '${model.close}'),
        TooltipInfo(label: 'Vol', value: '${model.vol}'),
      ];
      // 首帧之后卡片的最小宽度记为首帧实际宽度, 第二帧约束变化会重排一次, 之后稳定。
      chart.onCrossFollow(focus());
      paintCross();
      paintCross();

      TooltipPainter.debugMeasureCount = 0;
      chart.onCrossFollow(focus() + const Offset(0, 5));
      paintCross();
      expect(TooltipPainter.debugMeasureCount, 0);
    });

    testWidgets('十字线停在同一根蜡烛上时, 第二帧起 Tooltip 不重新排版', (tester) async {
      await arrange(tester);
      chart.onCrossFollow(focus());
      paintCross();

      TextLayoutCache.debugMissCount = 0;
      chart.onCrossFollow(focus() + const Offset(0, 5));
      paintCross();
      expect(TextLayoutCache.debugMissCount, 0);
    });
  });

  group('卡片装饰', () {
    // Paint 以 float32 存色, 按 ARGB 整数比较。
    Iterable<int> fillColors(RecordingCanvas canvas) => canvas.invocations
        .where((i) => i.memberName == #drawRRect)
        .map((i) => (i.positionalArguments[1] as Paint).color.toARGB32());

    testWidgets('未配背景色时用主题 tooltipBg, 配置的背景色优先', (tester) async {
      await arrange(tester);
      chart.onCrossFollow(focus());
      expect(fillColors(paintCross()), contains(chart.theme.tooltipBg.toARGB32()));

      chart.updateCrossConfig((c) => c.copyWith(tooltipConfig: c.tooltipConfig.copyWith(backgroundColor: _red)));
      final colors = fillColors(paintCross());
      expect(colors, contains(_red.toARGB32()));
      expect(colors, isNot(contains(chart.theme.tooltipBg.toARGB32())));
    });

    testWidgets('配置的边框与阴影画到卡片上', (tester) async {
      await arrange(tester);
      chart.onCrossFollow(focus());
      final plain = paintCross();

      chart.updateCrossConfig(
        (c) => c.copyWith(
          tooltipConfig: c.tooltipConfig.copyWith(
            border: const BorderSide(color: _red),
            shadows: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
          ),
        ),
      );
      final decorated = paintCross();

      expect(decorated.countOf(#drawDRRect), plain.countOf(#drawDRRect) + 1, reason: '边框');
      expect(decorated.countOf(#drawRRect), plain.countOf(#drawRRect) + 1, reason: '阴影');
    });
  });

  group('绘制顺序', () {
    testWidgets('十字线最底, 指标的十字线内容压在 Tooltip 之上', (tester) async {
      final scene = ControllerScenario(config: FakeFlexiKlineConfiguration(mainChildren: {directKey(0)}));
      addTearDown(scene.dispose);
      await scene.initWithData(
        _spec,
        genFlatCandleList(count: 50),
        mainIndicators: [_CrossProbeIndicator(key: directKey(0))],
        canvasWidth: 400,
      );
      chart = scene.controller;
      chart.flushPendingKlineData();
      await paintChartFrame(tester, chart);
      chart.onCrossFollow(focus());

      final calls = paintCross().invocations.map((i) => i.memberName).toList();
      final probe = calls.indexOf(#drawRect);
      // 交点圆只由十字线绘制; Tooltip 卡片是此场景下唯一的 drawRRect。
      final card = calls.indexOf(#drawRRect);
      expect(card, isNonNegative);
      expect(calls.indexOf(#drawCircle), lessThan(card));
      expect(probe, greaterThan(card));
    });
  });

  group('点击 Tooltip', () {
    /// 画出带一行可点击内容的 Tooltip, 返回卡片外框与第一行外框。
    Future<({Rect card, Rect row, List<String> taps})> arrangeTappable(WidgetTester tester) async {
      await arrange(tester);
      final taps = <String>[];
      chart.tooltipBuilder = (model, {prev}) => [
        TooltipInfo(label: 'A', value: 'tap', onTap: () => taps.add('row')),
        TooltipInfo(label: 'B', value: 'plain'),
      ];
      chart.onCrossFollow(focus());
      final canvas = paintCross();
      final card = canvas.rrectBounds.first;
      expect(chart.tooltipRect, card, reason: 'tooltipRect 即最近一次绘制的卡片外框');
      // 第一行从卡片顶部内边距之下开始。
      final row = Rect.fromLTWH(card.left, card.top + chart.crossConfig.tooltipConfig.padding.top, card.width, 8);
      return (card: card, row: row, taps: taps);
    }

    testWidgets('命中带回调的行: 执行回调并保留十字线', (tester) async {
      final r = await arrangeTappable(tester);

      expect(chart.onTap(r.row.center), isTrue);

      expect(r.taps, ['row']);
      expect(chart.isCrossing, isTrue);
    });

    testWidgets('落在卡片其余位置: 吞掉点击, 十字线保持', (tester) async {
      final r = await arrangeTappable(tester);
      final padding = chart.crossConfig.tooltipConfig.padding;
      // 卡片顶部内边距内, 在任何一行之外。
      final onPadding = Offset(r.card.center.dx, r.card.top + padding.top / 2);
      expect(r.row.contains(onPadding), isFalse, reason: '前置条件: 该点不在带回调的行内');

      expect(chart.onTap(onPadding), isTrue);

      expect(r.taps, isEmpty);
      expect(chart.isCrossing, isTrue);
      expect(chart.tooltipRect, r.card);
    });

    testWidgets('十字线移动后到下一帧绘制前, tooltipRect 保持屏幕上的外框, 点击仍按它命中', (tester) async {
      final r = await arrangeTappable(tester);
      // 移到另一半, 下一帧 Tooltip 会换到另一侧; 此刻尚未绘制。
      chart.onCrossFollow(Offset(chart.mainRect.right - 10, chart.mainRect.center.dy));

      expect(chart.tooltipRect, r.card);
      expect(chart.onTap(r.row.center), isTrue);
      expect(r.taps, ['row']);
    });

    testWidgets('卡片之外: 不拦截', (tester) async {
      final r = await arrangeTappable(tester);

      expect(chart.onTap(Offset(r.card.left - 30, r.card.bottom + 30)), isFalse);
      expect(chart.isCrossing, isTrue);
    });
  });

  group('十字线价格标签', () {
    testWidgets('十字点在中线哪一侧, 标签就贴哪一侧, 与 Tooltip 相反', (tester) async {
      chart = FlexiKlineController(configuration: FakeFlexiKlineConfiguration());
      addTearDown(chart.dispose);
      chart.switchKlineData(_spec);
      chart.replaceKlineData(_spec, genFlatCandleList(count: 50));
      chart.mountIndicators(
        candle: CandleIndicator(showCountdown: false, padding: EdgeInsets.zero),
        time: TestTimeIndicator(),
        mainIndicators: const [],
        subIndicators: const [],
      );
      chart.initState();
      chart.setAdaptLayoutMode(width: 400);
      chart.flushPendingKlineData();
      chart.paintChart(Canvas(PictureRecorder()), chart.canvasRect.size);
      await tester.pump();
      final tooltip = chart.crossConfig.tooltipConfig;
      chart.updateCrossConfig((c) => c.copyWith(tooltipConfig: tooltip.copyWith(show: false)));
      final center = chart.mainChartRect.center;

      double labelDx(double dx) {
        chart.onCrossFollow(Offset(dx, center.dy));
        // 价格标签垂直居中于十字点, 取同一水平线上的段落, 排除时间轴等其余标签。
        final offsets = paintCross().paragraphOffsets.where((o) => (o.dy - center.dy).abs() < 20);
        return offsets.single.dx;
      }

      expect(labelDx(center.dx - 100), lessThan(labelDx(center.dx + 100)));
    });
  });

  group('让出 Y 轴刻度列', () {
    const canvasWidth = 400.0;
    const margin = 16.0;

    /// 画一帧让刻度宽度落进热区, 十字线停在 [dx] 后画 cross, 返回 Tooltip 卡片外框与刻度列宽。
    Future<({Rect card, double ticks})> paintCard(
      WidgetTester tester, {
      required AxisDirection side,
      required double dx,
      EdgeInsets padding = EdgeInsets.zero,
      bool avoid = true,
      bool showTicks = true,
    }) async {
      final scene = ControllerScenario(config: FakeFlexiKlineConfiguration(mainIndicatorDefaultPadding: padding));
      addTearDown(scene.dispose);
      await scene.initWithData(
        _spec,
        genFlatCandleList(count: 50),
        canvasWidth: canvasWidth,
        candle: TestCandleIndicator(visibleMinMaxFromData: true, yAxisSide: side),
      );
      chart = scene.controller;
      chart.flushPendingKlineData();
      final tooltip = chart.crossConfig.tooltipConfig;
      chart.updateCrossConfig((c) => c.copyWith(tooltipConfig: tooltip.copyWith(avoidYAxisTicks: avoid)));
      chart.updateSettingConfig((c) => c.copyWith(showYAxisTick: showTicks));
      chart.paintChart(Canvas(PictureRecorder()), chart.canvasRect.size);
      tester.binding.scheduleFrame();
      await tester.pump();
      chart.onCrossFollow(Offset(dx, chart.mainRect.center.dy));
      final cards = paintCross().rrectBounds;
      expect(cards, isNotEmpty, reason: 'Tooltip 卡片应已绘制');
      return (card: cards.first, ticks: chart.chartZoomSlideBarRect.width);
    }

    testWidgets('刻度在右: 右侧 Tooltip 让到刻度列之前', (tester) async {
      final r = await paintCard(tester, side: AxisDirection.right, dx: 50);
      expect(r.ticks, greaterThan(0), reason: '前置条件: 刻度宽度已收敛');
      expect(r.card.right, closeTo(canvasWidth - r.ticks - margin, 0.01));
    });

    testWidgets('开关关闭、刻度不显示: 右侧 Tooltip 贴主区边缘', (tester) async {
      final off = await paintCard(tester, side: AxisDirection.right, dx: 50, avoid: false);
      expect(off.card.right, closeTo(canvasWidth - margin, 0.01));
      final hidden = await paintCard(tester, side: AxisDirection.right, dx: 50, showTicks: false);
      expect(hidden.card.right, closeTo(canvasWidth - margin, 0.01));
    });

    testWidgets('刻度在左: 左侧 Tooltip 让到刻度列之后', (tester) async {
      final r = await paintCard(tester, side: AxisDirection.left, dx: 350);
      expect(r.ticks, greaterThan(0));
      expect(r.card.left, closeTo(r.ticks + margin, 0.01));
    });

    testWidgets('刻度在左: 右侧 Tooltip 不受影响', (tester) async {
      final r = await paintCard(tester, side: AxisDirection.left, dx: 50);
      expect(r.card.right, closeTo(canvasWidth - margin, 0.01));
    });

    testWidgets('左右侧按图表区中线判定, 不受 padding.left 影响', (tester) async {
      // 图表区 [60, 400], 中线 230: dx=200 在中线左侧, Tooltip 应在右侧;
      // 拿画布坐标与宽度的一半(170)比较会被判到左侧。
      final r = await paintCard(
        tester,
        side: AxisDirection.left,
        dx: 200,
        padding: const EdgeInsets.only(left: 60),
      );
      expect(r.card.right, closeTo(canvasWidth - margin, 0.01));
    });
  });
}

/// 在 paintCross 里画一个 drawRect 标记, 代表指标压在十字线之上的 cross 内容。
class _CrossProbeIndicator extends DirectIndicator {
  _CrossProbeIndicator({required super.key}) : super(height: 100, autoActivate: false, padding: EdgeInsets.zero);

  @override
  DirectPaintObject<DirectIndicator> createPaintObject() => _CrossProbeObject();
}

class _CrossProbeObject extends DirectPaintObject<_CrossProbeIndicator> {
  @override
  MinMax? computeVisibleMinMax(int start, int end) => null;
  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {}
  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint());
  }
}
