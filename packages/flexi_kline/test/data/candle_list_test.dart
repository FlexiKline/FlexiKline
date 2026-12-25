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

import 'package:decimal/decimal.dart';
import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

CandleModel _candle(int timestamp, {int close = 1}) => CandleModel(
  timestamp: timestamp,
  open: Decimal.one,
  high: Decimal.fromInt(2),
  low: Decimal.zero,
  close: Decimal.fromInt(close),
  volume: Decimal.one,
);

KlineData _data() => KlineData(const KlineSpec(symbol: 'T', interval: invalidInterval));

void main() {
  group('KlineData directional merge', () {
    test('replace 完整替换数据并要求全量计算', () {
      final data = _data();
      addTearDown(data.dispose);

      final range = data.replace([_candle(1), _candle(2), _candle(3)], slotCount: 2);

      expect(range, Range.fullRecompute);
      expect(data.list.map((item) => item.ts), [1, 2, 3]);
      expect(data.list.every((item) => item.slotCount == 2), isTrue);
    });

    test('updateLatest 追加尾部并返回增量范围', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3)], slotCount: 0);

      final range = data.updateLatest([_candle(3), _candle(4)], slotCount: 0);

      // 覆盖尾段 [2, 3) 的 ts=3, 追加 ts=4 -> 尾段 [2, 4).
      expect(range, const Range(2, 4));
      expect(data.list.map((item) => item.ts), [1, 2, 3, 4]);
    });

    test('updateLatest 覆盖同时间戳蜡烛时保留指标数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2)], slotCount: 1);
      data.latest!.set(0, 42);
      final updated = CandleModel(
        timestamp: 2,
        open: Decimal.one,
        high: Decimal.fromInt(3),
        low: Decimal.zero,
        close: Decimal.fromInt(2),
        volume: Decimal.fromInt(4),
      );

      data.updateLatest([updated], slotCount: 1);

      expect(data.latest!.close, 2);
      expect(data.latest!.vol, 4);
      expect(data.latest!.get<int>(0), 42);
    });

    test('updateLatest 等长错位批次不继承其他蜡烛的指标数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(3), _candle(4), _candle(5)], slotCount: 1);
      data[0].set(0, 30);
      data[1].set(0, 40);
      data[2].set(0, 50);

      data.updateLatest([_candle(3), _candle(4), _candle(6)], slotCount: 1);

      expect(data.list.map((item) => item.ts), [3, 4, 6]);
      expect(data.list.map((item) => item.get<int>(0)), [30, 40, null]);
    });

    test('updateLatest 跨过时间缺口仍保留匹配蜡烛的指标数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(3), _candle(4), _candle(5)], slotCount: 1);
      data[0].set(0, 30);
      data[1].set(0, 40);
      data[2].set(0, 50);

      data.updateLatest([_candle(3), _candle(5), _candle(6)], slotCount: 1);

      expect(data.list.map((item) => item.ts), [3, 5, 6]);
      expect(data.list.map((item) => item.get<int>(0)), [30, 50, null]);
    });

    test('updateLatest 新旧混合批次保留重叠蜡烛的指标数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3)], slotCount: 1);
      data[0].set(0, 10);
      data[1].set(0, 20);
      data[2].set(0, 30);

      data.updateLatest([_candle(3), _candle(4)], slotCount: 1);

      expect(data.list.map((item) => item.ts), [1, 2, 3, 4]);
      expect(data.list.map((item) => item.get<int>(0)), [10, 20, 30, null]);
    });

    test('updateLatest 批次落在中间: 只改写批次时间段, 保留更新的蜡烛及其指标数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3), _candle(4), _candle(5)], slotCount: 1);
      for (var i = 0; i < 5; i++) {
        data[i].set(0, (i + 1) * 10);
      }

      final range = data.updateLatest([_candle(2, close: 2), _candle(3, close: 0)], slotCount: 1);

      expect(range, const Range(1, 5));
      expect(data.list.map((item) => item.ts), [1, 2, 3, 4, 5]);
      expect(data.list.map((item) => item.close), [1, 2, 0, 1, 1]);
      expect(data.list.map((item) => item.get<int>(0)), [10, 20, 30, 40, 50]);
    });

    test('updateLatest 单根中间批次只更新同时间戳蜡烛', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3), _candle(4), _candle(5)], slotCount: 0);

      final range = data.updateLatest([_candle(3, close: 0)], slotCount: 0);

      expect(range, const Range(2, 5));
      expect(data.list.map((item) => item.ts), [1, 2, 3, 4, 5]);
      expect(data.list.map((item) => item.close), [1, 1, 0, 1, 1]);
    });

    test('updateLatest 批次落在中间且缺根: 时间段内批次没有的蜡烛被丢弃', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3), _candle(4), _candle(5)], slotCount: 0);

      final range = data.updateLatest([_candle(1), _candle(4)], slotCount: 0);

      expect(range, const Range(0, 3));
      expect(data.list.map((item) => item.ts), [1, 4, 5]);
    });

    test('updateLatest 批次补齐中间缺口: 更新的蜡烛下标后移, 返回范围覆盖到末尾', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(5)], slotCount: 0);

      final range = data.updateLatest([_candle(2), _candle(3), _candle(4)], slotCount: 0);

      expect(range, const Range(1, 5));
      expect(data.list.map((item) => item.ts), [1, 2, 3, 4, 5]);
    });

    test('updateLatest 不检查连续性: 断档之后的批次原样追加', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2)], slotCount: 0);

      final range = data.updateLatest([_candle(5)], slotCount: 0);

      expect(range, const Range(2, 3));
      expect(data.list.map((item) => item.ts), [1, 2, 5]);
    });

    test('prependHistory 插入头部并要求全量计算; 与头端重叠的蜡烛被覆盖', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(2), _candle(3), _candle(4)], slotCount: 0);

      expect(data.prependHistory([_candle(0), _candle(1)], slotCount: 0), Range.fullRecompute);
      expect(data.list.map((item) => item.ts), [0, 1, 2, 3, 4]);

      // 批次最新一根与当前最旧一根同 ts: 覆盖那一根。
      expect(data.prependHistory([_candle(-1), _candle(0)], slotCount: 0), Range.fullRecompute);
      expect(data.list.map((item) => item.ts), [-1, 0, 1, 2, 3, 4]);
    });

    test('updateLatest 拒绝空批次和历史方向数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3)], slotCount: 0);
      final before = List.of(data.list);

      expect(data.updateLatest([], slotCount: 0), isNull);
      expect(data.updateLatest([_candle(0), _candle(1)], slotCount: 0), isNull);
      expect(data.list, before);
    });

    test('prependHistory 拒绝空批次和最新方向数据', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(1), _candle(2), _candle(3)], slotCount: 0);
      final before = List.of(data.list);

      expect(data.prependHistory([], slotCount: 0), isNull);
      expect(data.prependHistory([_candle(4)], slotCount: 0), isNull);
      expect(data.list, before);
    });

    test('三个合并入口在 debug 下断言批次按时间升序', () {
      final data = _data();
      addTearDown(data.dispose);
      final descending = [_candle(3), _candle(2), _candle(1)];

      expect(() => data.replace(descending, slotCount: 0), throwsAssertionError);
      data.replace([_candle(4), _candle(5)], slotCount: 0);
      expect(() => data.updateLatest([_candle(7), _candle(6)], slotCount: 0), throwsAssertionError);
      expect(() => data.prependHistory([_candle(2), _candle(1)], slotCount: 0), throwsAssertionError);
      expect(() => data.replace([_candle(1), _candle(1)], slotCount: 0), throwsAssertionError, reason: '要求严格升序');
      expect(data.list.map((item) => item.ts), [4, 5]);
    });

    test('降序批次即使落在早退条件内也断言, 不静默返回 null', () {
      final data = _data();
      addTearDown(data.dispose);
      data.replace([_candle(4), _candle(5)], slotCount: 0);

      // 末根 3 < 列表末根 5, 旧实现会先早退返回 null 而不断言。
      expect(() => data.updateLatest([_candle(7), _candle(3)], slotCount: 0), throwsAssertionError);
      // 末根 8 > 列表首根 4, 旧实现会先早退返回 null 而不断言。
      expect(() => data.prependHistory([_candle(9), _candle(8)], slotCount: 0), throwsAssertionError);
      expect(data.list.map((item) => item.ts), [4, 5]);
    });
  });

  group('KlineData timestamp <-> float index', () {
    const minute = 60000;
    KlineData minuteData(List<int> minutes) {
      final data = KlineData(const KlineSpec(symbol: 'T', interval: FlexiTimeInterval(1, TimeUnit.minute)));
      data.replace([for (final m in minutes) _candle(m * minute)], slotCount: 0);
      return data;
    }

    test('整根命中整数下标, 缺口内按时间戳插值, 两端按周期外推', () {
      // 第 1、2 根之间缺 1 根: ts=2 落在两根的正中.
      final data = minuteData([0, 1, 3]);
      addTearDown(data.dispose);

      expect(data.timestampToFloatIndex(0), 0);
      expect(data.timestampToFloatIndex(1 * minute), 1);
      expect(data.timestampToFloatIndex(2 * minute), 1.5);
      expect(data.timestampToFloatIndex(3 * minute), 2);
      expect(data.timestampToFloatIndex(-1 * minute), -1);
      expect(data.timestampToFloatIndex(5 * minute), 4);
    });

    test('floatIndexToTimestamp 是逆映射; 非有限值返回 null', () {
      final data = minuteData([0, 1, 3]);
      addTearDown(data.dispose);

      for (final ts in [-2 * minute, 0, 30000, 2 * minute, 3 * minute, 6 * minute]) {
        expect(data.floatIndexToTimestamp(data.timestampToFloatIndex(ts)!), ts, reason: 'ts=$ts');
      }
      expect(data.floatIndexToTimestamp(double.nan), isNull);
      expect(data.floatIndexToTimestamp(double.infinity), isNull);
    });

    test('空数据或无效周期返回 null', () {
      final empty = minuteData([]);
      addTearDown(empty.dispose);
      expect(empty.timestampToFloatIndex(0), isNull);
      expect(empty.floatIndexToTimestamp(0), isNull);

      final invalid = _data();
      addTearDown(invalid.dispose);
      invalid.replace([_candle(1), _candle(2)], slotCount: 0);
      expect(invalid.timestampToFloatIndex(1), isNull);
    });
  });

  group('KlineData timestamp lookup', () {
    KlineData data(List<int> timestamps) {
      final d = _data()..replace(timestamps.map(_candle).toList(), slotCount: 0);
      addTearDown(d.dispose);
      return d;
    }

    test('tsToIndex 只命中精确时间戳', () {
      final d = data([50, 80, 100]);

      expect([d.tsToIndex(50), d.tsToIndex(80), d.tsToIndex(100)], [0, 1, 2]);
      expect(d.tsToIndex(90), isNull, reason: '缺口内');
      expect(d.tsToIndex(49), isNull);
      expect(d.tsToIndex(101), isNull);
    });

    test('indexAtOrBefore 返回不晚于目标的最近一根; 超出已加载范围返回 null', () {
      final d = data([50, 80, 100]);

      expect([d.indexAtOrBefore(50), d.indexAtOrBefore(80), d.indexAtOrBefore(100)], [0, 1, 2]);
      expect(d.indexAtOrBefore(90), 1);
      expect(d.indexAtOrBefore(79), 0);
      expect(d.indexAtOrBefore(49), isNull);
      expect(d.indexAtOrBefore(101), isNull);
      expect(data([]).indexAtOrBefore(80), isNull);
    });

    test('indexContaining 把最新一根周期内的时刻归属到最新一根, 其余同 indexAtOrBefore', () {
      const minute = 60000;
      final d = KlineData(const KlineSpec(symbol: 'T', interval: FlexiTimeInterval(1, TimeUnit.minute)))
        ..replace([_candle(0), _candle(2 * minute), _candle(3 * minute)], slotCount: 0);
      addTearDown(d.dispose);

      expect(d.indexContaining(-1), isNull, reason: '早于首根');
      expect(d.indexContaining(0), 0);
      expect(d.indexContaining(minute), 0, reason: '缺口内归前一根');
      expect(d.indexContaining(3 * minute), 2);
      expect(d.indexContaining(4 * minute - 1), 2, reason: '最新一根周期内');
      expect(d.indexContaining(4 * minute), isNull, reason: '超出最新一根周期');
    });

    test('indexContaining 空数据返回 null; 周期无效时等同 indexAtOrBefore', () {
      expect(data([]).indexContaining(0), isNull);

      final d = data([50, 80, 100]);
      expect(d.indexContaining(90), 1);
      expect(d.indexContaining(100), 2);
      expect(d.indexContaining(101), isNull);
    });
  });
}
