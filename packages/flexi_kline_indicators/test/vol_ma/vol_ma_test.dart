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

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/src/common/period_param.dart';
import 'package:flexi_kline_indicators/src/vol_ma/vol_ma.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/bar_paint_cases.dart';
import '../support/indicator_test_context.dart';
import '../support/recording_canvas.dart';
import '../support/reference_forward.dart';

/// VOL_MA 成交量移动平均线：库内数据测试。
///
/// 与 MA 同构，唯一区别是计算对象为成交量 vol。期望值用常数/等差成交量手算。
/// 价格统一取 1.0（O=H=L=C），仅让成交量参与计算。

VolMaIndicator _volMaIndicator(List<int> counts) {
  return VolMaIndicator(
    calcParam: [
      for (final c in counts) PeriodParam(period: c, color: const Color(0xFFFF9800)),
    ],
    tipsPadding: EdgeInsets.zero,
    lineWidth: 1.0,
    tipsStyle: const TextStyle(fontSize: 12),
  );
}

/// 用给定成交量列表(旧→新)构造 KlineData，价格恒为 1.0。
KlineData _buildFromVolumes(List<double> volumesOldToNew) {
  return buildKlineDataFromOhlcv([
    for (final v in volumesOldToNew) (o: 1.0, h: 1.0, l: 1.0, c: 1.0, v: v),
  ]);
}

