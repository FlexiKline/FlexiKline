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

// ignore_for_file: deprecated_member_use

import 'dart:ui' as ui;

import 'package:flexi_formatter/flexi_formatter.dart';
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/src/macd/macd.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/indicator_test_context.dart';
import '../support/recording_canvas.dart';
import '../support/reference_forward.dart';

/// MACD 指数平滑异同移动平均线：库内数据测试。
///
/// 首值种子口径(通达信 / TradingView): 快慢 EMA 与 DEA 都以第一根起步，DIF₀ = DEA₀ = 0，
/// 从最旧一根(index = 0)起每根都有值，没有暖机期，只有 1 根数据也出值；柱 MACD = (DIF − DEA) × 2。
///
/// 期望值不编造 golden：
/// - 常数序列：快慢 EMA 相等 → DIF=0、DEA=0、MACD 柱=0。
/// - 上升序列：快线 EMA 高于慢线 EMA → 最新一根 DIF>0（定性可推导）。
/// - 手算 `macd_tdx_hand_s2l3m2`（Python fractions 精确计算）。
/// - 正序参考实现 `refMacdTdx` 的差分与随机游走钉点。
///
/// 数据按时间升序：list[0] 最旧；MACD 从最旧向最新递推。
/// 结果存储形式：`list[i].get<MacdResult>(0)`（DIF/DEA/MACD/emaShort/emaLong）。

MACDIndicator _macdIndicator({int s = 12, int l = 26, int m = 9}) {
  return MACDIndicator(
    calcParam: MACDParam(s: s, l: l, m: m),
    tipsPadding: EdgeInsets.zero,
    lineWidth: 1.0,
  );
}

MacdResult? _macdAt(KlineData d, int i) => d.list[i].get<MacdResult>(0);

