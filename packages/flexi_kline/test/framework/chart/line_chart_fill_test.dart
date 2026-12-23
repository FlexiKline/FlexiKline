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

/// `paintLineChart` 两种样式的点列与填充区, 以及 `paintBarChart` / `paintLineChart` 的 `latest` 参数。
///
/// 折线在可见区两侧各多画一根，让线从视区外接入；填充区的底边取 chart 底边与最低点中更低的那个，
/// 视区外那根比可见区间更低时填充不会在底边处断开。
///
/// 覆盖层级：controller 挂载的 PaintObject 直接绘制到 [RecordingCanvas]。
library;

import 'dart:ui' as ui;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'LINE-FILL', interval: FlexiTimeInterval(1, TimeUnit.minute));

final _key = directKey(0);

class _LineIndicator extends DirectIndicator {
  _LineIndicator() : super(key: _key, height: 100, padding: EdgeInsets.zero);

  _LinePaintObject? object;

  @override
  _LinePaintObject createPaintObject() => object = _LinePaintObject();
}

/// 区间取可见蜡烛的 high/low，视区外那根因此可能落在 chart 底边之下。
class _LinePaintObject extends DirectPaintObject<_LineIndicator> with PaintCandleChartMixin<_LineIndicator> {
  @override
  MinMax? computeVisibleMinMax(int start, int end) => klineData.calculateMinmax(start, end);

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {}

  @override
  Size? paintTips(Canvas canvas, {FlexiCandleModel? model, Offset? offset, Rect? tipsRect}) => null;
}

