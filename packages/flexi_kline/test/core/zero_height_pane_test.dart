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

/// 高度为 0 的副区 pane 不绘制: 编排层跳过它的图表、overlay、占位、tips 与十字线内容,
/// 对任意 [TimeBasePaintObject] 实现都生效。
///
/// 经 controller 的绘制入口驱动, 不覆盖手势与 Widget 布局。
library;

import 'dart:typed_data' show Float32List;
import 'dart:ui' show Canvas, Offset, PictureRecorder, Rect, Size;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_test/flutter_test.dart';

import '../support/support.dart';

const _spec = KlineSpec(symbol: 'ZERO-PANE', interval: FlexiTimeInterval(1, TimeUnit.minute));

class _CountingTimeIndicator extends TimeBaseIndicator {
  _CountingTimeIndicator({required super.height}) : super(padding: EdgeInsets.zero, position: DrawPosition.bottom);

  final calls = <String>[];

  @override
  TimeBasePaintObject<TimeBaseIndicator> createPaintObject() => _CountingTimePaintObject();
}

class _CountingTimePaintObject extends TimeBasePaintObject<_CountingTimeIndicator> {
  List<String> get _calls => indicator.calls;

  @override
  MinMax? computeVisibleMinMax(int start, int end) => null;

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) => _calls.add('paint');

  @override
  void paintPlaceholder(Canvas canvas, Size size) => _calls.add('placeholder');

  @override
  void paintOverlay(Canvas canvas, Size size) => _calls.add('overlay');

  @override
  Size? paintTips(Canvas canvas, {FlexiCandleModel? model, Offset? offset, Rect? tipsRect}) {
    _calls.add('tips');
    return null;
  }

  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) => _calls.add('cross');
}

void main() {
  Future<(FlexiKlineController, _CountingTimeIndicator)> mount({required double height, bool data = true}) async {
    final chart = FlexiKlineController(configuration: FakeFlexiKlineConfiguration());
    addTearDown(chart.dispose);
    final time = _CountingTimeIndicator(height: height);
    chart.switchKlineData(_spec);
    if (data) {
      chart.replaceKlineData(
        _spec,
        genCandleList(count: 100, intervalMs: 60000, ohlc: (i) => (open: 100, high: 110, low: 90, close: 105)),
      );
    }
    chart.mountIndicators(candle: TestCandleIndicator(), time: time, mainIndicators: const [], subIndicators: const []);
    chart.initState();
    chart.setAdaptLayoutMode(width: 400);
    chart.flushPendingKlineData();
    return (chart, time);
  }

  Future<void> paintFrameWithCross(WidgetTester tester, FlexiKlineController chart) async {
    chart.paintChart(Canvas(PictureRecorder()), chart.canvasRect.size);
    await tester.pump();
    chart.onCrossToggle(chart.mainRect.center);
    chart.paintCross(Canvas(PictureRecorder()), chart.canvasRect.size);
    await tester.pump();
  }

  testWidgets('高度为 0 时自定义时间轴实现的绘制回调一个都不调用', (tester) async {
    final (chart, time) = await mount(height: 0);

    await paintFrameWithCross(tester, chart);

    expect(chart.isCrossing, isTrue, reason: '前置: 十字线已开');
    expect(chart.timeRect.height, 0, reason: '前置: 时间轴高度为 0');
    expect(time.calls, isEmpty);
  });

  testWidgets('高度大于 0 时同一实现照常绘制', (tester) async {
    final (chart, time) = await mount(height: 20);

    await paintFrameWithCross(tester, chart);

    expect(time.calls, containsAll(['paint', 'overlay', 'tips', 'cross']));
  });

  testWidgets('数据未就绪时高度为 0 的 pane 也不画占位', (tester) async {
    final (chart, time) = await mount(height: 0, data: false);

    chart.paintChart(Canvas(PictureRecorder()), chart.canvasRect.size);
    await tester.pump();

    expect(time.calls, isEmpty);
  });

  testWidgets('高度为 0 的 pane 不再重复画底部分隔线', (tester) async {
    final (chart, _) = await mount(height: 0);
    expect(chart.gridConfig.horizontal.show, isTrue, reason: '前置: 横向边框开启');

    final canvas = RecordingCanvas();
    chart.paintGrid(canvas, chart.canvasRect.size);
    await tester.pump();

    final bottom = chart.mainRect.bottom;
    var count = 0;
    for (final i in canvas.invocations) {
      if (i.memberName != #drawRawPoints) continue;
      final points = i.positionalArguments[1] as Float32List;
      for (var k = 0; k + 3 < points.length; k += 4) {
        if (points[k + 1] == bottom && points[k + 3] == bottom) count++;
      }
    }
    expect(count, 1, reason: '主区底边只画一次');
  });
}