void dataTests() {
  const eps = 1e-9;

  group('MACD 常数归零', () {
    test('macd_constant_series_all_zero: 常数序列每一根的 DIF/DEA/MACD 都为 0', () {
      // 常数 100, len=50 → 首值种子: 每一根(含最旧一根)都有结果, 且全为 0.
      const c = 100.0;
      final klineData = buildKlineDataFromCloses(List.filled(50, c));
      computeIndicator(_macdIndicator(), klineData);

      for (int i = 0; i < klineData.list.length; i++) {
        final r = _macdAt(klineData, i);
        expect(r, isNotNull, reason: 'index $i 应有 MacdResult');
        expect(r!.dif.toDouble(), closeTo(0.0, 1e-6), reason: 'index $i dif');
        expect(r.dea.toDouble(), closeTo(0.0, 1e-6), reason: 'index $i dea');
        expect(r.macd.toDouble(), closeTo(0.0, 1e-6), reason: 'index $i macd');
        // 快慢 EMA 都应等于常数本身。
        expect(r.emaShort.toDouble(), closeTo(c, 1e-6), reason: 'index $i emaShort');
        expect(r.emaLong.toDouble(), closeTo(c, 1e-6), reason: 'index $i emaLong');
      }
    });

    test('macd_single_candle_all_zero: 只有 1 根时 i=0 即出值，DIF/DEA/MACD 都为 0', () {
      final klineData = buildKlineDataFromCloses([100.0]);
      computeIndicator(_macdIndicator(), klineData);

      final r = _macdAt(klineData, 0);
      expect(r, isNotNull);
      expect(r!.dif.toDouble(), 0.0);
      expect(r.dea.toDouble(), 0.0);
      expect(r.macd.toDouble(), 0.0);
      expect(r.emaShort.toDouble(), 100.0);
      expect(r.emaLong.toDouble(), 100.0);
    });
  });

  group('MACD 手算', () {
    // macd_tdx_hand_s2l3m2: MACD(2,3,2)，收盘价 [10, 12, 11, 13]。
    // SMA 种子口径要先凑够 max(l,s)+m=5 根才出值，len=4 时一个值都不出，所以这个用例能区分首值种子与 SMA 种子。
    test('macd_tdx_hand_s2l3m2: 首值种子的 EMA/DIF/DEA/MACD 与手算一致', () {
      final klineData = buildKlineDataFromCloses([10.0, 12.0, 11.0, 13.0]);
      computeIndicator(_macdIndicator(s: 2, l: 3, m: 2), klineData);

      const emaS = [10.0, 34 / 3, 100 / 9, 334 / 27];
      const emaL = [10.0, 11.0, 11.0, 12.0];
      const dif = [0.0, 1 / 3, 1 / 9, 10 / 27];
      const dea = [0.0, 2 / 9, 4 / 27, 8 / 27];
      const macd = [0.0, 2 / 9, -2 / 27, 4 / 27];
      for (int i = 0; i < 4; i++) {
        final r = _macdAt(klineData, i);
        expect(r, isNotNull, reason: 'i=$i 应有 MacdResult');
        expect(r!.emaShort.toDouble(), closeTo(emaS[i], eps), reason: 'i=$i emaShort');
        expect(r.emaLong.toDouble(), closeTo(emaL[i], eps), reason: 'i=$i emaLong');
        expect(r.dif.toDouble(), closeTo(dif[i], eps), reason: 'i=$i dif');
        expect(r.dea.toDouble(), closeTo(dea[i], eps), reason: 'i=$i dea');
        expect(r.macd.toDouble(), closeTo(macd[i], eps), reason: 'i=$i macd');
      }
    });
  });

  group('MACD 正常趋势', () {
    test('macd_uptrend_dif_positive: 上升序列最新一根 DIF>0', () {
      // closes(旧→新)=[1,2,...,50]，即随时间上升(最新=50 最高)。
      // 快线 EMA(12) 比慢线 EMA(26) 更贴近近端高价 → DIF=emaShort-emaLong>0。
      final closes = [for (int v = 1; v <= 50; v++) v.toDouble()];
      final klineData = buildKlineDataFromCloses(closes);
      computeIndicator(_macdIndicator(), klineData);

      final r = _macdAt(klineData, 49);
      expect(r, isNotNull);
      expect(r!.emaShort.toDouble() > r.emaLong.toDouble(), isTrue, reason: '上升趋势快线应高于慢线');
      expect(r.dif.toDouble() > 0, isTrue, reason: '上升趋势最新 DIF 应为正');
    });
  });

  group('MACD 边界', () {
    test('macd_invalid_param_no_output: 快线不小于慢线或周期非正时不出值', () {
      for (final param in const [
        MACDParam(s: 26, l: 12, m: 9),
        MACDParam(s: 12, l: 12, m: 9),
        MACDParam(s: 0, l: 26, m: 9),
        MACDParam(s: 12, l: 26, m: 0),
      ]) {
        final klineData = buildKlineDataFromCloses(List.filled(40, 100.0));
        computeIndicator(_macdIndicator(s: param.s, l: param.l, m: param.m), klineData);
        for (int i = 0; i < klineData.list.length; i++) {
          expect(_macdAt(klineData, i), isNull, reason: '$param index $i');
        }
      }
    });
  });

  group('MACD 与正序参考实现差分', () {
    test('macd_matches_tdx_reference: 120 / 300 根随机游走与 refMacdTdx 逐根一致，含钉点', () {
      for (final len in const [120, 300]) {
        final forward = randomWalkForward(len);
        final data = buildKlineDataFromOhlcv(forward);
        computeIndicator(_macdIndicator(), data);
        final ref = refMacdTdx(
          [for (final b in forward) b.c],
          s: 12,
          l: 26,
          m: 9,
        );

        for (int t = 0; t < len; t++) {
          final r = _macdAt(data, t);
          expect(r, isNotNull, reason: 'len=$len t=$t 首值种子: 每一根都应有值');
          expect(r!.dif.toDouble(), closeTo(ref.dif[t]!, 1e-8), reason: 'len=$len t=$t DIF');
          expect(r.dea.toDouble(), closeTo(ref.dea[t]!, 1e-8), reason: 'len=$len t=$t DEA');
          expect(r.macd.toDouble(), closeTo(ref.macd[t]!, 1e-8), reason: 'len=$len t=$t MACD');
        }

        // 随机游走钉点 (误差 1e-6): t=0 全为 0; t=1 / t=119 / t=299.
        final first = _macdAt(data, 0)!;
        expect(first.dif.toDouble(), 0);
        expect(first.dea.toDouble(), 0);
        expect(first.macd.toDouble(), 0);
        final second = _macdAt(data, 1)!;
        expect(second.dif.toDouble(), closeTo(0.022641, 1e-6));
        expect(second.dea.toDouble(), closeTo(0.004528, 1e-6));
        expect(second.macd.toDouble(), closeTo(0.036225, 1e-6));
        final t119 = _macdAt(data, 119)!;
        expect(t119.dif.toDouble(), closeTo(-1.139348, 1e-6));
        expect(t119.dea.toDouble(), closeTo(-1.570970, 1e-6));
        expect(t119.macd.toDouble(), closeTo(0.863244, 1e-6));
        if (len == 300) {
          final last = _macdAt(data, 299)!;
          expect(last.dif.toDouble(), closeTo(-0.750754, 1e-6));
          expect(last.dea.toDouble(), closeTo(-0.436453, 1e-6));
          expect(last.macd.toDouble(), closeTo(-0.628602, 1e-6));
        }
      }
    });
  });

  group('MACD 显隐与默认样式', () {
    // 与 macd_tdx_hand_s2l3m2 同一份数据。
    final handCloses = [10.0, 12.0, 11.0, 13.0];

    /// 用 [indicator] 计算并挂载 PaintObject，返回全部可见区的 Y 轴区间。
    MinMax? visibleMinMax(MACDIndicator indicator) {
      final data = buildKlineDataFromCloses(handCloses);
      return mountComputedPaintObject(indicator, data).computeVisibleMinMax(0, data.length);
    }

    test('macd_visible_minmax_respects_is_show: Y 轴只计入显示中的项，并覆盖最旧一根', () {
      final base = _macdIndicator(s: 2, l: 3, m: 2);
      final hideMacd = base.macdTips.copyWith(isShow: false);
      final hideDif = base.difTips.copyWith(isShow: false);
      final hideDea = base.deaTips.copyWith(isShow: false);

      final all = visibleMinMax(base);
      expect(all, isNotNull);
      expect(all!.max.toDouble(), closeTo(10 / 27, eps), reason: '三项都显示: DIF(t=3)');
      expect(all.min.toDouble(), closeTo(-2 / 27, eps), reason: '三项都显示: MACD(t=2)');

      // 隐藏 MACD 柱: 剩 DIF、DEA。min 0 只来自最旧一根 (i=0, DIF=DEA=0)，说明区间起点包含 0.
      final noMacd = visibleMinMax(base.copyWith(macdTips: hideMacd));
      expect(noMacd!.max.toDouble(), closeTo(10 / 27, eps), reason: '只隐藏 MACD: DIF(t=3)');
      expect(noMacd.min.toDouble(), closeTo(0, eps), reason: '只隐藏 MACD: 最旧一根的 0');

      final noDif = visibleMinMax(base.copyWith(difTips: hideDif));
      expect(noDif!.max.toDouble(), closeTo(8 / 27, eps), reason: '只隐藏 DIF: DEA(t=3)');
      expect(noDif.min.toDouble(), closeTo(-2 / 27, eps), reason: '只隐藏 DIF: MACD(t=2)');

      expect(
        visibleMinMax(base.copyWith(macdTips: hideMacd, difTips: hideDif, deaTips: hideDea)),
        isNull,
        reason: '三项都隐藏',
      );
    });

    test('macd_default_style: 三线颜色、参数头、柱宽与蜡烛同宽、默认上升时空心', () {
      final indicator = MACDIndicator();
      expect(indicator.calcParam, const MACDParam(s: 12, l: 26, m: 9));
      expect(indicator.macdLabel, 'MACD');
      expect(indicator.macdTips.label, 'MACD:$nbsp');
      expect(indicator.difTips.label, 'DIF:$nbsp');
      expect(indicator.deaTips.label, 'DEA:$nbsp');
      expect(indicator.difTips.style.color, const Color(0xFFF15866));
      expect(indicator.deaTips.style.color, const Color(0xFF326AD5));
      expect(indicator.macdTips.style.color, const Color(0xFFF4BE4E));
      expect(indicator.barWidthRatio, 1);
      expect(indicator.hollowWhenRising, isTrue);
      expect([indicator.macdTips.isShow, indicator.difTips.isShow, indicator.deaTips.isShow], everyElement(isTrue));
    });

    test('macd_bar_width_json_roundtrip: barWidthRatio 等新字段往返不丢；旧配置没有这些字段时读成默认值', () {
      for (final ratio in const [0.2, 0.5, 1.0]) {
        final restored = MACDIndicator.fromJson(
          MACDIndicator(barWidthRatio: ratio, hollowWhenRising: false, macdLabel: 'MACDX').toJson(),
        );
        expect(restored.barWidthRatio, ratio);
        expect(restored.hollowWhenRising, isFalse);
        expect(restored.macdLabel, 'MACDX');
        expect(restored.difTips.style.color, const Color(0xFFF15866));
        expect(restored.macdTips.style.color, const Color(0xFFF4BE4E));
      }

      // 生成的 fromJson 对缺失字段取构造默认值, 不是兼容读取代码; 改名前存下的 barWidth(像素)不会被读成比率.
      final json = Map<String, dynamic>.of(MACDIndicator().toJson())
        ..remove('barWidthRatio')
        ..remove('hollowWhenRising')
        ..['barWidth'] = 3;
      final fromOld = MACDIndicator.fromJson(json);
      expect(fromOld.barWidthRatio, 1);
      expect(fromOld.hollowWhenRising, isTrue);
    });
  });
}

