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
import 'package:flexi_kline_indicators/src/common/period_param.dart';
import 'package:flexi_kline_indicators/src/ma/ma.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/indicator_test_context.dart';
import '../support/line_paint_cases.dart';
import '../support/paint_subjects.dart';
import '../support/reference_forward.dart';

/// MA 移动平均线：库内数据测试。
///
/// 采用可解析推导的期望值（常数序列 / 等差序列的窗口均值可手算），不使用编造 golden。
/// 数据按时间升序：list[0] 最旧；窗口 [i-n+1, i] 从第 i 根向更旧方向取 n 根。

MAIndicator _maIndicator(List<int> counts) {
  return MAIndicator(
    calcParam: [
      for (final c in counts) PeriodParam(period: c, color: const Color(0xFF03A9F4)),
    ],
    tipsPadding: EdgeInsets.zero,
    lineWidth: 1.0,
    tipsStyle: const TextStyle(fontSize: 12),
  );
}

void dataTests() {
  group('MA 正常计算', () {
    test('ma_arithmetic_window_mean: 等差收盘价窗口均值可手算', () {
      // closes(旧→新) = [1,2,3,4,5,6], period=3
      // MA[2]=(1+2+3)/3=2, MA[3]=(2+3+4)/3=3, MA[4]=(3+4+5)/3=4, MA[5]=(4+5+6)/3=5
      // 首个有值下标为 period-1=2, 故 i=0/1 无值
      final klineData = buildKlineDataFromCloses([1, 2, 3, 4, 5, 6]);
      computeIndicator(_maIndicator([3]), klineData);

      double? ma(int i) => klineData.list[i].getList<double>(0)?.getItem(0)?.toDouble();

      expect(klineData.list[0].getList<double>(0)?.getItem(0), isNull);
      expect(klineData.list[1].getList<double>(0)?.getItem(0), isNull);
      expect(ma(2), closeTo(2.0, 1e-6));
      expect(ma(3), closeTo(3.0, 1e-6));
      expect(ma(4), closeTo(4.0, 1e-6));
      expect(ma(5), closeTo(5.0, 1e-6));
    });

    test('ma_constant_series: 常数序列 MA 恒等于该常数', () {
      // 全部 close=10, period=5, len=8 → MA 定义在 i=4..7(首个有值下标 period-1=4), 全为 10
      final klineData = buildKlineDataFromCloses(List.filled(8, 10.0));
      computeIndicator(_maIndicator([5]), klineData);

      for (int i = 4; i < 8; i++) {
        final ma = klineData.list[i].getList<double>(0)?.getItem(0)?.toDouble();
        expect(ma, closeTo(10.0, 1e-6), reason: 'index $i');
      }
    });
  });

  group('MA 边界', () {
    test('ma_insufficient_data_no_output: 少于 N 根不产出', () {
      // period=5, 仅 4 根 → 全部为 null
      final klineData = buildKlineDataFromCloses([1, 2, 3, 4]);
      computeIndicator(_maIndicator([5]), klineData);

      for (int i = 0; i < klineData.list.length; i++) {
        expect(klineData.list[i].getList<double>(0)?.getItem(0), isNull, reason: 'index $i');
      }
    });

    test('ma_exactly_n_candles: 恰好 N 根时最新一根有值', () {
      // period=5, 恰好 5 根常数 10 → 仅最新一根 list[4] 有值(=10), 其余 null
      final klineData = buildKlineDataFromCloses(List.filled(5, 10.0));
      computeIndicator(_maIndicator([5]), klineData);

      expect(klineData.list[4].getList<double>(0)?.getItem(0)?.toDouble(), closeTo(10.0, 1e-6));
      for (int i = 0; i < 4; i++) {
        expect(klineData.list[i].getList<double>(0)?.getItem(0), isNull, reason: 'index $i');
      }
    });
  });

  group('MA 多参数', () {
    test('ma_multi_param_slots: 多 calcParam 时各槽位都产出', () {
      // closes(旧→新)=[1,2,3,4,5,6], period=[2,3]
      // 槽0(period2): MA2[5]=(5+6)/2=5.5
      // 槽1(period3): MA3[5]=(4+5+6)/3=5
      final klineData = buildKlineDataFromCloses([1, 2, 3, 4, 5, 6]);
      computeIndicator(_maIndicator([2, 3]), klineData);

      final list0 = klineData.list[5].getList<double>(0);
      expect(list0, isNotNull);
      expect(list0!.getItem(0)?.toDouble(), closeTo(5.5, 1e-6));
      expect(list0.getItem(1)?.toDouble(), closeTo(5.0, 1e-6));
    });
  });

  group('Calculator 架构契约', () {
    test('calculator_writes_only_requested_data_index: 只写指定 slot', () {
      final klineData = buildKlineDataFromCloses([1, 2, 3, 4, 5, 6], slotCount: 2);

      computeIndicator(_maIndicator([3]), klineData, dataIndex: 1);

      expect(klineData[5].getList<double>(0), isNull);
      expect(klineData[5].getList<double>(1)?.getItem(0)?.toDouble(), closeTo(5, 1e-6));
    });

    test('calculator_reset_clears_previous_parameter_shape: reset 清除旧参数结果', () {
      final klineData = buildKlineDataFromCloses([1, 2, 3, 4, 5, 6]);
      computeIndicator(_maIndicator([2, 3]), klineData);
      expect(klineData[5].getList<double>(0)?.getItem(1), isNotNull);

      computeIndicator(_maIndicator([2]), klineData, reset: true);

      expect(klineData[5].getList<double>(0)?.getItem(0)?.toDouble(), closeTo(5.5, 1e-6));
      expect(klineData[5].getList<double>(0)?.getItem(1), isNull);
    });
  });

  group('MA 非法周期与默认样式', () {
    test('ma_nonpositive_period_skipped: 周期为 0 / 负数的线不写值，其余线照常', () {
      // period=0 的线直接跳过: 否则 sum / 0 得到 Infinity.
      // closes(旧→新) = [1,2,3,4,5,6], MA3 在 i=2..5 为 2 / 3 / 4 / 5.
      final klineData = buildKlineDataFromCloses([1, 2, 3, 4, 5, 6]);
      computeIndicator(_maIndicator([0, -1, 3]), klineData);

      double? ma(int i, int slot) => klineData.list[i].getList<double>(0)?.getItem(slot)?.toDouble();

      for (int i = 0; i < klineData.list.length; i++) {
        expect(ma(i, 0), isNull, reason: 'i=$i period=0 不写值');
        expect(ma(i, 1), isNull, reason: 'i=$i period=-1 不写值');
      }
      expect(ma(0, 2), isNull);
      expect(ma(1, 2), isNull);
      expect(ma(2, 2), closeTo(2.0, 1e-6));
      expect(ma(3, 2), closeTo(3.0, 1e-6));
      expect(ma(4, 2), closeTo(4.0, 1e-6));
      expect(ma(5, 2), closeTo(5.0, 1e-6));
    });

    test('ma_default_colors: 默认 5/10/30/60 的色轮 DD93E2 / FCA744 / 6951FF / F15866', () {
      final params = MAIndicator().calcParam;
      expect([for (final p in params) p.period], [5, 10, 30, 60]);
      expect(
        [for (final p in params) p.color],
        const [Color(0xFFDD93E2), Color(0xFFFCA744), Color(0xFF6951FF), Color(0xFFF15866)],
      );
    });
  });

  group('MA 与正序参考实现差分', () {
    test('ma_matches_reference: 120 根随机游走, MA(5/10/30/60) 与 refSma 逐根一致', () {
      const counts = [5, 10, 30, 60];
      final forward = randomWalkForward(120);
      final data = buildKlineDataFromOhlcv(forward);
      computeIndicator(_maIndicator(counts), data);

      for (final (slot, n) in counts.indexed) {
        expectSeriesClose(
          [for (final m in data.list) m.getList<double>(0)?[slot]?.toDouble()],
          refSma([for (final b in forward) b.c], n: n),
          tag: 'MA$n',
        );
      }
    });
  });
}

void paintTests() {
  runLinePaintCase(
    LineCase(
      'MA',
      MAIndicator(),
      MASubject.new,
      (p, c) => (p as MASubject).paint(c, Size.zero, start: p.paintStart, end: p.paintEnd),
      4,
      restyle: (i, c) => (i as MAIndicator).copyWith(calcParam: recolorFirst(i.calcParam, c)),
      fields: listFields,
      variants: listVariants(4),
    ),
  );
}

void main() {
  dataTests();
  paintTests();
}
