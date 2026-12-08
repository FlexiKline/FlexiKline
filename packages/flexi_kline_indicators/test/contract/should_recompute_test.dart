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

@Tags(['contract'])
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// 指标重算判断：`shouldRecompute` 只在计算参数内容变化时返回 true。
///
/// 核心库默认对 calcParam 做 `!=`，List 只比较引用，内容相同的新列表（如每次 build 从 JSON 重建）
/// 也会触发整段重算。多周期指标在指标库内混入 [PeriodListRecompute]，
/// 只按有序 period 序列比较（颜色/label/线宽只影响绘制，不触发重算）；值对象参数走自身 `==`，这里一并防回归。
///
/// 每个指标断言：fromJson 往返后不重算；修改一个计算参数后重算。
void main() {
  /// (名称, 原指标, JSON 往返, 修改一个计算参数后的指标)
  final cases = <(String, ComputedIndicator, ComputedIndicator Function(ComputedIndicator), ComputedIndicator)>[
    (
      'MA',
      MAIndicator(),
      (x) => MAIndicator.fromJson(x.toJson()),
      MAIndicator(calcParam: const [PeriodParam(period: 7, color: Color(0xFFFFB74D))]),
    ),
    (
      'VolMA',
      VolMaIndicator(),
      (x) => VolMaIndicator.fromJson(x.toJson()),
      VolMaIndicator(calcParam: const [PeriodParam(period: 7, color: Color(0xFFFF9800))]),
    ),
    (
      'MACD',
      MACDIndicator(),
      (x) => MACDIndicator.fromJson(x.toJson()),
      MACDIndicator(calcParam: const MACDParam(s: 12, l: 26, m: 5)),
    ),
  ];

  group('shouldRecompute', () {
    for (final (name, original, roundTrip, changed) in cases) {
      test('${name}_json_roundtrip_no_recompute: 内容相同的新参数不重算', () {
        final restored = roundTrip(original);
        expect(identical(restored.calcParam, original.calcParam), isFalse, reason: '往返后应是新实例');
        expect(restored.shouldRecompute(original), isFalse);
      });

      test('${name}_param_changed_recompute: 计算参数变化后重算', () {
        expect(changed.shouldRecompute(original), isTrue);
        expect(original.shouldRecompute(changed), isTrue);
      });
    }
  });

  group('PeriodParam 列表比较', () {
    const base = [
      PeriodParam(period: 5, color: Color(0xFFFFB74D)),
      PeriodParam(period: 10, color: Color(0xFF03A9F4)),
    ];

    test('ma_list_copy_no_recompute: List.of 拷贝内容相同不重算', () {
      expect(MAIndicator(calcParam: List.of(base)).shouldRecompute(MAIndicator(calcParam: base)), isFalse);
    });

    test('ma_list_length_changed_recompute: 长度变化重算', () {
      expect(MAIndicator(calcParam: base.sublist(0, 1)).shouldRecompute(MAIndicator(calcParam: base)), isTrue);
    });

    test('ma_list_order_changed_recompute: 顺序变化重算(槽位与参数一一对应)', () {
      expect(
        MAIndicator(calcParam: base.reversed.toList()).shouldRecompute(MAIndicator(calcParam: base)),
        isTrue,
      );
    });

    test('ma_list_period_changed_recompute: 单个 period 变化重算', () {
      final changed = [base[0], base[1].copyWith(period: 20)];
      expect(MAIndicator(calcParam: changed).shouldRecompute(MAIndicator(calcParam: base)), isTrue);
    });

    test('ma_list_element_added_recompute: 追加元素重算', () {
      final added = [...base, const PeriodParam(period: 20, color: Color(0xFF000000))];
      expect(MAIndicator(calcParam: added).shouldRecompute(MAIndicator(calcParam: base)), isTrue);
      expect(MAIndicator(calcParam: base).shouldRecompute(MAIndicator(calcParam: added)), isTrue);
    });

    test('ma_list_duplicate_period_recompute: 重复 period 与去重后的列表不同, 长度不同需重算', () {
      final dup = [base[0], base[0].copyWith(color: const Color(0xFF000000))];
      expect(MAIndicator(calcParam: dup).shouldRecompute(MAIndicator(calcParam: [base[0]])), isTrue);
      // 同长度下 [5, 5] 与 [5, 10] 不同.
      expect(MAIndicator(calcParam: dup).shouldRecompute(MAIndicator(calcParam: base)), isTrue);
    });

    test('ma_list_empty_boundary: 空列表之间不重算, 空与非空互相重算', () {
      expect(MAIndicator(calcParam: const []).shouldRecompute(MAIndicator(calcParam: const [])), isFalse);
      expect(MAIndicator(calcParam: const []).shouldRecompute(MAIndicator(calcParam: base)), isTrue);
      expect(MAIndicator(calcParam: base).shouldRecompute(MAIndicator(calcParam: const [])), isTrue);
    });
  });

  /// color/label/lineWidth 只影响绘制, 不进入计算, 改动不应整段重算.
  group('PeriodParam 展示字段变化不重算', () {
    const base = [
      PeriodParam(period: 5, color: Color(0xFFFFB74D)),
      PeriodParam(period: 10, color: Color(0xFF03A9F4), label: 'B', lineWidth: 1),
    ];
    final restyled = [
      base[0].copyWith(color: const Color(0xFF000000), label: 'X', lineWidth: 3),
      base[1].copyWith(color: const Color(0xFFFFFFFF), label: null, lineWidth: null),
    ];

    final mixins = <(String, ComputedIndicator Function(List<PeriodParam>))>[
      ('MA', (p) => MAIndicator(calcParam: p)),
      ('VOL_MA', (p) => VolMaIndicator(calcParam: p)),
    ];

    for (final (name, make) in mixins) {
      test('${name}_style_only_changed_no_recompute: 只改颜色/label/线宽不重算', () {
        expect(make(restyled).shouldRecompute(make(base)), isFalse);
        expect(make(base).shouldRecompute(make(restyled)), isFalse);
      });

      test('${name}_style_and_period_changed_recompute: 样式与 period 同时变化仍重算', () {
        final both = [restyled[0], restyled[1].copyWith(period: 30)];
        expect(make(both).shouldRecompute(make(base)), isTrue);
      });

      test('${name}_style_changed_calcParam_not_equal: 新指标保留新样式, 只是不触发重算', () {
        final updated = make(restyled);
        expect(updated.calcParam, restyled, reason: '绘制读取的是新声明里的 calcParam, 不依赖旧计算器');
      });
    }
  });
}