/// 蜡烛宽 7、间距 1: 实心柱线宽 = 7 × 比率, 空心矩形宽 = (7 - 1) × 比率.
const double _candleWidth = 7;
const double _candleSpacing = 1;

/// 涨跌色: 空心柱按它们从路径里认出, DIF/DEA 取主题的 lineChartColor, 与之不同。
const Color _longHollow = Color(0xFF00AA00);
const Color _shortHollow = Color(0xFFAA0000);

/// 固定蜡烛几何与取色, 其余走真实的 paintMacdChart.
class _FixedGeometryPaintObject extends MACDPaintObject<MACDIndicator> {
  @override
  double get candleWidth => _candleWidth;
  @override
  double get candleSpacing => _candleSpacing;
  @override
  double get candleActualWidth => _candleWidth + _candleSpacing;
  @override
  double get candleWidthHalf => candleActualWidth / 2;
  @override
  double get latestCandleDx => 500 - candleWidthHalf;
  @override
  Color get longColor => _longHollow;
  @override
  Color get shortColor => _shortHollow;
  @override
  double valueToDy(double value, {bool correct = false}) => 100 - value.toDouble() * 10;
}

/// 记下 tips 的 span, 断言文本内容; 绘制仍走真实实现.
class _TipsCapturePaintObject extends MACDPaintObject<MACDIndicator> {
  InlineSpan? lastTips;

