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

part of 'ma.dart';

/// MA 计算器：负责将计算结果写入传入的 [KlineData]。
///
/// 不依赖 PaintObject / Canvas，可脱离绘制系统单测，也支持对非当前 [KlineData] 预计算。
final class MaCalculator extends IndicatorCalculator<MAIndicator> {
  MaCalculator(super.indicator, super.dataIndex);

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
      // 周期非正的线不写值, tips 显示 `--`; 否则 sum / period 会除以 0.
      if (calcParam[i].period <= 0) continue;
      _calculateMa(
        data,
        calcParam[i].period,
        paramIndex: i,
        paramLen: paramLen,
        start: range.start,
      );
    }
  }

  /// 计算 [period] 周期 MA，自 [start] 写到末尾；首个有值下标为 `period - 1`。
  void _calculateMa(
    KlineData data,
    int period, {
    required int paramIndex,
    required int paramLen,
    required int start,
  }) {
    final len = data.length;
    final from = math.max(start, period - 1);
    if (from >= len) return;

    double sum = data[from - period + 1].close;
    for (int i = from - period + 2; i <= from; i++) {
      sum += data[i].close;
    }
    data[from].getOrInitList<double>(dataIndex, paramLen)[paramIndex] = sum / period;

    for (int i = from + 1; i < len; i++) {
      sum = sum + data[i].close - data[i - period].close;
      data[i].getOrInitList<double>(dataIndex, paramLen)[paramIndex] = sum / period;
    }
  }
}
