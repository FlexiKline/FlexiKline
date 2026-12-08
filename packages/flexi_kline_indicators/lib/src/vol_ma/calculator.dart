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

part of 'vol_ma.dart';

/// VolMA 指标计算器。
final class VolMaCalculator extends IndicatorCalculator<VolMaIndicator> {
  VolMaCalculator(super.indicator, super.dataIndex);

  @override
  void compute(KlineData data, Range range, {bool reset = false}) {
    final calcParam = indicator.calcParam;
    if (data.isEmpty || calcParam.isEmpty) return;
    if (reset) {
      range = data.computableRange;
      for (int i = range.start; i < range.end; i++) {
        data.list[i].clean(dataIndex);
      }
    }
    final paramLen = calcParam.length;
    for (int i = 0; i < paramLen; i++) {
      final param = calcParam[i];
      // 周期非正的线不写值, tips 显示 `--`; 否则 sum / period 会除以 0.
      if (param.period <= 0) continue;
      _calculateVolMa(
        data,
        param.period,
        paramIndex: i,
        paramLen: paramLen,
        start: range.start,
      );
    }
  }

  /// 计算 [period] 周期成交量 MA，自 [start] 写到末尾；首个有值下标为 `period - 1`。
  void _calculateVolMa(
    KlineData data,
    int period, {
    required int paramIndex,
    required int paramLen,
    required int start,
  }) {
    final len = data.list.length;
    final from = math.max(start, period - 1);
    if (from >= len) return;

    double sum = data.list[from - period + 1].vol;
    for (int i = from - period + 2; i <= from; i++) {
      sum += data.list[i].vol;
    }
    data.list[from].getOrInitList<double>(dataIndex, paramLen)[paramIndex] = sum / period;

    for (int i = from + 1; i < len; i++) {
      sum = sum + data.list[i].vol - data.list[i - period].vol;
      data.list[i].getOrInitList<double>(dataIndex, paramLen)[paramIndex] = sum / period;
    }
  }
}
