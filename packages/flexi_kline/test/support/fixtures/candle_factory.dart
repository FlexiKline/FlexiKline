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

/// K 线数据工厂：随机生成 + 调试打印工具。
library;

import 'dart:math' as math;

import 'package:flexi_formatter/flexi_formatter.dart';
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/foundation.dart';

// ---------------------------------------------------------------------------
// 随机 K 线生成
// ---------------------------------------------------------------------------

/// 随机生成 [count] 根升序蜡烛，最新一根的时间为 [dateTime]（默认当前时间）。
Future<List<CandleModel>> genRandomCandleList({
  int count = 5,
  double inital = 1000,
  double range = 100,
  double initalVol = 100,
  double rangeVol = 50,
  ITimeInterval interval = const FlexiTimeInterval(1, TimeUnit.day),
  DateTime? dateTime,
}) async {
  final latest = (dateTime ?? DateTime.now()).millisecondsSinceEpoch;
  final random = math.Random();
  double h, l, o, c = inital, v = initalVol;

  double genVal(double m, double k, {bool? isUp}) {
    double r = random.nextDouble();
    if (isUp != null) r = r * r;
    isUp ??= random.nextBool();
    return isUp ? m + r * k : m - r * k;
  }

  final list = <CandleModel>[];
  for (int i = 0; i < count; i++) {
    o = c;
    c = genVal(o, range);
    h = genVal(math.max(o, c), range, isUp: true);
    l = genVal(math.min(o, c), range, isUp: false);
    if (h < l) [h, l] = [l, h];
    v = genVal(v, rangeVol);
    list.add(
      CandleModel(
        timestamp: latest - (count - 1 - i) * interval.milliseconds,
        high: h.d!,
        open: o.d!,
        close: c.d!,
        low: l.d!,
        volume: v.d!,
      ),
    );
  }
  return list;
}

// ---------------------------------------------------------------------------
// 调试打印工具
// ---------------------------------------------------------------------------

/// 简易日志打印
void logMsg(dynamic msg) {
  debugPrint(msg.toString());
}

// ---------------------------------------------------------------------------
// 确定性 K 线生成（手势与视口用例专用）
// ---------------------------------------------------------------------------

/// 生成 [count] 根升序蜡烛：下标 0 最旧，最新一根的时间戳为 [latestTimestamp]，相邻间隔 [intervalMs]。
///
/// [ohlc] 按下标给出价格，成交量恒为 [volume]。
List<CandleModel> genCandleList({
  int count = 200,
  int latestTimestamp = 12000000,
  int intervalMs = 60000,
  num volume = 1000,
  required ({num open, num high, num low, num close}) Function(int index) ohlc,
}) {
  return List.generate(count, (index) {
    final price = ohlc(index);
    return CandleModel(
      timestamp: latestTimestamp - (count - 1 - index) * intervalMs,
      open: price.open,
      high: price.high,
      low: price.low,
      close: price.close,
      volume: volume,
    );
  });
}

/// 生成 [count] 根价量恒定的升序蜡烛，最新一根的时间戳为 [latestTimestamp]。
///
/// 手势与视口用例只需要「蜡烛够多，`paintDxOffset` 双向都有可平移的余量」，不关心行情形态。
/// 价量恒定让断言只受手势影响，不受随机数据影响；[genRandomCandleList] 那种随机序列会让
/// 缩放锚点、Y 轴 minMax 一类断言变得不可复现。
List<CandleModel> genFlatCandleList({
  int count = 200,
  int latestTimestamp = 12000000,
  int intervalMs = 60000,
  num high = 110,
  num low = 90,
}) {
  return genCandleList(
    count: count,
    latestTimestamp: latestTimestamp,
    intervalMs: intervalMs,
    ohlc: (_) => (open: 100, high: high, low: low, close: 105),
  );
}

/// 生成 [count] 根价格线性上行的升序蜡烛：最新一根的 high 为 [high]，往历史每根降 [slope]，
/// low 恒低 [spread]。
///
/// [genFlatCandleList] 的价量恒定让平移不改变 `minMax`，任何「区间随可见数据变化」的断言在它
/// 上面都是空转。线性斜坡下每平移一根蜡烛，`minMax` 端点就移动一个 [slope]：位移有下界（不空转）
/// 又有上界（可断言「没有台阶」），而 [genRandomCandleList] 的随机形态两头都给不了。
List<CandleModel> genRampCandleList({
  int count = 200,
  int latestTimestamp = 12000000,
  int intervalMs = 60000,
  num high = 110,
  num spread = 14,
  num slope = 0.5,
}) {
  return genCandleList(
    count: count,
    latestTimestamp: latestTimestamp,
    intervalMs: intervalMs,
    ohlc: (index) {
      final h = high - (count - 1 - index) * slope;
      return (open: h - spread / 2, high: h, low: h - spread, close: h - spread / 2);
    },
  );
}
