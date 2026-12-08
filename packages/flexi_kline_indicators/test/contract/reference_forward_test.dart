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

import 'package:flutter_test/flutter_test.dart';

import '../support/indicator_test_context.dart';
import '../support/reference_forward.dart';

/// 正序参考实现自测：先用独立手算值钉住参考实现，再拿它去做被测代码的差分。
///
/// MACD 的手算值用 Python fractions 精确计算；随机游走上的钉点是 Python 移植的运行值，只给到 6 位小数。
void main() {
  const eps = 1e-9;
  // 钉点只给到 6 位小数.
  const pinEps = 1e-6;

  group('refMacdTdx 手算', () {
    test('ref_macd_hand_s2l3m2: 首值种子，t=0 起出值', () {
      final r = refMacdTdx([10, 12, 11, 13], s: 2, l: 3, m: 2);
      const expectDif = [0.0, 1 / 3, 1 / 9, 10 / 27];
      const expectDea = [0.0, 2 / 9, 4 / 27, 8 / 27];
      const expectMacd = [0.0, 2 / 9, -2 / 27, 4 / 27];
      for (int t = 0; t < 4; t++) {
        expect(r.dif[t], closeTo(expectDif[t], eps), reason: 't$t dif');
        expect(r.dea[t], closeTo(expectDea[t], eps), reason: 't$t dea');
        expect(r.macd[t], closeTo(expectMacd[t], eps), reason: 't$t macd');
      }
    });

    test('ref_macd_invalid_param_all_null: l <= s 或没有数据时不出值', () {
      for (final r in [
        refMacdTdx([10, 12, 11], s: 3, l: 3, m: 2),
        refMacdTdx([10, 12, 11], s: 2, l: 3, m: 0),
        refMacdTdx([], s: 2, l: 3, m: 2),
      ]) {
        expect(r.dif.every((e) => e == null), isTrue);
        expect(r.dea.every((e) => e == null), isTrue);
        expect(r.macd.every((e) => e == null), isTrue);
      }
    });
  });

  group('refSma 手算', () {
    test('ref_sma_hand_n2: [1, 2, 4, 8] → [null, 1.5, 3, 6]; n <= 0 不出值', () {
      expect(refSma([1, 2, 4, 8], n: 2), [null, 1.5, 3, 6]);
      expect(refSma([1, 2], n: 0), [null, null]);
    });
  });

  group('随机游走钉点', () {
    final bars120 = randomWalkForward(120);
    final bars300 = randomWalkForward(300);
    List<double> closesOf(List<Ohlcv> bars) => [for (final b in bars) b.c];

    test('ref_macd_random_walk_pins: MACD(12,26,9)', () {
      final r120 = refMacdTdx(closesOf(bars120), s: 12, l: 26, m: 9);
      expect(r120.dif[0], 0);
      expect(r120.dea[0], 0);
      expect(r120.macd[0], 0);
      expect(r120.dif[1], closeTo(0.022641, pinEps));
      expect(r120.dea[1], closeTo(0.004528, pinEps));
      expect(r120.macd[1], closeTo(0.036225, pinEps));
      expect(r120.dif[119], closeTo(-1.139348, pinEps));
      expect(r120.dea[119], closeTo(-1.570970, pinEps));
      expect(r120.macd[119], closeTo(0.863244, pinEps));

      final r300 = refMacdTdx(closesOf(bars300), s: 12, l: 26, m: 9);
      expect(r300.dif[299], closeTo(-0.750754, pinEps));
      expect(r300.dea[299], closeTo(-0.436453, pinEps));
      expect(r300.macd[299], closeTo(-0.628602, pinEps));
    });
  });

  group('randomWalkForward', () {
    test('ref_random_walk_deterministic_and_flat_every_17: 同 seed 可复现且每 17 根平盘', () {
      final a = randomWalkForward(60), b = randomWalkForward(60);
      expect(a, equals(b));
      for (final t in [17, 34, 51]) {
        final bar = a[t];
        expect(bar.h, bar.l, reason: 't$t 平盘');
        expect(bar.c, a[t - 1].c, reason: 't$t 收盘等于前收');
      }
    });
  });
}
