/// Y 坐标变化后，Draw 与 Cross 图层必须和 Chart 图层用同一套坐标。
library;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/widgets.dart' hide Overlay;
import 'package:flutter_test/flutter_test.dart';

import '../support/support.dart';

const _spec = KlineSpec(symbol: 'Y-SYNC', interval: FlexiTimeInterval(1, TimeUnit.minute));
const _type = FlexiDrawType('sync_line', 2, groupId: 'test');
final _rangeKey = directKey(1);
final _probeKey = directKey(2);

/// 记录最后一次真正画出的纵坐标。
class _RecordingLine extends DrawObject<Overlay> {
  _RecordingLine(super.overlay, super.config);

  double? paintedDy;

  @override
  void draw(DrawContext context, Canvas canvas, Size size) => paintedDy = points.first!.offset.dy;
}

/// 主区子指标：不影响区间，tips 高度可变，并在 Cross 图层绘制时回调。
class _ProbeIndicator extends DirectIndicator {
  _ProbeIndicator() : super(key: _probeKey, height: 100, autoActivate: false, padding: EdgeInsets.zero);

  double tipsHeight = 0;
  void Function(Offset offset)? onCross;

  @override
  DirectPaintObject<DirectIndicator> createPaintObject() => _ProbePaintObject();
}

class _ProbePaintObject extends DirectPaintObject<_ProbeIndicator> {
  @override
  MinMax? computeVisibleMinMax(int start, int end) => null;
  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {}
  @override
  Size? paintTips(Canvas canvas, {FlexiCandleModel? model, Offset? offset, Rect? tipsRect}) {
    final height = indicator.tipsHeight;
    return height > 0 ? Size(tipsRect?.width ?? 0, height) : null;
  }

  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) => indicator.onCross?.call(offset);
}

/// 价格逐根上涨：平移或创新高都会改变可见价格区间。
List<CandleModel> _candles() => genCandleList(
  count: 200,
  ohlc: (i) => (open: 1000 + i * 10, high: 1005 + i * 10, low: 995 + i * 10, close: 1002 + i * 10),
);

class _Scene {
  _Scene(this.chart, this.line, this.probe);

  final FlexiKlineController chart;
  final _RecordingLine line;
  final _ProbeIndicator probe;

  double get lineDrift => (line.paintedDy! - chart.valueToDy(line.points.first!.value)).abs();
}

Future<_Scene> _pump(WidgetTester tester) async {
  late _RecordingLine line;
  final probe = _ProbeIndicator();
  final chart = FlexiKlineController(
    configuration: FakeFlexiKlineConfiguration(
      mainIndicatorDefaultSize: const Size(400, 300),
      enableDraw: true,
      enableStorage: true,
      drawBelowTipsArea: true,
    ),
  );
  chart.registerDrawObjectBuilder(_type, (overlay, config) => line = _RecordingLine(overlay, config));
  chart.switchKlineData(_spec);
  chart.replaceKlineData(_spec, _candles());
  await tester.pumpWidget(
    TestApp(
      home: SizedBox(
        width: 400,
        height: 480,
        child: FlexiKlineWidget(
          controller: chart,
          candle: TestCandleIndicator(visibleMinMaxFromData: true),
          time: TestTimeIndicator(),
          mainIndicators: [
            TestRangeIndicator(key: _rangeKey),
            probe,
          ],
          isTouchDevice: true,
        ),
      ),
    ),
  );
  await pumpUntilChart(tester, () => chart.isMounted && chart.klineData.isNotEmpty, 'chart');
  chart.showMainIndicator(_probeKey);
  await tester.pump();
  chart
    ..startDraw(_type, isInitPointer: false)
    ..onDrawConfirm(const Offset(150, 150))
    ..onDrawUpdate(const Offset(260, 150))
    ..onDrawConfirm(const Offset(260, 150))
    ..exitDraw();
  await tester.pump();
  return _Scene(chart, line, probe);
}

/// 逐帧检查画出的线与当前坐标系的偏差，返回最大值（px）。
Future<double> _maxLineDrift(WidgetTester tester, _Scene scene) async {
  var max = 0.0;
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (scene.lineDrift > max) max = scene.lineDrift;
  }
  return max;
}

void _pushNewHigh(FlexiKlineController chart) {
  final last = _candles().last;
  chart.updateLatestKlineData(_spec, [
    CandleModel(timestamp: last.timestamp, open: last.open, high: 3200, low: last.low, close: 3190, volume: 1000),
  ]);
}

