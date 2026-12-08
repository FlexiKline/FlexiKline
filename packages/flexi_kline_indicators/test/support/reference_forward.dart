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

/// 正序参考实现。
///
/// 参考实现按教科书写法逐根递推（t=0 最旧），与被测结果按同一下标逐根做差分，
/// 同时覆盖算法口径与暖机首值位置。
///
/// 口径来源：
/// - MACD（[refMacdTdx]）：通达信/TradingView 的首值种子，EMA 与 DEA 都以第一个值起步，t=0 起出值。
/// - MA / VOL_MA（[refSma]）：通达信公式，逐窗口从头求和。
///
/// 参考实现与被测代码由同一人编写，可能犯同样的错，所以每个指标另配独立手算用例。
library;

import 'package:flutter_test/flutter_test.dart';

import 'indicator_test_context.dart';

/// MACD 正序参考结果；首值种子从 t=0 起每根都有值，参数非法时全为 null。
typedef RefMacd = ({List<double?> dif, List<double?> dea, List<double?> macd});

/// MACD 正序参考实现（通达信 / TradingView 的首值种子）。
///
/// [closes] 为正序。`EMA(X,N)` 的首值取 X₀，`DEA₀ = DIF₀`（恒为 0），t=0 起每根都有值；
/// `MACD = (DIF − DEA) × 2`（国内口径）。参数非法（`s <= 0`、`l <= s`、`m <= 0`）或没有数据时全为 null。
RefMacd refMacdTdx(
  List<double> closes, {
  required int s,
  required int l,
  required int m,
}) {
  final len = closes.length;
  final dif = List<double?>.filled(len, null);
  final dea = List<double?>.filled(len, null);
  final macd = List<double?>.filled(len, null);
  if (len == 0 || s <= 0 || l <= s || m <= 0) return (dif: dif, dea: dea, macd: macd);

  double emaS = closes[0], emaL = closes[0], deaT = 0;
  dif[0] = 0;
  dea[0] = 0;
  macd[0] = 0;
  for (int t = 1; t < len; t++) {
    emaS = (2 * closes[t] + (s - 1) * emaS) / (s + 1);
    emaL = (2 * closes[t] + (l - 1) * emaL) / (l + 1);
    final difT = emaS - emaL;
    deaT = (2 * difT + (m - 1) * deaT) / (m + 1);
    dif[t] = difT;
    dea[t] = deaT;
    macd[t] = (difT - deaT) * 2;
  }
  return (dif: dif, dea: dea, macd: macd);
}

/// 简单移动平均：每个窗口 `[t-n+1, t]` 从头求和，不用滑动累加器。首值在 t=n−1；n<=0 时全为 null。
///
/// MA 用收盘价、VOL_MA 用成交量。
List<double?> refSma(List<double> src, {required int n}) => [
  for (var t = 0; t < src.length; t++)
    n <= 0 || t < n - 1 ? null : src.sublist(t - n + 1, t + 1).fold<double>(0, (a, b) => a + b) / n,
];

List<Ohlcv> randomWalkForward(int len, {int seed = 20241019, double start = 100}) {
  int state = seed;
  double next() {
    // Numerical Recipes LCG 参数，取 [0,1)。
    state = (state * 1664525 + 1013904223) & 0xFFFFFFFF;
    return state / 0x100000000;
  }

  final bars = <Ohlcv>[];
  double prevClose = start;
  for (int t = 0; t < len; t++) {
    if (t > 0 && t % 17 == 0) {
      bars.add((o: prevClose, h: prevClose, l: prevClose, c: prevClose, v: 0.0));
      continue;
    }
    final o = prevClose;
    final c = o * (1 + (next() - 0.5) * 0.04);
    final h = (o > c ? o : c) * (1 + next() * 0.01);
    final l = (o < c ? o : c) * (1 - next() * 0.01);
    bars.add((o: o, h: h, l: l, c: c, v: (next() * 1000).roundToDouble()));
    prevClose = c;
  }
  return bars;
}

/// 逐根比较被测序列与参考序列：参考为 null 处被测也必须为 null，其余按 [eps] 比较。
void expectSeriesClose(List<double?> actual, List<double?> expected, {double eps = 1e-9, String tag = ''}) {
  expect(actual.length, expected.length, reason: '$tag 长度');
  for (var i = 0; i < expected.length; i++) {
    final e = expected[i];
    expect(actual[i], e == null ? isNull : closeTo(e, eps), reason: '$tag i=$i');
  }
}
