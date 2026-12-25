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

part of 'kline_data.dart';

mixin CandleListData on BaseData {
  /// 最新一根蜡烛(列表末尾)。
  FlexiCandleModel? get latest => list.lastOrNull;

  Range get allRange => Range(0, list.length);

  bool checkIndex(int index) => index >= 0 && index < length;

  /// 获取index位置的蜡烛数据.
  FlexiCandleModel operator [](int index) => _list[index];

  /// 获取index位置的蜡烛数据.
  FlexiCandleModel? get(int? index) => index != null && checkIndex(index) ? _list[index] : null;

  int? tsToIndex(int ts) {
    final i = _lowerBound(ts);
    return i < length && _list[i].ts == ts ? i : null;
  }

  /// 返回不晚于[ts]的最近一根真实蜡烛下标.
  int? indexAtOrBefore(int ts) {
    if (isEmpty || ts < _list.first.ts || ts > _list.last.ts) return null;
    final i = _lowerBound(ts);
    return _list[i].ts == ts ? i : i - 1;
  }

  /// 包含 [ts] 的蜡烛下标: 最新一根按 `[ts, ts + 周期)` 判定, 其余同 [indexAtOrBefore]; 不在已加载范围内返回 null.
  ///
  /// 用于把实时事件(如成交)归属到正在形成的最新一根; 周期无效时等同 [indexAtOrBefore].
  int? indexContaining(int ts) {
    if (isEmpty) return null;
    final last = _list.last.ts;
    if (ts <= last || !spec.interval.isValid) return indexAtOrBefore(ts);
    return ts < last + spec.interval.milliseconds ? length - 1 : null;
  }

  @override
  void initData() {
    super.initData();
    initBasicData(allRange);
  }

  /// 初始化基础数据.
  void initBasicData(Range range) {
    for (int i = range.start; i < range.end; i++) {
      _list[i] = _list[i].reset(_list[i].slotCount);
    }
  }

  /// 根据[start, end]下标计算最大最小值.
  MinMax? calculateMinmax(int start, int end) {
    if (!checkStartAndEnd(start, end)) return null;

    FlexiCandleModel m = list[start];
    double maxHigh = m.high;
    double minLow = m.low;
    for (int i = start + 1; i < end; i++) {
      m = list[i];
      maxHigh = m.high > maxHigh ? m.high : maxHigh;
      minLow = m.low < minLow ? m.low : minLow;
    }
    return MinMax(max: maxHigh, min: minLow);
  }

  /// 仅供 assert 使用: 批次按时间严格升序。
  bool _isAscending(List<ICandleModel> batch) {
    for (var i = 1; i < batch.length; i++) {
      if (batch[i].timestamp <= batch[i - 1].timestamp) return false;
    }
    return true;
  }

  /// 完整替换蜡烛列表并要求全量计算; [batch] 须按时间升序。
  Range replace(List<ICandleModel> batch, {required int slotCount}) {
    assert(_isAscending(batch), 'replace batch must be in ascending time order');
    _list = batch.map((item) => item.toFlexiCandleModel(slotCount)).toList(growable: true);
    updateState();
    return Range.fullRecompute;
  }

  /// 合并 [batch] 覆盖的时间段; 同时间戳蜡烛保留计算槽, 范围后的蜡烛保持不变。
  ///
  /// [batch] 起点早于已加载数据时返回 null; 批次连续性由调用方保证。
  Range? updateLatest(List<ICandleModel> batch, {required int slotCount}) {
    if (batch.isEmpty || list.isEmpty) return null;
    assert(_isAscending(batch), 'updateLatest batch must be in ascending time order');
    if (batch.first.timestamp < _list.first.ts) return null;

    var tailStart = length;
    while (tailStart > 0 && _list[tailStart - 1].ts >= batch.first.timestamp) {
      tailStart--;
    }
    var tailEnd = tailStart;
    while (tailEnd < length && _list[tailEnd].ts <= batch.last.timestamp) {
      tailEnd++;
    }

    final merged = <FlexiCandleModel>[];
    var old = tailStart;
    for (final candle in batch) {
      while (old < length && _list[old].ts < candle.timestamp) {
        old++;
      }
      final current = old < length && _list[old].ts == candle.timestamp ? _list[old++].rebuildSlots(slotCount) : null;
      merged.add(
        current?.copyWith(
              open: candle.open,
              high: candle.high,
              low: candle.low,
              close: candle.close,
              volume: candle.volume,
              turnover: candle.turnover,
              tradeCount: candle.tradeCount,
              confirmed: candle.confirmed,
            ) ??
            candle.toFlexiCandleModel(slotCount),
      );
    }

    _list.replaceRange(tailStart, tailEnd, merged);
    updateState();
    return Range(tailStart, length);
  }

  /// 把历史方向的 [batch](升序)合并进头部并要求全量计算; 方向不符时返回 null。
  Range? prependHistory(List<ICandleModel> batch, {required int slotCount}) {
    if (batch.isEmpty || list.isEmpty) return null;
    assert(_isAscending(batch), 'prependHistory batch must be in ascending time order');
    if (batch.last.timestamp > _list.first.ts) return null;

    final incoming = batch.map((item) => item.toFlexiCandleModel(slotCount)).toList(growable: false);
    var headEnd = 0;
    while (headEnd < length && _list[headEnd].ts <= incoming.last.ts) {
      headEnd++;
    }
    _list.replaceRange(0, headEnd, incoming);
    updateState();
    return Range.fullRecompute;
  }
}