void main() {
  /// 价格随时间上行，平移到最新侧之外，使可见区两侧都还有蜡烛。
  Future<({FlexiKlineController chart, _LinePaintObject object})> arrange(WidgetTester tester) async {
    final indicator = _LineIndicator();
    final scene = ControllerScenario();
    addTearDown(scene.dispose);
    // 每根升幅大于蜡烛高低差, 视区外最旧那根的收盘价低于可见区间的最低价。
    final candles = genRampCandleList(count: 200, high: 3000, slope: 10);
    await scene.initWithData(_spec, candles, subIndicators: [indicator], canvasWidth: 400);
    final chart = scene.controller;
    chart.flushPendingKlineData();
    chart.showSubIndicator(_key);
    chart.onChartMove(Offset(chart.candleActualWidth * 40.5, 0));
    await paintChartFrame(tester, chart);
    final data = chart.klineData;
    expect(data.start, greaterThan(0), reason: '前置条件: 最旧侧有视区外的蜡烛');
    expect(data.end, lessThan(data.length), reason: '前置条件: 最新侧有视区外的蜡烛');
    return (chart: chart, object: indicator.object!);
  }

  const gradient = LinearGradient(colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)]);
  LinePainter lineOf(LineStyle style) => LinePainter(style: () => style);
  AreaPainter fillOf(AreaStyle style) => AreaPainter(style: () => style);

  testWidgets('折线自左向右覆盖可见区及两侧各一根', (tester) async {
    final (:chart, :object) = await arrange(tester);
    final data = chart.klineData;
    final canvas = RecordingCanvas();

    object.paintLineChart(
      canvas,
      start: object.paintStart,
      end: object.paintEnd,
      style: ChartLineStyle.normal,
      line: lineOf(const LineStyle.solid(color: Color(0xFF000000))),
    );

    expect(canvas.countOf(#drawPath), 1, reason: '不传填充时只画折线');
    final line = canvas.pathBounds.single;
    expect(line.left, closeTo(chart.indexToDx(data.start - 1), 1e-3));
    expect(line.right, closeTo(chart.indexToDx(data.end), 1e-3));
  });

  testWidgets('填充区底边下移到视区外更低的那根', (tester) async {
    final (:chart, :object) = await arrange(tester);
    final data = chart.klineData;
    final canvas = RecordingCanvas();
    final oldestDy = object.valueToDy(data[data.start - 1].close);
    expect(oldestDy, greaterThan(object.chartRect.bottom), reason: '前置条件: 视区外那根低于可见区间');

    object.paintLineChart(
      canvas,
      start: object.paintStart,
      end: object.paintEnd,
      style: ChartLineStyle.normal,
      line: lineOf(const LineStyle.solid(color: Color(0xFF000000))),
      fill: fillOf(const AreaStyle(gradient: gradient)),
    );

    expect(canvas.countOf(#drawPath), 2, reason: '填充 + 折线');
    final fill = canvas.pathBounds.first;
    expect(fill.bottom, closeTo(oldestDy, 1e-3));
    expect(fill.left, closeTo(chart.indexToDx(data.start - 1), 1e-3));
    expect(fill.right, closeTo(chart.indexToDx(data.end), 1e-3));
    // 底边是一条水平线: 最新侧 chart 底边之下的点也在填充区内。
    final fillPath = canvas.invocations.firstWhere((i) => i.memberName == #drawPath).positionalArguments[0] as Path;
    final belowBottom = (object.chartRect.bottom + oldestDy) / 2;
    expect(fillPath.contains(Offset(chart.indexToDx(data.end - 1), belowBottom)), isTrue);
  });

  testWidgets('折线越过 chart 顶边时, 渐变铺到最高点: 顶边之上的填充不透明', (tester) async {
    final (:chart, :object) = await arrange(tester);
    final data = chart.klineData;
    final latest = data.latest!.copyWith(high: data.latest!.high + 100, close: data.latest!.high + 100);
    final peakDy = object.valueToDy(latest.close);
    final top = object.chartRect.top;
    expect(peakDy, lessThan(top - 4), reason: '前置条件: 最新点越过 chart 顶边');

    // decal 渐变: 顶部不透明, 超出铺设范围的部分透明。
    const vertical = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
      tileMode: TileMode.decal,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    object.paintLineChart(
      canvas,
      start: data.length - 3,
      end: data.length,
      style: ChartLineStyle.normal,
      line: lineOf(const LineStyle.solid(color: Color(0x00000000))),
      fill: fillOf(const AreaStyle(gradient: vertical)),
      latest: latest,
    );
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);

    // 取最新点左侧一个像素; 最新一根在视区外, 图像要延伸到它的横坐标。
    final x = chart.indexToDx(data.length - 1).floor() - 1;
    final y = (top - 2).floor();
    final alpha = await tester.runAsync(() async {
      final width = x + 2;
      final image = await picture.toImage(width, chart.canvasRect.bottom.ceil());
      final bytes = (await image.toByteData())!;
      image.dispose();
      return bytes.getUint8((y * width + x) * 4 + 3);
    });
    expect(alpha, 255, reason: '顶边之上、折线之下的填充应有颜色');
  });

  testWidgets('涨跌线图: 填充以最新价为底边, 线与填充都按最新价分色', (tester) async {
    final (:chart, :object) = await arrange(tester);
    final data = chart.klineData;
    final canvas = RecordingCanvas();
    final split = object.valueToDy(data.latest!.close);

    object.paintLineChart(
      canvas,
      start: object.paintStart,
      end: object.paintEnd,
      style: ChartLineStyle.updown,
      line: lineOf(const LineStyle.solid(color: Color(0xFF00FF00), belowColor: Color(0xFFFF0000))),
      fill: fillOf(const AreaStyle(gradient: gradient, belowGradient: gradient)),
    );

    final paths = canvas.invocations.where((i) => i.memberName == #drawPath).toList();
    expect(paths, hasLength(2), reason: '填充 + 折线');
    // 价格单调上行, 最新价在全部点之上: 填充区的顶边就是最新价。
    expect(canvas.pathBounds.first.top, closeTo(split, 1e-3));
    expect(canvas.pathBounds.last.left, closeTo(chart.indexToDx(data.start - 1), 1e-3));
    for (final call in paths) {
      expect((call.positionalArguments[1] as Paint).shader, isNotNull, reason: '分色经 shader 一次提交');
    }
  });

  group('latest 代替最新一根', () {
    /// 比全部蜡烛都高的最新一根, 其最高价与收盘价是绘制结果的最上沿。
    FlexiCandleModel raisedLatest(FlexiKlineController chart) {
      final latest = chart.klineData.latest!;
      return latest.copyWith(high: latest.high + 100, close: latest.high + 100);
    }

    testWidgets('折线末点取 latest 的收盘价', (tester) async {
      final (:chart, :object) = await arrange(tester);
      final data = chart.klineData;
      final latest = raisedLatest(chart);
      final canvas = RecordingCanvas();

      object.paintLineChart(
        canvas,
        start: data.length - 3,
        end: data.length,
        style: ChartLineStyle.normal,
        line: lineOf(const LineStyle.solid(color: Color(0xFF000000))),
        latest: latest,
      );

      expect(canvas.pathBounds.single.top, closeTo(object.valueToDy(latest.close), 1e-3));
    });

    testWidgets('柱状蜡烛按 latest 画最新一根', (tester) async {
      final (:chart, :object) = await arrange(tester);
      final data = chart.klineData;
      final latest = raisedLatest(chart);
      final canvas = RecordingCanvas();

      object.paintBarChart(
        canvas,
        start: data.length - 1,
        end: data.length,
        style: ChartBarStyle.allSolid,
        latest: latest,
      );

      final ys = [
        for (final i in canvas.invocations)
          if (i.memberName == #drawRawPoints)
            for (final (k, v) in (i.positionalArguments[1] as List<double>).indexed)
              if (k.isOdd) v,
      ];
      expect(ys, isNotEmpty);
      expect(ys.reduce((a, b) => a < b ? a : b), closeTo(object.valueToDy(latest.high), 1e-3));
    });
  });
}
