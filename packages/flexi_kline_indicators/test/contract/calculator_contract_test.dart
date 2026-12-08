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

/// 全部 calculator 共守的契约，按默认参数表驱动：增量与全量一致、暖机边界、短数据与平盘零量、
/// 除零回落分支有限、可见区间只取有值部分。
///
/// 指标特有的口径（手算钉点、参考实现对拍、零基准等）留在各自的 `test/<name>/<name>_test.dart`。
@Tags(['contract'])
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';

import '../support/indicator_test_context.dart';
import '../support/reference_forward.dart';

/// 一个 calculator 的登记项。
///
/// [lookback] 是默认参数下首个有值的下标。[epsilon] 为 true 时增量结果只能按相对误差 1e-12 比较：
/// 增量时滑动累加器在 `range.start` 处重新起算，舍入路径与全量不同；其余逐位相等。
typedef _Contract = ({
  ComputedIndicator Function() create,
  int lookback,
  bool epsilon,
});

final _contracts = <String, _Contract>{
  'ma': (create: MAIndicator.new, lookback: 4, epsilon: true),
  'vol_ma': (create: VolMaIndicator.new, lookback: 4, epsilon: true),
  'macd': (create: MACDIndicator.new, lookback: 0, epsilon: false),
};

/// 结果里的数值字段。
List<double?> _values(Object? slot) => switch (slot) {
  null => const [],
  List() => [for (final v in slot) v as double?],
  MacdResult() => [slot.emaShort, slot.emaLong, slot.dif, slot.dea, slot.macd],
  _ => [slot as double],
};

List<List<double?>> _snapshot(KlineData data) => [for (final m in data.list) _values(m[0])];

/// 成交量带小数：随机游走的整数成交量会让成交量累加恰好精确，掩盖舍入差异。
List<Ohlcv> _walk(int len, {int seed = 20241019}) => [
  for (final (i, b) in randomWalkForward(len, seed: seed).indexed)
    (o: b.o, h: b.h, l: b.l, c: b.c, v: b.v + (i % 7) * 0.1),
];

/// 对每个 k: 把 `[k, len)` 的槽位清空或换成另一组行情的结果, 自 k 增量重算, 要求与全量一致。
///
/// [stale] 为 false 时走读不到前值的回退路径; 为 true 时模拟实时更新, 脏区仍存着上一轮结果。
void _expectIncrementalMatchesFull(
  ComputedIndicator Function() create, {
  required List<Ohlcv> bars,
  required List<Ohlcv> previousBars,
  required bool stale,
  bool epsilon = false,
}) {
  final len = bars.length;
  final data = buildKlineDataFromOhlcv(bars);
  final indicator = create();
  computeIndicator(indicator, data);
  final full = _snapshot(data);
  final previous = buildKlineDataFromOhlcv(previousBars);
  computeIndicator(create(), previous);

  for (var k = 0; k < len; k++) {
    for (var i = k; i < len; i++) {
      final old = previous.list[i][0];
      data.list[i][0] = stale ? (old is List ? List.of(old) : old) : null;
    }
    computeIndicator(indicator, data, range: Range(k, len), reset: false);

    _expectSameSnapshot(_snapshot(data), full, epsilon: epsilon, tag: 'k=$k');
  }
}

/// 从 1 根开始经 [KlineData.updateLatest] 逐根推送, 每步按返回的脏区增量计算, 要求与同一序列的全量结果一致。
///
/// 每根先在同一时间戳改写两次(实时更新, 槽位保留上一轮结果), 再追加下一根; 每 9 根模拟一次重连,
/// 改写最新一根并补 3 根。数据从不足暖机长度一路增长, 覆盖接续门槛两侧。
void _expectStreamMatchesFull(ComputedIndicator Function() create, {bool epsilon = false}) {
  const dayMs = 86400000;
  final walk = _walk(90);
  final bars = <Ohlcv>[walk.first];
  final data = buildKlineDataFromOhlcv(bars);
  final indicator = create();
  computeIndicator(indicator, data);

  void push(List<Ohlcv> batch, int firstTs, String tag) {
    final candles = [
      for (final (j, b) in batch.indexed)
        CandleModel(
          timestamp: firstTs + j * dayMs,
          open: b.o.toString(),
          high: b.h.toString(),
          low: b.l.toString(),
          close: b.c.toString(),
          volume: b.v.toString(),
        ),
    ];
    final range = data.updateLatest(candles, slotCount: 1)!;
    computeIndicator(indicator, data, range: range, reset: false);
    final full = buildKlineDataFromOhlcv(bars);
    computeIndicator(create(), full);
    _expectSameSnapshot(_snapshot(data), _snapshot(full), epsilon: epsilon, tag: tag);
  }

  for (var n = 1; n < walk.length; n++) {
    final last = bars.last;
    final lastTs = data.list.last.ts;
    for (final f in [1.01, 0.995]) {
      final c = last.c * f;
      bars[bars.length - 1] = (o: last.o, h: c > last.h ? c : last.h, l: c < last.l ? c : last.l, c: c, v: last.v + f);
      push([bars.last], lastTs, 'n=$n 改写 $f');
    }
    if (n % 9 == 0 && n + 3 < walk.length) {
      bars.addAll(walk.sublist(n, n + 3));
      push(bars.sublist(bars.length - 4), lastTs, 'n=$n 重连补 3 根');
      n += 2;
      continue;
    }
    bars.add(walk[n]);
    push([walk[n]], lastTs + dayMs, 'n=$n 追加');
  }
}