void dataTests() {
  group('VOL_MA 正常计算', () {
    test('volma_arithmetic_window_mean: 等差成交量窗口均值可手算', () {
      // vol(旧→新)=[1,2,3,4,5,6], period=3
      // VOLMA[2]=(1+2+3)/3=2, [3]=3, [4]=4, [5]=5; i=0/1 无值(首个有值下标 period-1=2)
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      computeIndicator(_volMaIndicator([3]), klineData);

      double? vm(int i) => klineData.list[i].getList<double>(0)?.getItem(0)?.toDouble();

      expect(klineData.list[0].getList<double>(0)?.getItem(0), isNull);
      expect(klineData.list[1].getList<double>(0)?.getItem(0), isNull);
      expect(vm(2), closeTo(2.0, 1e-6));
      expect(vm(3), closeTo(3.0, 1e-6));
      expect(vm(4), closeTo(4.0, 1e-6));
      expect(vm(5), closeTo(5.0, 1e-6));
    });

    test('volma_constant_series: 常数成交量 VOLMA 恒等于该常数', () {
      // 全部 vol=100, period=5, len=8 → VOLMA 定义在 i=4..7, 全为 100
      final klineData = _buildFromVolumes(List.filled(8, 100.0));
      computeIndicator(_volMaIndicator([5]), klineData);

      for (int i = 4; i < 8; i++) {
        final vm = klineData.list[i].getList<double>(0)?.getItem(0)?.toDouble();
        expect(vm, closeTo(100.0, 1e-6), reason: 'index $i');
      }
    });
  });

  group('VOL_MA 边界', () {
    test('volma_insufficient_data_no_output: 少于 N 根不产出', () {
      final klineData = _buildFromVolumes([1, 2, 3, 4]); // period=5, 仅 4 根
      computeIndicator(_volMaIndicator([5]), klineData);

      for (int i = 0; i < klineData.list.length; i++) {
        expect(klineData.list[i].getList<double>(0)?.getItem(0), isNull, reason: 'index $i');
      }
    });

    test('volma_exactly_n_candles: 恰好 N 根时最新一根有值', () {
      final klineData = _buildFromVolumes(List.filled(5, 100.0)); // period=5
      computeIndicator(_volMaIndicator([5]), klineData);

      expect(klineData.list[4].getList<double>(0)?.getItem(0)?.toDouble(), closeTo(100.0, 1e-6));
      for (int i = 0; i < 4; i++) {
        expect(klineData.list[i].getList<double>(0)?.getItem(0), isNull, reason: 'index $i');
      }
    });
  });

  group('VOL_MA 多参数', () {
    test('volma_multi_param_slots: 多 calcParam 时各槽位都产出', () {
      // vol(旧→新)=[1,2,3,4,5,6], period=[2,3], 看最新一根
      // 槽0(period2): (5+6)/2=5.5; 槽1(period3): (4+5+6)/3=5
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      computeIndicator(_volMaIndicator([2, 3]), klineData);

      final list0 = klineData.list[5].getList<double>(0);
      expect(list0, isNotNull);
      expect(list0!.getItem(0)?.toDouble(), closeTo(5.5, 1e-6));
      expect(list0.getItem(1)?.toDouble(), closeTo(5.0, 1e-6));
    });
  });

  group('VOL_MA 非法周期与默认样式', () {
    test('vol_ma_nonpositive_period_skipped: 周期为 0 / 负数的线不写值，其余线照常', () {
      // period=0 的线直接跳过: 否则 sum / 0 得到 Infinity.
      // vol(旧→新)=[1,2,3,4,5,6], VOLMA3 在 i=2..5 为 2 / 3 / 4 / 5.
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      computeIndicator(_volMaIndicator([0, -1, 3]), klineData);

      double? vm(int i, int slot) => klineData.list[i].getList<double>(0)?.getItem(slot)?.toDouble();

      for (int i = 0; i < klineData.list.length; i++) {
        expect(vm(i, 0), isNull, reason: 'i=$i period=0 不写值');
        expect(vm(i, 1), isNull, reason: 'i=$i period=-1 不写值');
      }
      expect(vm(0, 2), isNull);
      expect(vm(1, 2), isNull);
      expect(vm(2, 2), closeTo(2.0, 1e-6));
      expect(vm(3, 2), closeTo(3.0, 1e-6));
      expect(vm(4, 2), closeTo(4.0, 1e-6));
      expect(vm(5, 2), closeTo(5.0, 1e-6));
    });

    test('vol_ma_default_style: 均线 E278E9 / 71B5F3，均线与量柱的不透明度都是 0.5', () {
      final indicator = VolMaIndicator();
      expect([for (final p in indicator.calcParam) p.period], [5, 10]);
      expect([for (final p in indicator.calcParam) p.color], const [Color(0xFFE278E9), Color(0xFF71B5F3)]);
      expect(indicator.lineOpacity, 0.5);
      expect(indicator.volOpacity, 0.5);
      expect(indicator.volColor, isNull);
      expect(indicator.volLabel, 'Vol:$nbsp');
      expect(indicator.precision, 4);
    });

    test('vol_ma_line_opacity_json_roundtrip: lineOpacity 往返不丢；旧配置没有该字段时读成默认 0.5', () {
      final restored = VolMaIndicator.fromJson(VolMaIndicator(lineOpacity: 1, volOpacity: 0.3).toJson());
      expect(restored.lineOpacity, 1);
      expect(restored.volOpacity, 0.3);

      // 生成的 fromJson 对缺失字段取构造默认值, 不是兼容读取代码.
      final json = Map<String, dynamic>.of(VolMaIndicator().toJson())..remove('lineOpacity');
      expect(VolMaIndicator.fromJson(json).lineOpacity, 0.5);
    });
  });

  group('VOL_MA 刻度数字格式(截断, 默认 4 位)', () {
    test('vol_ma_ticks_truncate_default_4_digits: Y 轴与十字线刻度默认 4 位, 截断而不是四舍五入', () {
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      final indicator = _volMaIndicator([3]);
      expect(indicator.precision, 4);
      final paintObject = mountComputedPaintObject(indicator, klineData) as VolMaPaintObject;

      // Y 轴刻度(formatTicksValue)与十字线上的刻度标记(formatTicksValueOnCross)走同一套规则。
      for (final format in [paintObject.formatTicksValue, paintObject.formatTicksValueOnCross]) {
        String tick(num v) => format(v.toDouble(), precision: indicator.precision);

        // 1000 以上先精简成 K / M, 精简后的数仍保留 4 位小数(截断): 12345.678 / 1000 = 12.345678 -> 12.3456.
        expect(tick(12345.678), '12.3456K');
        expect(tick(1234567.89), '1.2345M');
        expect(tick(1000), '1K');
        // 1000 以下按 4 位截断并去尾零: 12.34567 -> 12.3456(四舍五入会是 12.3457), 0.12345678 -> 0.1234.
        expect(tick(12.34567), '12.3456');
        expect(tick(0.12345678), '0.1234');
        expect(tick(12.345), '12.345');
        expect(tick(999.99), '999.99');
      }
    });

    test('vol_ma_ticks_precision_override: 宿主下发的数量精度同样作用到刻度上', () {
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      final base = _volMaIndicator([3]);

      final two = base.copyWith(precision: 2);
      final twoObject = mountComputedPaintObject(two, klineData) as VolMaPaintObject;
      for (final format in [twoObject.formatTicksValue, twoObject.formatTicksValueOnCross]) {
        String tick(num v) => format(v.toDouble(), precision: two.precision);

        // 截断: 12.345 -> 12.34(四舍五入是 12.35), 12345.678 / 1000 = 12.345678 -> 12.34.
        expect(tick(12.345), '12.34');
        expect(tick(12345.678), '12.34K');
      }

      final six = base.copyWith(precision: 6);
      final sixObject = mountComputedPaintObject(six, klineData) as VolMaPaintObject;
      for (final format in [sixObject.formatTicksValue, sixObject.formatTicksValueOnCross]) {
        String tick(num v) => format(v.toDouble(), precision: six.precision);

        expect(tick(12345.678), '12.345678K');
        expect(tick(12.34567), '12.34567');
      }
    });

    test('vol_ma_ticks_zero_tick_keeps_0_00: 零刻度显示 0.00, 与精度无关', () {
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      final base = _volMaIndicator([3]);
      for (final indicator in [base, base.copyWith(precision: 2)]) {
        final paintObject = mountComputedPaintObject(indicator, klineData) as VolMaPaintObject;
        for (final format in [paintObject.formatTicksValue, paintObject.formatTicksValueOnCross]) {
          expect(format(0.0, precision: indicator.precision), '0.00');
        }
      }
    });

    test('vol_ma_ticks_absorb_pixel_noise: 刻度值由像素反推带浮点误差, 截断前先收口, 不少显示末位', () {
      final klineData = _buildFromVolumes([1, 2, 3, 4, 5, 6]);
      final indicator = _volMaIndicator([3]);
      final paintObject = mountComputedPaintObject(indicator, klineData) as VolMaPaintObject;

      for (final format in [paintObject.formatTicksValue, paintObject.formatTicksValueOnCross]) {
        String tick(num v) => format(v.toDouble(), precision: indicator.precision);

        // 底部刻度 = max - h / (h / diff), 与可见区最小成交量(2750 / 3091 / 45.34)差 1e-13 ~ 1e-10;
        // 不收口直接截断时分别显示 2.7499K / 3.0909K / 45.3399.
        expect(tick(2749.9999999998836), '2.75K');
        expect(tick(3090.999999999942), '3.091K');
        expect(tick(45.339999999967404), '45.34');
        // 刻度里的 999.9999999999999 只可能是 1000 的误差(不收口会显示 999.9999).
        expect(tick(999.9999999999999), '1K');
        // 大成交量也要正确收口.
        expect(tick(123456789012345), '123.4567T');
        expect(tick(950000000000000), '950T');
        // 零附近的误差收成 0, 仍显示 0.00(不是 `0` 或 `-0`).
        expect(tick(3e-12), '0.00');
        expect(tick(-3e-12), '0.00');
      }
    });

    test('vol_ma_precision_json_roundtrip: 默认 4, 宿主下发的数量精度往返不丢; 旧配置没有该字段时读成默认 4', () {
      expect(VolMaIndicator().precision, 4);
      expect(VolMaIndicator.fromJson(VolMaIndicator(precision: 2).toJson()).precision, 2);

      // 生成的 fromJson 对缺失字段取构造默认值, 不是兼容读取代码.
      final json = Map<String, dynamic>.of(VolMaIndicator().toJson())..remove('precision');
      expect(VolMaIndicator.fromJson(json).precision, 4);
    });

    test('vol_ma_precision_no_recompute: 只改 precision 只重绘, 不触发重算', () {
      // 宿主按交易对下发数量精度(copyWith(precision: q))时, 展示字段不进 calcParam.
      final base = VolMaIndicator();
      final changed = base.copyWith(precision: 2);
      expect(changed.shouldRecompute(base), isFalse);
      expect(base.shouldRecompute(changed), isFalse);
    });
  });

  group('VOL_MA 与正序参考实现差分', () {
    test('vol_ma_matches_reference: 120 根随机游走, VOL_MA(5/10) 与 refSma 逐根一致', () {
      const counts = [5, 10];
      final forward = randomWalkForward(120);
      final data = buildKlineDataFromOhlcv(forward);
      computeIndicator(_volMaIndicator(counts), data);

      for (final (slot, n) in counts.indexed) {
        expectSeriesClose(
          [for (final m in data.list) m.getList<double>(0)?[slot]?.toDouble()],
          refSma([for (final b in forward) b.v], n: n),
          tag: 'VOL_MA$n',
        );
      }
    });
  });
}