void main() {
  group('Draw 图层', () {
    testWidgets('滑动后手指停住，画线跟随 Y 轴收敛', (tester) async {
      final scene = await _pump(tester);
      final box = tester.renderObject<RenderBox>(find.byKey(const ValueKey('TouchListener')));
      final gesture = await tester.startGesture(box.localToGlobal(const Offset(100, 60)));
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final drift = await _maxLineDrift(tester, scene);
      await gesture.up();
      await disposeChart(tester, scene.chart);
      expect(drift, lessThan(0.5));
    });

    testWidgets('静止时推送新高，画线跟随 Y 轴收敛', (tester) async {
      final scene = await _pump(tester);
      _pushNewHigh(scene.chart);
      final drift = await _maxLineDrift(tester, scene);
      await disposeChart(tester, scene.chart);
      expect(drift, lessThan(0.5));
    });

    testWidgets('显示与隐藏主图指标后，画线跟随新区间', (tester) async {
      final scene = await _pump(tester);
      final valueAtLine = scene.chart.dyToValue(150)!;

      scene.chart.showMainIndicator(_rangeKey);
      final shown = await _maxLineDrift(tester, scene);
      expect(scene.chart.dyToValue(150), isNot(closeTo(valueAtLine, 1)), reason: '前置条件：区间必须变化');

      scene.chart.hideMainIndicator(_rangeKey);
      final hidden = await _maxLineDrift(tester, scene);
      await disposeChart(tester, scene.chart);
      expect(shown, lessThan(0.5));
      expect(hidden, lessThan(0.5));
    });

    /// tips 高度在 Chart 图层绘制中才定下，绘制期不能标记重绘，允许落后一帧。
    testWidgets('主区 tips 高度变化后，画线在下一帧跟随新的 chartRect', (tester) async {
      final scene = await _pump(tester);
      final dy = scene.chart.valueToDy(scene.line.points.first!.value);

      scene.probe.tipsHeight = 40;
      scene.chart.requestRepaint();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final drift = scene.lineDrift;
      final moved = scene.chart.valueToDy(scene.line.points.first!.value) - dy;
      await disposeChart(tester, scene.chart);
      expect(moved.abs(), greaterThan(1), reason: '前置条件：坐标必须变化');
      expect(drift, lessThan(0.5));
    });
  });

  group('Cross 图层', () {
    /// Draw 与 Cross 同层, 画线的重绘会顺带重画十字线, 所以这里不放画线。
    Future<(_Scene, Future<double> Function())> openCross(WidgetTester tester) async {
      final scene = await _pump(tester);
      final chart = scene.chart..removeAllDrawObjects();
      double? paintedValue;
      scene.probe.onCross = (offset) => paintedValue = chart.dyToValue(offset.dy);
      // 避开区间中心: 围绕中心缩放时, 中心处的价格不变。
      chart.onCrossFollow(const Offset(200, 80));
      await tester.pump(const Duration(milliseconds: 16));
      expect(chart.hasDrawOverlay, isFalse);

      /// 逐帧比较画出的标签价格与当前坐标系, 返回最大差值; 前置条件是标签价格必须变化。
      Future<double> maxLabelDiff() async {
        final before = paintedValue!;
        var max = 0.0;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final diff = (paintedValue! - chart.dyToValue(chart.crossOffset!.dy)!).abs();
          if (diff > max) max = diff;
        }
        expect(chart.dyToValue(chart.crossOffset!.dy), isNot(closeTo(before, 1)), reason: '前置条件：价格必须变化');
        return max;
      }

      return (scene, maxLabelDiff);
    }

    testWidgets('推送新高，价格标签跟随 Y 轴收敛', (tester) async {
      final (scene, maxLabelDiff) = await openCross(tester);
      _pushNewHigh(scene.chart);
      final diff = await maxLabelDiff();
      await disposeChart(tester, scene.chart);
      expect(diff, lessThan(0.5));
    });

    testWidgets('显示与隐藏主图指标后，价格标签跟随新区间', (tester) async {
      final (scene, maxLabelDiff) = await openCross(tester);
      scene.chart.showMainIndicator(_rangeKey);
      final shown = await maxLabelDiff();
      scene.chart.hideMainIndicator(_rangeKey);
      final hidden = await maxLabelDiff();
      await disposeChart(tester, scene.chart);
      expect(shown, lessThan(0.5));
      expect(hidden, lessThan(0.5));
    });

    testWidgets('X 轴缩放后，价格标签跟随新区间', (tester) async {
      final (scene, maxLabelDiff) = await openCross(tester);
      scene.chart.onChartScaleTo(0.3);
      final diff = await maxLabelDiff();
      await disposeChart(tester, scene.chart);
      expect(diff, lessThan(0.5));
    });

    testWidgets('Y 轴缩放后，价格标签跟随新区间', (tester) async {
      final (scene, maxLabelDiff) = await openCross(tester);
      final chart = scene.chart..updateGestureConfig((config) => config.copyWith(enableZoom: true));
      // 首次缩放会让 Widget 重建并连带重画全部图层, 从第二次起只靠重绘通知。
      expect(chart.onChartZoomStep(1.5), isTrue);
      await tester.pumpAndSettle();
      expect(chart.onChartZoomStep(2), isTrue);
      final diff = await maxLabelDiff();
      await disposeChart(tester, chart);
      expect(diff, lessThan(0.5));
    });
  });
}