/// 逐根逐字段比较; [epsilon] 为 true 时按相对误差 1e-12 比较, 否则要求逐位相等。
void _expectSameSnapshot(
  List<List<double?>> actual,
  List<List<double?>> expected, {
  required bool epsilon,
  required String tag,
}) {
  expect(actual.length, expected.length, reason: tag);
  for (var i = 0; i < actual.length; i++) {
    expect(actual[i].length, expected[i].length, reason: '$tag i=$i');
    for (var f = 0; f < actual[i].length; f++) {
      final (a, e) = (actual[i][f], expected[i][f]);
      final reason = '$tag i=$i field=$f';
      if (e == null || a == null || !epsilon) {
        expect(a?.toString(), e?.toString(), reason: reason);
      } else {
        expect((a - e).abs(), lessThanOrEqualTo(1e-12 * [a.abs(), e.abs(), 1.0].reduce(_max)), reason: reason);
      }
    }
  }
}

const _red = Color(0xFFFF0000);

List<PeriodParam> _periods(List<int> counts) => [for (final c in counts) PeriodParam(period: c, color: _red)];

/// 非默认参数: 周期取 1、周期非正、周期大于数据长度、各级窗口长短不一, 让暖机门槛与接续门槛落在不同位置。
final _nonDefault = <String, ({ComputedIndicator Function() create, bool epsilon})>{
  'ma 1/3/200': (create: () => MAIndicator(calcParam: _periods([1, 3, 200])), epsilon: true),
  'vol_ma 1/90': (create: () => VolMaIndicator(calcParam: _periods([1, 90])), epsilon: true),
  'macd 2/3/1': (create: () => MACDIndicator(calcParam: const MACDParam(s: 2, l: 3, m: 1)), epsilon: false),
};

