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

part of 'macd.dart';

class MacdResult {
  const MacdResult({
    required this.dif,
    required this.dea,
    required this.macd,
    required this.emaShort,
    required this.emaLong,
  });
  final double emaShort;
  final double emaLong;
  final double dif;
  final double dea;
  final double macd;
  MinMax get minmax => MinMax.getMinMaxByList([dif, dea, macd])!;
}

/// MACD 指标计算器(通达信 / TradingView 的首值种子口径)。
///
/// 快慢两条 EMA 都以第一根收盘价起步，`DEA` 的首值等于 `DIF` 的首值(恒为 0)，所以从最旧一根起每根都有值，
/// 只要有 1 根数据就能出值；柱 `MACD = (DIF − DEA) × 2`(国内口径)。
///
/// 递推状态 `(emaShort, emaLong, dea)` 存在每根的 [MacdResult] 里: 增量时读脏区前一根接续,
/// 读不到时从最旧一根重算, 两条路径运算顺序相同, 结果逐位一致。
final class MacdCalculator extends IndicatorCalculator<MACDIndicator> {
  MacdCalculator(super.indicator, super.dataIndex);

  @override
  void compute(KlineData data, Range range, {bool reset = false}) {
    if (reset) {
      for (final model in data.list) {
        model.clean(dataIndex);
      }
    }
    final param = indicator.calcParam;
    final len = data.length;
    if (!param.isValid(len)) return;

    final prev = !reset && range.start > 0 ? data[range.start - 1].get<MacdResult>(dataIndex) : null;
    double emaS, emaL, dif, dea;
    int from;
    if (prev != null) {
      emaS = prev.emaShort;
      emaL = prev.emaLong;
      dea = prev.dea;
      from = range.start;
    } else {
      // 最旧一根作首值种子.
      emaS = data[0].close;
      emaL = emaS;
      // DIF₀ = DEA₀ = 0。
      dif = emaS - emaL;
      dea = dif;
      data[0].set(
        dataIndex,
        MacdResult(
          dif: dif,
          dea: dea,
          macd: (dif - dea) * 2,
          emaShort: emaS,
          emaLong: emaL,
        ),
      );
      from = 1;
    }

    final sPre = param.s - 1, sNext = param.s + 1;
    final lPre = param.l - 1, lNext = param.l + 1;
    final mPre = param.m - 1, mNext = param.m + 1;
    for (int i = from; i < len; i++) {
      final model = data[i];
      final close2 = model.close * 2;
      emaS = (close2 + emaS * sPre) / sNext;
      emaL = (close2 + emaL * lPre) / lNext;
      dif = emaS - emaL;
      dea = (dif * 2 + dea * mPre) / mNext;
      model.set(
        dataIndex,
        MacdResult(
          dif: dif,
          dea: dea,
          macd: (dif - dea) * 2,
          emaShort: emaS,
          emaLong: emaL,
        ),
      );
    }
  }
}
