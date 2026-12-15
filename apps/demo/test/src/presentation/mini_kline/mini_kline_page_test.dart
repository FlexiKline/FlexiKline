import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_demo/src/data/models/kline_interval.dart';
import 'package:flexi_kline_demo/src/data/repositories/kline_repository.dart';
import 'package:flexi_kline_demo/src/data/service_locator.dart';
import 'package:flexi_kline_demo/src/presentation/mini_kline/mini_kline_page.dart';
import 'package:flexi_kline_demo/src/presentation/mini_kline/widgets/mini_candle_kline_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepository implements KlineRepository {
  @override
  Future<List<CandleModel>> fetchCandles({
    required String symbol,
    required KlineInterval interval,
    int? end,
    int limit = 500,
  }) async => [
    for (var i = 0; i < 100; i++)
      CandleModel(
        timestamp: 1700000000000 + i * interval.milliseconds,
        open: 100.0 + i,
        high: 110.0 + i,
        low: 90.0 + i,
        close: 105.0 + i,
        volume: 1,
      ),
  ];

  @override
  Stream<List<CandleModel>> subscribeTicks({required String symbol, required KlineInterval interval}) =>
      const Stream.empty();
}

void main() {
  setUp(() => getIt.registerSingleton<KlineRepository>(_FakeRepository()));
  tearDown(getIt.reset);

  testWidgets('页面加载小 K 线, 画布高度固定, 页面可上下滚动', (tester) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MiniKlinePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MiniCandleKlineSection), findsOneWidget);
    final chart = tester.widget<FlexiKlineWidget>(find.byType(FlexiKlineWidget));
    expect(chart.controller.mainRect.height, 160);
    chart.controller.flushPendingKlineData();
    expect(chart.controller.klineData.isNotEmpty, isTrue);
    expect(find.byType(Scrollable), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });
}
