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
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const red = Color(0xFFFF0000);
  const blue = Color(0xFF0000FF);

  test('toLineStyle: 线宽取 lineWidth, 为空时取 width', () {
    expect(
      const PeriodParam(period: 5, color: red, lineWidth: 2).toLineStyle(width: 1),
      const LineStyle.solid(color: red, width: 2),
    );
    expect(const PeriodParam(period: 5, color: red).toLineStyle(width: 1), const LineStyle.solid(color: red, width: 1));
  });

  test('最大与最小周期; 空列表返回 null', () {
    const list = [
      PeriodParam(period: 10, color: red),
      PeriodParam(period: 5, color: red),
      PeriodParam(period: 30, color: red),
    ];
    expect(PeriodParam.getMaxPeriodByList(list), 30);
    expect(PeriodParam.getMinPeriodByList(list), 5);
    expect(PeriodParam.getMaxPeriodByList(const []), isNull);
    expect(PeriodParam.getMinPeriodByList(const []), isNull);
  });

  test('isValid: 任一周期不超过数据长度即有效', () {
    const list = [PeriodParam(period: 10, color: red), PeriodParam(period: 30, color: red)];
    expect(PeriodParam.isValid(list, 9), isFalse);
    expect(PeriodParam.isValid(list, 10), isTrue);
    expect(PeriodParam.isValid(const [], 100), isFalse);
  });

  test('hasSamePeriods: 只比较有序的 period 序列', () {
    const a = [PeriodParam(period: 5, color: red), PeriodParam(period: 10, color: red)];
    expect(
      PeriodParam.hasSamePeriods(a, const [PeriodParam(period: 5, color: blue), PeriodParam(period: 10, color: blue)]),
      isTrue,
    );
    expect(
      PeriodParam.hasSamePeriods(a, const [PeriodParam(period: 10, color: red), PeriodParam(period: 5, color: red)]),
      isFalse,
    );
    expect(PeriodParam.hasSamePeriods(a, const [PeriodParam(period: 5, color: red)]), isFalse);
  });

  test('JSON 往返; 可选字段缺省为 null', () {
    const param = PeriodParam(period: 7, color: red, label: 'X', lineWidth: 1.5);
    expect(PeriodParam.fromJson(param.toJson()), param);
    expect(
      PeriodParam.fromJson(const PeriodParam(period: 7, color: red).toJson()),
      const PeriodParam(period: 7, color: red),
    );
  });
}