void main() {
  for (final MapEntry(key: name, value: c) in _contracts.entries) {
    group(name, () {
      const len = 120;
      for (final stale in [false, true]) {
        test('自任一 k 起增量重算与全量一致 (脏区${stale ? '残留旧值' : '已清空'})', () {
          _expectIncrementalMatchesFull(
            c.create,
            bars: _walk(len),
            previousBars: _walk(len, seed: 7),
            stale: stale,
            epsilon: c.epsilon,
          );
        });
      }

      // 上一条只校验结果; 忽略 range、每次整段重写的实现也能通过, 这条校验确实只算了尾段。
      test('增量不重写脏区前一根之前的槽位', () {
        final data = buildKlineDataFromOhlcv(_walk(len));
        final indicator = c.create();
        computeIndicator(indicator, data);
        // len=120 时尾段远在各指标的接续门槛之后。
        const start = len - 2;
        const sentinel = -1.0;
        final before = <Object?>[];
        for (var i = 0; i < start - 1; i++) {
          final slot = data.list[i][0];
          // List 型槽位会被原地改写, 填哨兵才能看出是否被重写; 接续只读 start - 1, 哨兵不影响本次计算。
          if (slot is List<double?>) slot.fillRange(0, slot.length, sentinel);
          before.add(slot);
        }
        computeIndicator(indicator, data, range: const Range(start, len), reset: false);
        for (var i = 0; i < start - 1; i++) {
          final slot = data.list[i][0];
          expect(identical(slot, before[i]), isTrue, reason: 'i=$i');
          if (slot is List<double?>) expect(slot, everyElement(sentinel), reason: 'i=$i');
        }
      });

      test('暖机边界: lookback - 1 无值, lookback 首个有值', () {
        final data = buildKlineDataFromOhlcv(_walk(120));
        computeIndicator(c.create(), data);

        if (c.lookback > 0) expect(data.list[c.lookback - 1][0], isNull);
        expect(_values(data.list[c.lookback][0]).nonNulls, isNotEmpty);
      });

      test('数据短于暖机时全部无值且不抛; 多一根时末根有值', () {
        final bars = _walk(c.lookback + 1);
        final short = buildKlineDataFromOhlcv(bars.sublist(0, c.lookback));
        computeIndicator(c.create(), short);
        expect([for (final m in short.list) m[0]].nonNulls, isEmpty);

        final enough = buildKlineDataFromOhlcv(bars);
        computeIndicator(c.create(), enough);
        expect(_values(enough.list.last[0]).nonNulls, isNotEmpty);
      });

      test('平盘零量: 无 NaN / Infinity', () {
        final data = buildKlineDataFromOhlcv([
          for (var i = 0; i < 60; i++) (o: 10.0, h: 10.0, l: 10.0, c: 10.0, v: 0.0),
        ]);
        computeIndicator(c.create(), data);

        for (var i = 0; i < data.length; i++) {
          for (final v in _values(data.list[i][0])) {
            if (v == null) continue;
            expect(v.toDouble().isFinite, isTrue, reason: 'i=$i value=$v');
          }
        }
      });

      // 除零回落分支要靠数据从头起就单边或不变才走得到：连涨时 RSI 的 avgLoss 恰为 0、随机窗口平盘；
      // 价格不变时 DMI 的 TR 恰为 0。
      test('单边与平盘: 除零回落分支无 NaN / Infinity', () {
        final datasets = <String, List<Ohlcv>>{
          'walk': randomWalkForward(200),
          'rise': [for (var i = 1; i <= 60; i++) (o: i - 1.0, h: i + 0.5, l: i - 1.0, c: i.toDouble(), v: 10.0 + i)],
          'flat': [for (var i = 0; i < 60; i++) (o: 10.0, h: 10.0, l: 10.0, c: 10.0, v: 10.0)],
        };
        var count = 0;
        for (final MapEntry(key: set, value: bars) in datasets.entries) {
          final data = buildKlineDataFromOhlcv(bars);
          computeIndicator(c.create(), data);
          for (var i = 0; i < data.length; i++) {
            for (final v in _values(data.list[i][0])) {
              if (v == null) continue;
              count++;
              expect(v.toDouble().isFinite, isTrue, reason: '$set i=$i value=$v');
            }
          }
        }
        expect(count, greaterThan(0), reason: '没有产出任何值, 用例空转');
      });

      // vol_ma 的区间含成交量柱, 柱从第 0 根起就画。
      if (c.lookback > 0 && name != 'vol_ma') {
        test('computeVisibleMinMax: 窗口含暖机段时只取有值部分', () {
          final data = buildKlineDataFromOhlcv(_walk(120));
          final paintObject = mountComputedPaintObject(c.create(), data);
          final end = c.lookback + 10;

          expect(paintObject.computeVisibleMinMax(0, c.lookback), isNull, reason: '纯暖机段没有值');
          final withWarmup = paintObject.computeVisibleMinMax(0, end);
          final valued = paintObject.computeVisibleMinMax(c.lookback, end);
          expect(valued, isNotNull);
          expect(
            (withWarmup?.min.toDouble(), withWarmup?.max.toDouble()),
            (valued!.min.toDouble(), valued.max.toDouble()),
          );
        });
      }
    });
  }

  group('非默认参数: 自任一 k 起增量重算与全量一致', () {
    const len = 60;
    for (final MapEntry(key: name, value: c) in _nonDefault.entries) {
      for (final stale in [false, true]) {
        test('$name (脏区${stale ? '残留旧值' : '已清空'})', () {
          _expectIncrementalMatchesFull(
            c.create,
            bars: _walk(len),
            previousBars: _walk(len, seed: 7),
            stale: stale,
            epsilon: c.epsilon,
          );
        });
      }
    }
  });

  group('逐根推送: 经 updateLatest 增量计算与全量一致', () {
    for (final MapEntry(key: name, value: c) in _contracts.entries) {
      test('$name 默认参数', () => _expectStreamMatchesFull(c.create, epsilon: c.epsilon));
    }
    for (final MapEntry(key: name, value: c) in _nonDefault.entries) {
      test(name, () => _expectStreamMatchesFull(c.create, epsilon: c.epsilon));
    }
  });
}

double _max(double a, double b) => a > b ? a : b;
