// Copyright 2024 Andy.Zhao
//
// ignore_for_file: invalid_use_of_protected_member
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

/// [KlineBindingBase.resetPaintResources] 的覆盖范围与触发入口。
///
/// 被测不变量: 主题变化、配置同步、宿主主动调用之后, 每个绘制对象持有的样式取值资源在下一次读取时
/// 重新取值, 范围包括 Controller 自身、主区子对象(蜡烛)、副区与时间轴、detached keepAlive 常驻对象、
/// 列表中的 DrawObject 与正在绘制的 DrawObject。
///
/// 覆盖边界: 只断言资源层的失效与重绘请求; 具体 Painter 取值后的绘制结果由 flexi_painting 的测试守护。
library;

import 'dart:ui' show PictureRecorder;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/widgets.dart' show Canvas, Listenable, Offset, SizedBox;
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

const _spec = KlineSpec(symbol: 'RESET-PAINT', interval: FlexiTimeInterval(1, TimeUnit.minute));
const _keepAliveKey = ComputedIndicatorKey('keep_alive');
const _subKey = ComputedIndicatorKey('sub');

/// 样式取值函数的最小替身: 首次读取时取值并缓存, reset 后下一次读取重新取值。
class _StyleSpy implements PaintResource {
  _StyleSpy(this._resolve);

  final String Function() _resolve;
  String? _style;

  String get style => _style ??= _resolve();

  @override
  void reset() => _style = null;

  @override
  void dispose() {}
}

/// 挂载后的图表与登记在各绘制对象上的 [_StyleSpy]。
class _Chart {
  _Chart(this.controller);

  final FlexiKlineController controller;

  /// 取值函数读取的样式来源。
  String source = 'old';

  final spies = <String, _StyleSpy>{};

  void own(String name, PaintResourceOwner owner) {
    spies[name] = owner.own(_StyleSpy(() => source));
  }

  Map<String, String> read() => spies.map((name, spy) => MapEntry(name, spy.style));
}

/// 记下创建的 PaintObject, 供用例登记资源。
class _CapturingComputedIndicator extends SpyComputedIndicator {
  _CapturingComputedIndicator(ComputedIndicatorKey key, {super.keepAlive}) : super(key: key, log: LifecycleLog());

  SpyComputedPaintObject? object;

  @override
  SpyComputedPaintObject createPaintObject() => object = SpyComputedPaintObject();
}

class _CapturingTimeIndicator extends TestTimeIndicator {
  TimeBasePaintObject? object;

  @override
  TimeBasePaintObject<TimeBaseIndicator> createPaintObject() => object = super.createPaintObject();
}

void main() {
  Future<_Chart> mountChart(WidgetTester tester) async {
    final controller = FlexiKlineController(
      configuration: FakeFlexiKlineConfiguration(enableDraw: true, shareConfigInstance: true),
    );
    registerTestDrawObject(controller);
    final scenario = ControllerScenario(controller: controller);
    final time = _CapturingTimeIndicator();
    final keepAlive = _CapturingComputedIndicator(_keepAliveKey, keepAlive: true);
    final sub = _CapturingComputedIndicator(_subKey);
    await scenario.initWithData(
      _spec,
      genFlatCandleList(),
      canvasWidth: 400,
      candle: TestCandleIndicator(visibleMinMaxFromData: true),
      time: time,
      subIndicators: [keepAlive, sub],
    );
    addTearDown(scenario.dispose);
    controller.flushPendingKlineData();
    controller.paintChart(Canvas(PictureRecorder()), controller.canvasRect.size);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    final chart = _Chart(controller);
    chart.own('binding', controller);
    chart.own('candle', scenario.candle.object!);
    chart.own('time', time.object!);

    controller.showSubIndicator(_subKey);
    chart.own('sub', sub.object!);
    controller.showSubIndicator(_keepAliveKey);
    chart.own('keepAlive', keepAlive.object!);
    controller.hideSubIndicator(_keepAliveKey);
    expect(keepAlive.object!.isDisposed, isFalse, reason: '前置: keepAlive 对象出树进缓存、未释放');
    expect(controller.hasAddedSubIndicator(_keepAliveKey), isFalse);

    final dy = controller.mainRect.center.dy;
    final right = controller.mainRect.right;
    drawTestLine(controller, from: Offset(right - 120, dy), to: Offset(right - 40, dy));
    chart.own('overlay', controller.drawState.object!);
    controller.startDraw(testDrawLineType2, isInitPointer: false);
    expect(controller.drawState.isDrawing, isTrue, reason: '前置: 第二个对象正在绘制、未入列表');
    chart.own('drawing', controller.drawState.object!);

    expect(chart.read().values, everyElement('old'));
    return chart;
  }

  int countNotifies(Listenable listenable, void Function() action) {
    var count = 0;
    void listener() => count++;
    listenable.addListener(listener);
    action();
    listenable.removeListener(listener);
    return count;
  }

  testWidgets('宿主调用 resetPaintResources: 全部绘制对象重新取值, 并请求重绘 Grid、Chart、Draw 图层', (tester) async {
    final chart = await mountChart(tester)
      ..source = 'new';
    final controller = chart.controller;

    final notifies = [
      controller.repaintGridBg,
      controller.repaintChart,
      controller.repaintDraw,
    ].map((listenable) => countNotifies(listenable, controller.resetPaintResources)).toList();

    expect(chart.read(), {for (final name in chart.spies.keys) name: 'new'});
    // Cross 图层只在十字线显示时才重绘, 不在此断言。
    expect(notifies, everyElement(greaterThan(0)));
  });

  testWidgets('主题变化: 全部绘制对象重新取值', (tester) async {
    final chart = await mountChart(tester);
    chart.source = 'new';

    chart.controller.onThemeChanged();

    expect(chart.read(), {for (final name in chart.spies.keys) name: 'new'});
  });

  testWidgets('配置同步: 全部 PaintObject 与 Controller 自身重新取值', (tester) async {
    final chart = await mountChart(tester);
    chart.source = 'new';

    chart.controller.syncFlexiKlineConfig();

    // 同步按存储重建 DrawObject、退出绘制, 旧的 DrawObject 不再被绘制, 不在断言范围内。
    final names = ['binding', 'candle', 'time', 'sub', 'keepAlive'];
    expect({for (final name in names) name: chart.spies[name]!.style}, {for (final name in names) name: 'new'});
  });

  testWidgets('运行期替换全局配置: 全部绘制对象重新取值', (tester) async {
    final chart = await mountChart(tester);
    chart.source = 'new';

    chart.controller.crossConfig = chart.controller.crossConfig.copyWith(spacing: 6);

    expect(chart.read(), {for (final name in chart.spies.keys) name: 'new'});
  });

  testWidgets('DrawObject 换线样式: 该对象重新取值', (tester) async {
    final chart = await mountChart(tester);
    chart.source = 'new';
    final object = chart.controller.drawState.object!;

    object.setDrawLineConfig(object.line);

    expect(chart.spies['drawing']!.style, 'new');
    expect(chart.spies['overlay']!.style, 'old');
  });
}