void paintTests() {
  KlineData buildData(ComputedIndicator? indicator) => barTestData(indicator);

  group('VOL_MA', () {
    final indicator = VolMaIndicator(height: 100);

    test('vol_ma_bars_batched_per_trend: 涨跌各一批, 零量柱退化为零高度线段', () {
      final data = buildData(indicator);
      final paintObject = VolMaBarSubject()..mount(indicator, MutablePaintContext(data));
      final canvas = RecordingCanvas();
      paintObject.paintVolumeChart(canvas, Size.zero, start: paintObject.paintStart, end: paintObject.paintEnd);
      final expected = expectedBars(data, (vol) => barBottom - vol / 10);
      expectBatches(canvas, expected, indicator.volOpacity.alpha);
      // 数据里有量为 0 的平盘柱, 确认零高度分支真的走到了。
      expect(data.list.any((m) => m.vol == 0), isTrue);

      final again = RecordingCanvas();
      paintObject.paintVolumeChart(again, Size.zero, start: paintObject.paintStart, end: paintObject.paintEnd);
      expectBatches(again, expected, indicator.volOpacity.alpha);
    });

    test('vol_ma_lines_one_path_per_period: 每个周期一次 drawPath, 颜色带 lineOpacity, 跨帧不累积', () {
      final paintObject = VolMaBarSubject()..mount(indicator, MutablePaintContext(buildData(indicator)));
      final canvas = RecordingCanvas();
      paintObject.paintVolMALine(canvas, Size.zero, start: paintObject.paintStart, end: paintObject.paintEnd);

      expect(canvas.paths.map((p) => p.color), [
        for (final p in indicator.calcParam) p.color.withAlpha(indicator.lineOpacity.alpha).toARGB32(),
      ]);

      double length(Path path) => path.computeMetrics().fold(0.0, (sum, m) => sum + m.length);
      final again = RecordingCanvas();
      paintObject.paintVolMALine(again, Size.zero, start: paintObject.paintStart, end: paintObject.paintEnd);
      expect(
        [for (final p in again.paths) length(p.path)],
        [for (final p in canvas.paths) length(p.path)],
        reason: '复用的点列表与 Path 每帧清空',
      );
    });

    test('vol_ma_tips_cached_until_input_changes: 成交量、各周期值或主题色变化才重排', () {
      final context = MutablePaintContext(buildData(indicator));
      final paintObject = VolMaBarSubject()..mount(indicator, context);
      final canvas = RecordingCanvas();
      const rect = Rect.fromLTWH(0, 0, 800, 100);
      void paint(FlexiCandleModel model) => paintObject.paintTips(canvas, model: model, tipsRect: rect);
      final list = context.klineData.list;
      // 最新两根: 各周期都已过暖机期.
      final latest = list.last, previous = list[list.length - 2];

      expect(layoutMisses(() => paint(latest)), 1);
      expect(layoutMisses(() => paint(latest)), 0, reason: '复用的 key List 内容相同应命中');
      expect(layoutMisses(() => paint(previous)), 1, reason: '数值变化');
      expect(layoutMisses(() => paint(latest)), 1, reason: '容量 1, 换回来要重排');

      // 只改一个周期的值, 其余输入不变。
      final model = latest;
      final original = model.getList<double>(context.dataIndex)!;
      for (int i = 0; i < indicator.calcParam.length; i++) {
        model.setList<double>(context.dataIndex, [
          for (final (j, v) in original.indexed) j == i ? (v!.toDouble() + 1).toDouble() : v,
        ]);
        expect(layoutMisses(() => paint(model)), 1, reason: 'MA 第 $i 项变化');
      }
      model.setList<double>(context.dataIndex, original);

      // 各周期值相同、只有成交量不同。
      final other = previous;
      other.setList<double>(context.dataIndex, [...original]);
      expect(layoutMisses(() => paint(model)), 1);
      expect(layoutMisses(() => paint(other)), 1, reason: '只有成交量变化');

      expect(layoutMisses(() => paint(model)), 1);
      context.theme.ticksTextColor = const Color(0xFF0000AA);
      expect(layoutMisses(() => paint(model)), 1, reason: '主题色变化');
      expect(layoutMisses(() => paint(model)), 0);
    });
  });
}

void main() {
  dataTests();
  paintTests();
}
