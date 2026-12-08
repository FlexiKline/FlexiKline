import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_demo/src/data/models/kline_interval.dart';
import 'package:flexi_kline_demo/src/data/repositories/kline_repository.dart';
import 'package:flexi_kline_demo/src/data/service_locator.dart';
import 'package:flexi_kline_demo/src/presentation/kline/kline_page.dart';
import 'package:flexi_kline_demo/src/presentation/kline/widgets/kline_indicator_bar.dart';
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyRepository implements KlineRepository {
  @override
  Future<List<CandleModel>> fetchCandles({
    required String symbol,
    required KlineInterval interval,
    int? end,
    int limit = 500,
  }) async => [];

  @override
  Stream<List<CandleModel>> subscribeTicks({required String symbol, required KlineInterval interval}) =>
      const Stream.empty();
}

void main() {
  setUp(() => getIt.registerSingleton<KlineRepository>(_EmptyRepository()));
  tearDown(getIt.reset);

  Future<FlexiKlineController> pumpPage(WidgetTester tester) async {
    // 足够宽, 让横向列表一次构建全部指标项。
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: KlinePage()));
    await tester.pump();
    await tester.pump();
    return tester.widget<FlexiKlineWidget>(find.byType(FlexiKlineWidget)).controller;
  }

  Future<void> disposePage(WidgetTester tester) async {
    // 让头部按钮的节流定时器走完。
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  }

  testWidgets('指标栏列出主区与副区可选指标, 初始只打开主区 MA 与副区 VOLMA', (tester) async {
    final controller = await pumpPage(tester);

    expect(find.byType(KlineIndicatorBar), findsOneWidget);
    for (final label in ['VOL', 'MA', 'MAVOL', 'MACD']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // 主区激活集合还含蜡烛, 只看本栏列出的指标。
    expect(controller.mainIndicatorKeys, contains(maIndicatorKey));
    expect(controller.mainIndicatorKeys, isNot(contains(volumeIndicatorKey)));
    expect(controller.subIndicatorKeys.toSet(), {volMaIndicatorKey});

    await disposePage(tester);
  });

  testWidgets('点击指标项切换显隐, 选中项加粗', (tester) async {
    final controller = await pumpPage(tester);
    FontWeight? weightOf(String label) => tester.widget<Text>(find.text(label)).style?.fontWeight;

    expect(weightOf('MA'), FontWeight.bold);
    expect(weightOf('VOL'), FontWeight.normal);

    await tester.tap(find.text('VOL'));
    await tester.pump();
    await tester.pump();
    expect(controller.mainIndicatorKeys, contains(volumeIndicatorKey));
    expect(weightOf('VOL'), FontWeight.bold);

    await tester.tap(find.text('MA'));
    await tester.pump();
    await tester.pump();
    expect(controller.mainIndicatorKeys, isNot(contains(maIndicatorKey)));
    expect(weightOf('MA'), FontWeight.normal);

    await tester.tap(find.text('MACD'));
    await tester.pump();
    await tester.pump();
    expect(controller.subIndicatorKeys, contains(macdIndicatorKey));
    expect(weightOf('MACD'), FontWeight.bold);

    await tester.tap(find.text('MAVOL'));
    await tester.pump();
    await tester.pump();
    expect(controller.subIndicatorKeys, isNot(contains(volMaIndicatorKey)));

    await disposePage(tester);
  });
}