  @override
  Size paintTipsText(
    Canvas canvas,
    Object key, {
    required InlineSpan Function() build,
    required Rect tipsRect,
    required EdgeInsets padding,
  }) {
    lastTips = build();
    return super.paintTipsText(canvas, key, build: build, tipsRect: tipsRect, padding: padding);
  }
}

/// 实心柱的线宽(每根一项)与空心柱的矩形宽(每根一项). DIF/DEA 折线不计入.
///
/// 实心柱按涨跌各一组线段批次, 一段两个点; 空心柱按涨跌各一条 Path, 每根一个闭合轮廓.
({List<double> solidWidths, List<double> hollowWidths}) _bars(RecordingCanvas canvas) {
  final solidWidths = [
    for (final batch in canvas.rawPoints)
      if (batch.mode == ui.PointMode.lines) ...List.filled(batch.count ~/ 2, batch.strokeWidth),
  ];
  final hollowWidths = [
    for (final p in canvas.paths)
      if (p.color == _longHollow.toARGB32() || p.color == _shortHollow.toARGB32())
        for (final contour in p.path.computeMetrics()) contour.extractPath(0, contour.length).getBounds().width,
  ];
  return (solidWidths: solidWidths, hollowWidths: hollowWidths);
}

void paintTests() {
  const len = 60;
  // Paint 的线宽与 Path 的坐标是 float32, 坐标在 500 附近时宽度的误差约 1e-5.
  const eps = 1e-3;

  /// 画 [len] 根随机游走, 返回画布记录和按数据算出的空心柱数量(本根 MACD 大于前一根).
  ({({List<double> solidWidths, List<double> hollowWidths}) canvas, int hollowCount}) paintBars(
    MACDIndicator indicator,
  ) {
    final data = buildKlineDataFromOhlcv(randomWalkForward(len));
    computeIndicator(indicator, data);
    data.start = 0;
    data.end = data.length;

    final paintObject = _FixedGeometryPaintObject();
    paintObject.mount(indicator, MutablePaintContext(data));
    final canvas = RecordingCanvas();
    paintObject.paint(canvas, const Size(800, 200), start: paintObject.paintStart, end: paintObject.paintEnd);

    int hollowCount = 0;
    for (int i = 1; i < len; i++) {
      final cur = data.list[i].get<MacdResult>(0)!.macd;
      final prev = data.list[i - 1].get<MacdResult>(0)!.macd;
      if (indicator.hollowWhenRising && cur > prev) hollowCount++;
    }
    return (canvas: _bars(canvas), hollowCount: hollowCount);
  }

  test('macd_left_to_right: 窗口 [20, 40) 的柱与 DIF/DEA 从左到右覆盖 [19, 41)', () {
    final indicator = MACDIndicator();
    final data = buildKlineDataFromOhlcv(randomWalkForward(len));
    computeIndicator(indicator, data);
    data.start = 20;
    data.end = 40;
    final paintObject = _FixedGeometryPaintObject()..mount(indicator, MutablePaintContext(data));
    final canvas = RecordingCanvas();
    paintObject.paint(canvas, const Size(800, 200), start: paintObject.paintStart, end: paintObject.paintEnd);

    // 与 _FixedGeometryPaintObject 同口径: 最新根中心 496, 蜡烛宽 8。
    double dx(int i) => 496 - (len - 1 - i) * 8.0;
    final indices = [for (var i = 19; i <= 40; i++) i];
    bool isHollow(int color) => color == _longHollow.toARGB32() || color == _shortHollow.toARGB32();

    final barDxs = [
      for (final batch in canvas.rawPoints)
        if (batch.mode == ui.PointMode.lines)
          for (var k = 0; k < batch.points.length; k += 4) batch.points[k],
      for (final p in canvas.paths)
        if (isHollow(p.color))
          for (final contour in p.path.computeMetrics()) contour.extractPath(0, contour.length).getBounds().center.dx,
    ]..sort();
    expect(barDxs, hasLength(indices.length));
    for (final (k, i) in indices.indexed) {
      expect(barDxs[k], closeTo(dx(i), eps), reason: '第 $k 根柱应在 i=$i');
    }

    final lines = [
      for (final p in canvas.paths)
        if (!isHollow(p.color)) p.path.computeMetrics().single,
    ];
    final fields = <double Function(MacdResult)>[(r) => r.dif.toDouble(), (r) => r.dea.toDouble()];
    expect(lines, hasLength(fields.length));
    for (final (n, line) in lines.indexed) {
      for (final (offset, i) in [(0.0, indices.first), (line.length, indices.last)]) {
        final position = line.getTangentForOffset(offset)!.position;
        final value = fields[n](data.list[i].get<MacdResult>(0)!);
        expect(position.dx, closeTo(dx(i), eps), reason: 'line $n i=$i');
        expect(position.dy, closeTo(100 - value * 10, eps), reason: 'line $n i=$i');
      }
    }
  });

  group('MACD 柱宽绘制', () {
    test('macd_bar_width_default_follows_candle: 默认比率 1, 实心柱线宽 = 蜡烛宽, 空心矩形宽 = 蜡烛宽 - 间距', () {
      final r = paintBars(MACDIndicator());
      expect(r.hollowCount, greaterThan(5), reason: '随机游走里应有不少上升柱, 否则空心分支没被覆盖');
      expect(r.canvas.hollowWidths.length, r.hollowCount);
      expect(r.canvas.solidWidths.length, len - r.hollowCount);
      expect(r.canvas.solidWidths, everyElement(closeTo(_candleWidth, eps)));
      expect(r.canvas.hollowWidths, everyElement(closeTo(_candleWidth - _candleSpacing, eps)));
    });

    test('macd_bar_width_ratio_scales_and_clamps: 比率同时缩放实心与空心, 夹在 0.2 ~ 1, 柱子不会超出蜡烛', () {
      for (final (ratio, effective) in const [
        (1.0, 1.0),
        (0.5, 0.5),
        (0.2, 0.2),
        (3.0, 1.0), // 超过 1 按 1 画, 不超出蜡烛
        (0.0, 0.2), // 低于 0.2 按 0.2 画, 不会细到消失
        (-1.0, 0.2),
      ]) {
        final r = paintBars(MACDIndicator(barWidthRatio: ratio));
        expect(r.canvas.hollowWidths.length, r.hollowCount, reason: 'ratio=$ratio');
        expect(r.canvas.solidWidths, everyElement(closeTo(_candleWidth * effective, eps)), reason: 'ratio=$ratio 实心');
        expect(
          r.canvas.hollowWidths,
          everyElement(closeTo((_candleWidth - _candleSpacing) * effective, eps)),
          reason: 'ratio=$ratio 空心',
        );
      }
    });

    test('macd_hollow_border_follows_line_width: 空心柱描边线宽取 lineWidth, 不随柱宽比率变化', () {
      final data = buildKlineDataFromOhlcv(randomWalkForward(len));
      final indicator = MACDIndicator(lineWidth: 1.5, barWidthRatio: 0.5);
      computeIndicator(indicator, data);
      data.start = 0;
      data.end = data.length;
      final paintObject = _FixedGeometryPaintObject()..mount(indicator, MutablePaintContext(data));
      final canvas = RecordingCanvas();
      paintObject.paint(canvas, const Size(800, 200), start: paintObject.paintStart, end: paintObject.paintEnd);

      final hollow = canvas.paths.where(
        (p) => p.color == _longHollow.toARGB32() || p.color == _shortHollow.toARGB32(),
      );
      expect(hollow, isNotEmpty, reason: '前置: 随机游走里有上升柱');
      expect(hollow.map((p) => p.strokeWidth), everyElement(1.5));
    });

    test('macd_bar_width_all_solid_when_not_hollow: hollowWhenRising 为 false 时全部实心, 宽度仍按比率', () {
      final r = paintBars(MACDIndicator(hollowWhenRising: false, barWidthRatio: 0.5));
      expect(r.canvas.hollowWidths, isEmpty);
      expect(r.canvas.solidWidths.length, len);
      expect(r.canvas.solidWidths, everyElement(closeTo(_candleWidth * 0.5, eps)));
    });

    test('macd_bars_batched_per_color: 实心柱按涨跌各一次 drawRawPoints, 空心柱按涨跌各一次 drawPath', () {
      final data = buildKlineDataFromOhlcv(randomWalkForward(len));
      final indicator = MACDIndicator();
      computeIndicator(indicator, data);
      data.start = 0;
      data.end = data.length;
      final paintObject = _FixedGeometryPaintObject()..mount(indicator, MutablePaintContext(data));
      final canvas = RecordingCanvas();
      paintObject.paint(
        canvas,
        const Size(800, 200),
        start: paintObject.paintStart,
        end: paintObject.paintEnd,
      );

      expect(canvas.rawPoints.length, lessThanOrEqualTo(2));
      expect(canvas.rawPoints.map((b) => b.color).toSet().length, canvas.rawPoints.length, reason: '同色只 flush 一次');
      final hollowPaths = canvas.paths.where(
        (p) => p.color == _longHollow.toARGB32() || p.color == _shortHollow.toARGB32(),
      );
      expect(hollowPaths.length, lessThanOrEqualTo(2));
      // 再画一帧: 复用的缓冲与 Path 已清空, 指令与柱数不累积.
      final first = _bars(canvas);
      final again = RecordingCanvas();
      paintObject.paint(again, const Size(800, 200), start: paintObject.paintStart, end: paintObject.paintEnd);
      final second = _bars(again);
      expect(second.solidWidths.length, first.solidWidths.length);
      expect(second.hollowWidths.length, first.hollowWidths.length);
      // DIF / DEA 两条线: 复用的点列表每帧清空, 第二帧的线与第一帧重合.
      // 比路径长度而非 bounds: 未清空时第二帧会把同样的点再连一遍, bounds 不变但长度翻倍.
      List<double> lines(RecordingCanvas c) => [
        for (final p in c.paths)
          if (p.color != _longHollow.toARGB32() && p.color != _shortHollow.toARGB32())
            p.path.computeMetrics().fold(0.0, (sum, m) => sum + m.length),
      ];
      expect(lines(canvas).length, 2);
      expect(lines(again), lines(canvas));
    });
  });

  group('MACD tips', () {
    const wide = Rect.fromLTWH(0, 0, 800, 100);

    ({MACDPaintObject paintObject, MutablePaintContext context, KlineData data}) mountTips({int precision = 2}) {
      final data = buildKlineDataFromOhlcv(randomWalkForward(len), precision: precision);
      final indicator = MACDIndicator();
      computeIndicator(indicator, data);
      final context = MutablePaintContext(data);
      final paintObject = MACDPaintObject()..mount(indicator, context);
      return (paintObject: paintObject, context: context, data: data);
    }

    test('macd_tips_cached_until_input_changes: 同一数值、精度与主题只排版一次, 任一变化各重排一次', () {
      final m = mountTips();
      final canvas = RecordingCanvas();
      void paint(FlexiCandleModel model) => m.paintObject.paintTips(canvas, model: model, tipsRect: wide);

      expect(layoutMisses(() => paint(m.data.list[0])), 1);
      expect(layoutMisses(() => paint(m.data.list[0])), 0, reason: '内容不变应命中');
      expect(canvas.paragraphCount, 2, reason: '命中仍要画');

      expect(layoutMisses(() => paint(m.data.list[1])), 1, reason: '换一根蜡烛, 数值变化');
      expect(layoutMisses(() => paint(m.data.list[1])), 0);

      // 同样的数据换一个 KlineData 实例: key 按值比较, 不应重排.
      final same = mountTips();
      m.context.klineData = same.data;
      expect(layoutMisses(() => paint(same.data.list[1])), 0);

      // spec 切换使精度变化: PaintObject 不重建也不 reset, 精度须在 key 里.
      final wider = mountTips(precision: 4);
      m.context.klineData = wider.data;
      expect(layoutMisses(() => paint(wider.data.list[1])), 1, reason: '精度变化');

      // 主题切换不 reset 资源, 文本用到的主题色须在 key 里.
      m.context.theme.textColor = const Color(0xFF0000AA);
      expect(layoutMisses(() => paint(wider.data.list[1])), 1, reason: 'theme.textColor 变化');
      m.context.theme.ticksTextColor = const Color(0xFF0000BB);
      expect(layoutMisses(() => paint(wider.data.list[1])), 1, reason: 'theme.ticksTextColor 变化');

      // 声明更新时框架先 resetResources 再回调 didUpdateIndicator.
      // ignore: invalid_use_of_protected_member
      m.paintObject.resetResources();
      expect(layoutMisses(() => paint(wider.data.list[1])), 1, reason: 'reset 后重排');
    });

    test('macd_tips_text_pairs_values_in_order: 参数头后依次是 MACD、DIF、DEA, 各段数值与名称对应', () {
      final m = mountTips();
      final paintObject = _TipsCapturePaintObject()..mount(m.paintObject.indicator, m.context);
      final model = m.data.list[0];
      paintObject.paintTips(RecordingCanvas(), model: model, tipsRect: wide);

      final r = model.get<MacdResult>(0)!;
      String seg(String label, double v) => formatPrice(v.d, precision: 2, prefix: '$label:$nbsp', suffix: ' ');
      expect(
        paintObject.lastTips!.toPlainText(),
        'MACD(12,26,9)$nbsp${seg('MACD', r.macd)}${seg('DIF', r.dif)}${seg('DEA', r.dea)}',
      );
    });

    test('macd_tips_wrap_within_tips_rect: 超宽时在 tipsRect 宽度内换行, 返回尺寸含 padding', () {
      final m = mountTips();
      final model = m.data.list[0];
      final padding = m.paintObject.indicator.tipsPadding;
      final single = m.paintObject.paintTips(RecordingCanvas(), model: model, tipsRect: wide)!;
      final wrapped = m.paintObject.paintTips(
        RecordingCanvas(),
        model: model,
        tipsRect: Rect.fromLTWH(0, 0, 80 + padding.horizontal, 100),
      )!;

      expect(wrapped.height, greaterThan(single.height * 1.5), reason: '窄区域应换成多行, 而不是单行省略');
      expect(wrapped.width, lessThanOrEqualTo(80 + padding.horizontal));
      expect(single.width, greaterThan(padding.horizontal));
    });
  });
}

void main() {
  dataTests();
  paintTests();
}
