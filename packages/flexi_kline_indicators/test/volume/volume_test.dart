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

import '../support/bar_paint_cases.dart';
import '../support/indicator_test_context.dart';
import '../support/recording_canvas.dart';
import '../support/reference_forward.dart';

/// 主区与副区的布局: 主区 [mainRect], 副区第 0 个 pane 从 [subRect] 顶部起。
final class _LayoutContext implements PaintContext {
  _LayoutContext(this.klineData, {required this.mainRect});

  @override
  KlineData klineData;

  @override
  Rect mainRect;

  @override
  Rect get subRect => const Rect.fromLTRB(0, 400, 800, 600);

  @override
  double calculatePaneTop(int paneIndex) => 0;

  @override
  final FakeTheme theme = FakeTheme();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 只固定横向几何, 纵向的 chartRect 与 valueToDy 走真实实现。
class _MainVolumeSubject extends VolumePaintObject<VolumeIndicator> {
  @override
  double get candleActualWidth => 8;
  @override
  double get candleWidthHalf => 4;
  @override
  double get candleWidth => 6;
  @override
  double get latestCandleDx => 496;
  @override
  Color get longColor => barLongColor;
  @override
  Color get shortColor => barShortColor;
}

KlineData _fromVolumes(List<double> volumes) => buildKlineDataFromOhlcv([
  for (final (i, v) in volumes.indexed) (o: 1.0, h: 1.0, l: 1.0, c: i.isEven ? 1.0 : 0.5, v: v),
]);

/// 暴力统计 `[start, end)` 的成交量区间, 最小值归零。
(double, double) _bruteRange(KlineData data, int start, int end) {
  var hi = 0.0;
  for (var i = start; i < end; i++) {
    if (data.list[i].vol > hi) hi = data.list[i].vol;
  }
  return (0, hi);
}

(double, double)? _range(VolumePaintObject paintObject, int start, int end) {
  final minmax = paintObject.computeVisibleMinMax(start, end);
  return minmax == null ? null : (minmax.min, minmax.max);
}

VolumeBarSubject _mountBars(VolumeIndicator indicator, KlineData data) =>
    // ignore: invalid_use_of_protected_member
    VolumeBarSubject()..mount(indicator, MutablePaintContext(data));

List<List<double>> _bars(VolumePaintObject paintObject, int start, int end) {
  final canvas = RecordingCanvas();
  paintObject.paint(canvas, Size.zero, start: start, end: end);
  return [for (final r in canvas.rawPoints) r.points];
}

void main() {
  group('区间', () {
    final data = buildKlineDataFromOhlcv(randomWalkForward(barTestLength));
    final paintObject = _mountBars(VolumeIndicator(), data);

    test('volume_range_matches_brute_force: 任意窗口的区间与暴力统计一致, 最小值归零', () {
      for (final (start, end) in [(0, barTestLength), (0, 1), (17, 18), (10, 40), (barTestLength - 5, barTestLength)]) {
        expect(_range(paintObject, start, end), _bruteRange(data, start, end), reason: '[$start, $end)');
      }
    });

    test('volume_range_last_candle_counted: 只有末根放量时区间取到末根', () {
      final spike = _fromVolumes([1, 2, 3, 100]);
      final po = _mountBars(VolumeIndicator(), spike);
      expect(_range(po, 0, 4), (0, 100));
      expect(_range(po, 0, 3), (0, 3));
    });

    test('volume_range_zero_volume: 全零量时区间为 [0, 0]; 空窗口为 null', () {
      final po = _mountBars(VolumeIndicator(), _fromVolumes([0, 0, 0]));
      expect(_range(po, 0, 3), (0, 0));
      expect(_range(po, 1, 1), isNull);
    });
  });

  group('增量与全量', () {
    const dayMs = 86400000;
    CandleModel candle(int ts, double close, double vol) => CandleModel(
      timestamp: ts,
      open: '1',
      high: '${close > 1 ? close : 1}',
      low: '${close < 1 ? close : 1}',
      close: '$close',
      volume: '$vol',
    );

    test('volume_update_latest_matches_fresh_object: 改写最新一根与追加新根后, 区间与量柱等于新建对象的全量结果', () {
      final bars = randomWalkForward(40);
      final data = buildKlineDataFromOhlcv(bars);
      final indicator = VolumeIndicator();
      final paintObject = _mountBars(indicator, data);
      _bars(paintObject, 0, data.length);

      final lastTs = data.list.last.ts;
      for (final batch in [
        [candle(lastTs, 0.8, 5000)],
        [candle(lastTs, 1.3, 7), candle(lastTs + dayMs, 0.9, 9000)],
      ]) {
        data.updateLatest(batch, slotCount: 1);
        final fresh = _mountBars(
          indicator,
          buildKlineDataFromOhlcv([
            for (final m in data.list) (o: m.open, h: m.high, l: m.low, c: m.close, v: m.vol),
          ]),
        );
        final len = data.length;
        expect(_range(paintObject, 0, len), _range(fresh, 0, len));
        expect(_range(paintObject, len - 10, len), _range(fresh, len - 10, len));
        expect(_bars(paintObject, 0, len), _bars(fresh, 0, len));
      }
    });
  });

  group('主区布局', () {
    _MainVolumeSubject mountMain(VolumeIndicator indicator, {Rect mainRect = const Rect.fromLTRB(0, 0, 800, 300)}) {
      final context = _LayoutContext(_fromVolumes([10, 40, 20, 80, 0]), mainRect: mainRect);
      // ignore: invalid_use_of_protected_member
      return _MainVolumeSubject()..mount(indicator, context);
    }

    test('volume_main_chart_rect_by_ratio: 贴主区图表底边, 高度为去掉上下 padding 后的 heightRatio', () {
      final paintObject = mountMain(VolumeIndicator());
      // padding 上下各 5: (300 - 10) * 0.2 = 58。
      expect(paintObject.chartRect, const Rect.fromLTRB(0, 237, 800, 295));
    });

    test('volume_main_ratio_follows_main_size: 主区尺寸变化后按比例重算高度', () {
      final paintObject = mountMain(VolumeIndicator(heightRatio: 0.5));
      expect(paintObject.chartRect, const Rect.fromLTRB(0, 150, 800, 295));

      (paintObject.context as _LayoutContext).mainRect = const Rect.fromLTRB(0, 0, 400, 500);
      paintObject.resetPaintBounding();
      expect(paintObject.chartRect, const Rect.fromLTRB(0, 250, 400, 495));
    });

    test('volume_main_ratio_clamped: 占比夹在 0 ~ 1, 超出时不越过主区顶部留白', () {
      expect(mountMain(VolumeIndicator(heightRatio: 3)).chartRect, const Rect.fromLTRB(0, 5, 800, 295));
      expect(mountMain(VolumeIndicator(heightRatio: -1)).chartRect.height, 0);
    });

    test('volume_sub_uses_height: 放在副区时按 height 绘制', () {
      final paintObject = mountMain(VolumeIndicator(height: 80, padding: EdgeInsets.zero))
        ..resetPaintBounding(paneIndex: 0);
      expect(paintObject.chartRect, const Rect.fromLTRB(0, 400, 800, 480));
    });

    test('volume_main_bars_within_chart_rect: 量柱底端在 chartRect 底边, 最高一根顶到 chartRect 顶边', () {
      final paintObject = mountMain(VolumeIndicator());
      paintObject.setMinMax(paintObject.computeVisibleMinMax(0, 5)!);
      final canvas = RecordingCanvas();
      paintObject.paint(canvas, Size.zero, start: 0, end: 5);

      final rect = paintObject.chartRect;
      final ys = [
        for (final r in canvas.rawPoints)
          for (var k = 1; k < r.points.length; k += 2) r.points[k],
      ];
      expect(ys, hasLength(10), reason: '5 根, 每根一条线段');
      for (final y in ys) {
        expect(y, inInclusiveRange(rect.top, rect.bottom));
      }
      expect(ys.reduce((a, b) => a < b ? a : b), closeTo(rect.top, 1e-3), reason: '量 80 顶到顶边');
      expect(ys.reduce((a, b) => a > b ? a : b), closeTo(rect.bottom, 1e-3));
    });
  });

  group('绘制与 tips', () {
    final indicator = VolumeIndicator();

    test('volume_bars_batched_per_trend: 涨跌各一次 drawRawPoints, 线段自量顶到底边, 跨帧不累积', () {
      final data = barTestData(null);
      final paintObject = _mountBars(indicator, data);
      final canvas = RecordingCanvas();
      paintObject.paint(canvas, Size.zero, start: paintObject.paintStart, end: paintObject.paintEnd);
      final expected = expectedBars(data, (vol) => barBottom - vol / 10);
      expectBatches(canvas, expected, indicator.opacity.alpha);

      final again = RecordingCanvas();
      paintObject.paint(again, Size.zero, start: paintObject.paintStart, end: paintObject.paintEnd);
      expectBatches(again, expected, indicator.opacity.alpha);
    });

    test('volume_tips_cached_until_input_changes: 同一成交量与主题色只排版一次, 任一变化各重排一次', () {
      final context = MutablePaintContext(barTestData(null));
      // ignore: invalid_use_of_protected_member
      final paintObject = VolumeBarSubject()..mount(indicator, context);
      final canvas = RecordingCanvas();
      const rect = Rect.fromLTWH(0, 0, 800, 100);
      void paint(FlexiCandleModel model) => paintObject.paintTips(canvas, model: model, tipsRect: rect);
      final list = context.klineData.list;
      expect(list[0].vol == list[1].vol, isFalse);

      expect(layoutMisses(() => paint(list[0])), 1);
      expect(layoutMisses(() => paint(list[0])), 0);
      expect(layoutMisses(() => paint(list[1])), 1, reason: '成交量变化');
      expect(layoutMisses(() => paint(list[0])), 1, reason: '容量 1, 换回来要重排');
      context.theme.ticksTextColor = const Color(0xFF0000AA);
      expect(layoutMisses(() => paint(list[0])), 1, reason: '主题色变化');
      expect(layoutMisses(() => paint(list[0])), 0);
    });

    test('volume_no_y_axis_ticks: 主区刻度只属于蜡烛, 量柱不画刻度', () {
      final paintObject = _mountBars(indicator, barTestData(null));
      final canvas = RecordingCanvas();
      // ignore: invalid_use_of_protected_member
      expect(paintObject.paintYAxisTicks(canvas, Size.zero), 0);
    });
  });

  group('配置与序列化', () {
    test('volume_defaults: 主区默认值', () {
      final indicator = VolumeIndicator();
      expect(indicator.key, volumeIndicatorKey);
      expect(indicator.paintMode, PaintMode.alone);
      expect(indicator.zIndex, -2);
      expect(indicator.heightRatio, 0.2);
      expect(indicator.padding, defaultMainIndicatorPadding);
      expect(indicator.opacity, 0.5);
      expect(indicator.precision, 4);
      expect(indicator.tips.label, 'Vol:$nbsp');
      expect(indicator.tips.getP(indicator.precision), 4);
    });

    test('volume_json_roundtrip: 改过的每个字段往返不丢', () {
      final indicator = VolumeIndicator(
        zIndex: -3,
        height: 70,
        padding: const EdgeInsets.only(bottom: 8),
        heightRatio: 0.3,
        tips: const TipsConfig(label: 'V ', precision: 2, style: TextStyle(fontSize: 11)),
        opacity: 0.8,
        tipsPadding: EdgeInsets.zero,
        precision: 6,
      );
      final restored = VolumeIndicator.fromJson(indicator.toJson());
      expect(restored.zIndex, -3);
      expect(restored.height, 70);
      expect(restored.padding, const EdgeInsets.only(bottom: 8));
      expect(restored.heightRatio, 0.3);
      expect((restored.tips.label, restored.tips.precision, restored.tips.style.fontSize), ('V ', 2, 11));
      expect(restored.opacity, 0.8);
      expect(restored.tipsPadding, EdgeInsets.zero);
      expect(restored.precision, 6);
    });

    test('volume_json_missing_fields_use_defaults: 缺省字段读成构造默认值', () {
      final defaults = VolumeIndicator();
      final restored = VolumeIndicator.fromJson(const {});
      expect(restored.toJson(), defaults.toJson());
    });

    test('volume_copy_with_keeps_other_fields: copyWith 只改指定字段', () {
      final base = VolumeIndicator(heightRatio: 0.25);
      final copied = base.copyWith(opacity: 0.3);
      expect(copied.opacity, 0.3);
      expect(copied.heightRatio, 0.25);
      expect(copied.tips, base.tips);
    });
  });
}
