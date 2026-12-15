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

/// [CandlePaintObject] 接到 painting 之后的价格标签与批量蜡烛。
///
/// 经 controller 的绘制入口驱动, 断言录制下来的绘制指令与坐标; 命中只调 [CandlePaintObject.handleTap],
/// 不覆盖手势识别与 Widget 坐标转换。
// ignore_for_file: invalid_use_of_protected_member
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Image, Paragraph, PointMode;

import 'package:flexi_formatter/date_time.dart' show TimeUnit;
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/support.dart';

const _spec = KlineSpec(symbol: 'CANDLE-LABEL', interval: FlexiTimeInterval(1, TimeUnit.minute));

Image _arrowOf(RecordingCanvas canvas) =>
    canvas.invocations.singleWhere((i) => i.memberName == #drawImageRect).positionalArguments[0] as Image;

List<Paragraph> _paragraphs(RecordingCanvas canvas) => [
  for (final i in canvas.invocations)
    if (i.memberName == #drawParagraph) i.positionalArguments[0] as Paragraph,
];

/// 涨跌交替: 最新一根上涨, 往历史方向依次跌、涨。
List<CandleModel> _alternating({int count = 200, int latestTimestamp = 12000000}) => genCandleList(
  count: count,
  latestTimestamp: latestTimestamp,
  ohlc: (index) {
    final up = (count - 1 - index).isEven;
    return (open: up ? 100 : 105, high: 110, low: 90, close: up ? 105 : 100);
  },
);

/// [PointMode.lines] 点集里每段的起始下标, 与点集成对给出。
Iterable<(Float32List, int)> _segments(Float32List points) sync* {
  for (var k = 0; k + 3 < points.length; k += 4) {
    yield (points, k);
  }
}

/// 记下创建的 [CandlePaintObject], 供用例读它的几何与标签状态。
class _Candle extends CandleIndicator {
  _Candle({
    super.chartType,
    super.high,
    super.inViewPriceMark,
    super.offViewPriceMark,
    super.moveToInitialDuration,
    super.showCountdown = false,
    super.countdown,
    super.countdownHoldDuration,
    super.intervalChartTypes,
    super.line,
    super.wickWidth,
    super.showLatestPoint,
  });

  late CandlePaintObject object;

  @override
  CandlePaintObject createPaintObject() => object = CandlePaintObject();
}

/// 子类自绘倒计时时经 [CandlePaintObject.resolveCountdown] 取值。
class _CountdownCandle extends _Candle {
  _CountdownCandle({super.showCountdown, super.inViewPriceMark});

  @override
  _CountdownObject createPaintObject() => object = _CountdownObject();
}

class _CountdownObject extends CandlePaintObject {
  ({DateTime end, DateTime now})? latestCountdown() => resolveCountdown(klineData.latest!);
}

/// 复写最新价与倒计时的样式 hook, 换成可辨认的背景色并记下调用次数。
class _StyledCandle extends _Candle {
  _StyledCandle({super.showCountdown, super.inViewPriceMark});

  @override
  _StyledObject createPaintObject() => object = _StyledObject();
}

class _StyledObject extends CandlePaintObject {
  static const latestBg = Color(0xFFFF00FF);
  static const countdownBg = Color(0xFF00FFFF);

  int latestCalls = 0;
  int countdownCalls = 0;

  static LabelStyle _filled(LabelStyle style, Color color) => style.copyWith(
    decoration: ShapeDecoration(color: color, shape: const RoundedRectangleBorder()),
  );

  @override
  LabelStyle inViewPriceLabelStyle(LabelStyle markStyle, {required bool withCountdown, required bool candleColor}) {
    latestCalls++;
    return _filled(markStyle, latestBg);
  }

  @override
  LabelStyle countdownStyle() {
    countdownCalls++;
    return _filled(super.countdownStyle(), countdownBg);
  }
}

/// 在 paint 阶段记下 [PaintContext.latestPriceLabelWidth] 与 [PaintObject.isLatestCandleInView]。
class _Probe extends DirectIndicator {
  _Probe(DirectIndicatorKey key) : super(key: key, height: 60, padding: EdgeInsets.zero, autoActivate: true);

  late _ProbeObject object;

  @override
  DirectPaintObject<DirectIndicator> createPaintObject() => object = _ProbeObject();
}

class _ProbeObject extends DirectPaintObject<_Probe> {
  final seen = <(double, bool)>[];

  @override
  MinMax? computeVisibleMinMax(int start, int end) => null;

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    seen.add((context.latestPriceLabelWidth, isLatestCandleInView));
  }

  @override
  Size? paintTips(Canvas canvas, {FlexiCandleModel? model, Offset? offset, Rect? tipsRect}) => null;
}

/// 覆写最后价内容, 记下收到的价格与颜色。
class _CustomSpanCandle extends _Candle {
  final calls = <(String, Color)>[];

  @override
  CandlePaintObject createPaintObject() => object = _CustomSpanObject(calls);
}

class _CustomSpanObject extends CandlePaintObject {
  _CustomSpanObject(this.calls);

  final List<(String, Color)> calls;

  @override
  InlineSpan buildOffViewPriceSpan(String price, Color color) {
    calls.add((price, color));
    return TextSpan(text: 'custom $price');
  }
}

/// 经 createOffViewPriceLabelPainter 换最后价标签的背景色。
class _CustomLabelCandle extends _Candle {
  @override
  CandlePaintObject createPaintObject() => object = _CustomLabelObject();
}

class _CustomLabelObject extends CandlePaintObject {
  static const background = Color(0xFFABCDEF);

  LabelPainter? created;

  @override
  LabelPainter createOffViewPriceLabelPainter() {
    return created = LabelPainter(
      style: () => const LabelStyle(
        decoration: ShapeDecoration(color: background, shape: RoundedRectangleBorder()),
      ),
    );
  }
}

/// 只换箭头图形, 内容仍走默认的 buildOffViewPriceSpan。
class _CustomArrowCandle extends _Candle {
  @override
  CandlePaintObject createPaintObject() => object = _CustomArrowObject();
}

final class _SquareShape extends IconShape {
  const _SquareShape();

  @override
  void paint(Canvas canvas, Size size, Color color) => canvas.drawRect(Offset.zero & size, Paint()..color = color);
}

class _CustomArrowObject extends CandlePaintObject {
  @override
  ShapeImage createOffViewPriceArrowImage() => ShapeImage(const _SquareShape(), const Size(4, 4));
}

/// 最后价文字色可在测试中途改变的主题, 模拟主题切换。
class _SwitchableTheme extends FakeFlexiKlineTheme {
  Color lastColor = const Color(0xFF5F5F5F);

  @override
  Color get lastPriceColor => lastColor;
}

class _SwitchableConfiguration extends FakeFlexiKlineConfiguration {
  @override
  final _SwitchableTheme theme = _SwitchableTheme();
}

void main() {
  late FlexiKlineController chart;
  late TimeIndicator time;

  Future<CandlePaintObject> mount(
    WidgetTester tester,
    _Candle candle, {
    List<CandleModel>? candles,
    FakeFlexiKlineConfiguration? configuration,
    List<Indicator> mainIndicators = const [],
    List<Indicator> subIndicators = const [],
    DateTime Function()? clock,
  }) async {
    chart = FlexiKlineController(configuration: configuration ?? FakeFlexiKlineConfiguration(), clock: clock);
    addTearDown(chart.dispose);
    chart.switchKlineData(_spec);
    chart.replaceKlineData(_spec, candles ?? _alternating());
    time = TimeIndicator();
    chart.mountIndicators(candle: candle, time: time, mainIndicators: mainIndicators, subIndicators: subIndicators);
    chart.initState();
    chart.setAdaptLayoutMode(width: 400);
    chart.flushPendingKlineData();
    return candle.object;
  }

  Future<RecordingCanvas> paint(WidgetTester tester) async {
    final canvas = RecordingCanvas();
    chart.paintChart(canvas, chart.canvasRect.size);
    await tester.pump();
    return canvas;
  }

  group('intervalChartTypes', () {
    testWidgets('按 key 匹配: 时长相同、key 不同的周期不命中', (tester) async {
      final object = await mount(tester, _Candle(intervalChartTypes: {'line': FlexiChartType.lineNormal}));
      expect(object.resolveChartType(), FlexiChartType.barSolid);
    });

    testWidgets('key 相同时命中', (tester) async {
      final object = await mount(tester, _Candle(intervalChartTypes: {_spec.interval.key: FlexiChartType.lineNormal}));
      expect(object.resolveChartType(), FlexiChartType.lineNormal);
    });

    test('JSON 往返保留 key 与图表类型', () {
      final candle = CandleIndicator(
        intervalChartTypes: {'line': FlexiChartType.lineNormal, '1m': FlexiChartType.barHollow},
      );
      final json = jsonDecode(jsonEncode(candle.toJson())) as Map<String, dynamic>;
      expect(CandleIndicator.fromJson(json).intervalChartTypes, {
        'line': FlexiChartType.lineNormal,
        '1m': FlexiChartType.barHollow,
      });
    });
  });

  group('最后价(最新蜡烛在视区外)', () {
    testWidgets('offViewPriceLabelRect 即绘出的标签矩形, 停在最新价标签区左侧', (tester) async {
      final candle = await mount(tester, _Candle());
      // 首帧标签区宽度为 0, 判定为视区内; 量出最新价宽度后切到最后价。
      await paint(tester);
      final canvas = await paint(tester);

      final size = candle.offViewPriceLabelRect?.size;
      expect(size, isNotNull, reason: '前置条件: 右侧留白不足以放下最新价, 画的是最后价');
      // 最后价有背景色, 装饰的填充走 drawRRect, 其外接矩形即标签 body。
      final body = canvas.rrectBounds.singleWhere((r) => r.size == size);
      final mark = candle.indicator.offViewPriceMark;
      expect(body.right, candle.chartRect.right - chart.latestPriceLabelWidth - mark.spacing);
      expect(candle.offViewPriceLabelRect, body);
    });

    testWidgets('最后价线横穿画板, 在标签处断开', (tester) async {
      final candle = await mount(tester, _Candle());
      // 断开处取上一帧的标签尺寸: 第二帧才画出最后价, 第三帧才断开。
      await paint(tester);
      await paint(tester);
      final canvas = await paint(tester);
      final label = candle.offViewPriceLabelRect!;

      // 最后价线落在标签中线上的线段端点; 蜡烛实体的端点也可能在这条线上, 按两端同高排除竖线。
      bool onLine(double y) => (y - label.center.dy).abs() < 0.5;
      final color = candle.indicator.offViewPriceMark.line
          .toLineStyle(themeColor: chart.theme.markLineColor)!
          .color!
          .toARGB32();
      final xs = <double>[
        for (final i in canvas.invocations)
          if (i.memberName == #drawRawPoints &&
              i.positionalArguments[0] == PointMode.lines &&
              (i.positionalArguments[2] as Paint).color.toARGB32() == color)
            for (final (p, k) in _segments(i.positionalArguments[1] as Float32List))
              if (onLine(p[k + 1]) && onLine(p[k + 3])) ...[p[k], p[k + 2]],
      ];
      expect(xs, isNotEmpty, reason: '前置条件: 画了最后价线');
      expect(xs.reduce(math.min), lessThan(label.left));
      expect(xs.reduce(math.max), greaterThan(label.right));
      expect(xs.where((x) => x > label.left + 0.5 && x < label.right - 0.5), isEmpty, reason: '标签内不画线');
    });

    testWidgets('关闭 offViewPriceMark 后不再画最后价, 也不再命中', (tester) async {
      final shown = _Candle();
      final candle = await mount(tester, shown);
      await paint(tester);
      await paint(tester);
      final hit = candle.offViewPriceLabelRect!;

      final hidden = _Candle(offViewPriceMark: shown.offViewPriceMark.copyWith(show: false));
      chart.updateIndicators(
        oldCandle: shown,
        newCandle: hidden,
        oldTime: time,
        newTime: time,
        oldMainIndicators: const [],
        newMainIndicators: const [],
        oldSubIndicators: const [],
        newSubIndicators: const [],
      );
      await paint(tester);

      expect(candle.offViewPriceLabelRect, isNull);
      expect(candle.handleTap(hit.center), isFalse);
    });

    testWidgets('展开中不画最新价与最后价, 也不留下命中区', (tester) async {
      const otherSpec = KlineSpec(symbol: 'CANDLE-LABEL-OTHER', interval: FlexiTimeInterval(1, TimeUnit.minute));
      final candle = await mount(tester, _StyledCandle()) as _StyledObject;
      chart.settingConfig = const SettingConfig(
        reveal: RevealConfig(enabled: true, trigger: RevealTrigger.specFirstLoad),
      );

      await paint(tester);
      expect(candle.isRevealing, isTrue, reason: '前提: 首次加载展开');
      expect(candle.latestCalls, 0, reason: '展开中不画最新价');

      await tester.pumpAndSettle();
      await paint(tester);
      await paint(tester);
      expect(candle.latestCalls, greaterThan(0), reason: '展开结束后画最新价');
      final hit = candle.offViewPriceLabelRect!;

      chart
        ..switchKlineData(otherSpec)
        ..replaceKlineData(otherSpec, _alternating())
        ..flushPendingKlineData();
      await paint(tester);
      expect(candle.isRevealing, isTrue, reason: '前提: 新 spec 首次加载展开');
      expect(candle.offViewPriceLabelRect, isNull);
      expect(candle.handleTap(hit.center), isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('handleTap: 命中标签回到初始位置, 标签外不消费', (tester) async {
      final candle = await mount(tester, _Candle());
      await paint(tester);
      await paint(tester);
      final hit = candle.offViewPriceLabelRect!;
      final margin = candle.indicator.offViewPriceMark.hitTestMargin;

      expect(candle.handleTap(hit.center), isTrue);
      expect(candle.handleTap(hit.topLeft.translate(-margin + 1, -margin + 1)), isTrue, reason: 'hitTestMargin 内');
      expect(candle.handleTap(hit.topLeft.translate(-margin - 1, 0)), isFalse);
      expect(candle.handleTap(Offset(hit.left, hit.bottom + margin + 1)), isFalse);
    });

    for (final (ms, expected) in [(null, null), (0, Duration.zero), (180, const Duration(milliseconds: 180))]) {
      testWidgets('handleTap: moveToInitialDuration=$ms 时回位时长为 $expected', (tester) async {
        final candle = await mount(tester, _Candle(moveToInitialDuration: ms));
        await paint(tester);
        await paint(tester);
        final durations = <Duration?>[];
        chart.moveToPositionCallback = (begin, end, {duration}) async {
          durations.add(duration);
          return true;
        };

        expect(candle.handleTap(candle.offViewPriceLabelRect!.center), isTrue);
        expect(durations, [expected]);
      });
    }

    test('moveToInitialDuration: JSON 往返保留取值, 缺省键读作 null', () {
      final json = jsonDecode(jsonEncode(CandleIndicator(moveToInitialDuration: 180).toJson())) as Map<String, dynamic>;
      expect(CandleIndicator.fromJson(json).moveToInitialDuration, 180);
      expect(CandleIndicator.fromJson(json..remove('moveToInitialDuration')).moveToInitialDuration, isNull);
    });

    testWidgets('箭头画成默认三角图片, 落在价格文字右侧、标签内', (tester) async {
      final candle = await mount(tester, _Candle());
      await paint(tester);
      final canvas = await paint(tester);

      final arrow = canvas.imageDstRects.single;
      expect(arrow.size, const Size(5, 6));
      final label = candle.offViewPriceLabelRect!;
      expect(label.contains(arrow.topLeft) && label.contains(arrow.bottomRight), isTrue);
      expect(arrow.left, greaterThan(label.left + label.width / 2), reason: '箭头在文字之后');
    });

    testWidgets('同色时跨帧复用同一张图, 主题换色后换新图, 旧图随标签的排版缓存一起释放', (tester) async {
      final configuration = _SwitchableConfiguration();
      final candle = await mount(tester, _Candle(), configuration: configuration);
      await paint(tester);

      final first = _arrowOf(await paint(tester));
      expect(_arrowOf(await paint(tester)), same(first));

      // close 与 precision 不变, 只有文字色变: 箭头须换成新颜色的图。
      configuration.theme.lastColor = const Color(0xFFFF0000);
      chart.onThemeChanged();
      final second = _arrowOf(await paint(tester));
      expect(second, isNot(same(first)));
      expect(first.debugDisposed, isTrue, reason: '主题变化同时 reset 标签与箭头, 不再有 span 引用旧图');

      candle.dispose();
      expect(second.debugDisposed, isTrue);
    });

    testWidgets('PaintObject 销毁时释放箭头图', (tester) async {
      final candle = await mount(tester, _Candle());
      await paint(tester);
      final image = _arrowOf(await paint(tester));
      expect(image.debugDisposed, isFalse);

      candle.dispose();
      expect(image.debugDisposed, isTrue);
    });

    testWidgets('子类覆写 createOffViewPriceArrowImage 换箭头图形, 并随 PaintObject 释放', (tester) async {
      final candle = await mount(tester, _CustomArrowCandle());
      await paint(tester);
      final canvas = await paint(tester);

      expect(canvas.imageDstRects.single.size, const Size(4, 4));
      final image = _arrowOf(canvas);
      candle.dispose();
      expect(image.debugDisposed, isTrue, reason: '覆写的资源也经 own() 登记');
    });

    testWidgets('子类覆写 createOffViewPriceLabelPainter 换最后价标签样式, 基类绘制入口用它', (tester) async {
      final candle = await mount(tester, _CustomLabelCandle());
      await paint(tester);
      final canvas = await paint(tester);

      expect(candle.offViewPriceLabelRect, isNotNull, reason: '前置条件: 画的是最后价');
      expect(identical(candle.offViewPriceLabelPainter, (candle as _CustomLabelObject).created), isTrue);
      final fills = {
        for (final i in canvas.invocations)
          for (final arg in i.positionalArguments)
            if (arg is Paint) arg.color.toARGB32(),
      };
      expect(fills, contains(_CustomLabelObject.background.toARGB32()));
    });

    testWidgets('子类覆写 buildOffViewPriceSpan 替换最后价内容', (tester) async {
      final indicator = _CustomSpanCandle();
      final candle = await mount(tester, indicator);
      await paint(tester);
      final canvas = await paint(tester);

      expect(indicator.calls, hasLength(1), reason: '第二帧 (close, precision) 未变, 命中缓存不重建');
      final (price, color) = indicator.calls.single;
      expect(price, isNotEmpty);
      expect(color, FakeFlexiKlineTheme().lastPriceColor);
      expect(canvas.imageDstRects, isEmpty, reason: '覆写后不再画默认箭头');
      expect(candle.offViewPriceLabelRect, isNotNull);
    });

    testWidgets('第二帧价格不变时复用 Paragraph', (tester) async {
      await mount(tester, _Candle());
      await paint(tester);
      final first = _paragraphs(await paint(tester));
      final second = _paragraphs(await paint(tester));
      expect(second, orderedEquals(first));
    });
  });

  group('最新价与倒计时(最新蜡烛在视区内)', () {
    /// 缩小最新价字号, 让 80px 的右侧留白放得下它, 停在视区内分支。
    _Candle smallLatest() {
      final mark = CandleIndicator().inViewPriceMark;
      return _Candle(
        showCountdown: true,
        inViewPriceMark: mark.copyWith(text: mark.text.copyWith(style: const TextStyle(fontSize: 6, height: 1))),
      );
    }

    /// 最新蜡烛的下次更新落在一分钟之后, 倒计时可见。
    List<CandleModel> live() {
      final now = DateTime.now().millisecondsSinceEpoch;
      return _alternating(latestTimestamp: now - now % 60000);
    }

    group('到期后(countdownHoldDuration)', () {
      /// 最新蜡烛(1m)下次更新之后 [elapsed] 的可推进时钟。
      late DateTime clockNow;
      DateTime Function() afterExpiry(Duration elapsed) {
        final latestTs = _alternating().map((c) => c.ts).reduce(math.max);
        clockNow = DateTime.fromMillisecondsSinceEpoch(latestTs + 60000 + elapsed.inMilliseconds);
        return () => clockNow;
      }

      /// 贴右缘的标签填充块: 最新价一块, 有倒计时再加一块。
      int labelCount(CandlePaintObject candle, RecordingCanvas canvas) {
        final right = candle.chartRect.right - candle.indicator.inViewPriceMark.spacing;
        return canvas.rrectBounds.where((r) => (r.right - right).abs() < 0.01).length;
      }

      testWidgets('保留期内倒计时停在 00:00, 跨秒复用同一段文本', (tester) async {
        final candle = await mount(tester, smallLatest(), clock: afterExpiry(const Duration(seconds: 2)));
        final first = await paint(tester);
        expect(candle.offViewPriceLabelRect, isNull, reason: '前置条件: 停在视区内分支');
        expect(labelCount(candle, first), 2);

        clockNow = clockNow.add(const Duration(seconds: 3));
        final second = await paint(tester);
        expect(labelCount(candle, second), 2);
        expect(_paragraphs(second), orderedEquals(_paragraphs(first)), reason: '剩余整秒数一直是 0');
      });

      testWidgets('超过保留期仍无新蜡烛: 倒计时隐藏', (tester) async {
        final candle = await mount(tester, smallLatest(), clock: afterExpiry(const Duration(seconds: 10)));
        final canvas = await paint(tester);
        expect(candle.offViewPriceLabelRect, isNull, reason: '前置条件: 停在视区内分支');
        expect(labelCount(candle, canvas), 1);
      });

      testWidgets('子类用 resolveCountdown 取值: 到期前为当前时间, 保留期内固定为终点, 之后为 null', (tester) async {
        final base = smallLatest();
        final object =
            await mount(
                  tester,
                  _CountdownCandle(showCountdown: true, inViewPriceMark: base.inViewPriceMark),
                  clock: afterExpiry(const Duration(seconds: -5)),
                )
                as _CountdownObject;
        final end = clockNow.add(const Duration(seconds: 5));
        expect(object.latestCountdown(), (end: end, now: clockNow));

        clockNow = end.add(const Duration(seconds: 3));
        expect(object.latestCountdown(), (end: end, now: end));

        clockNow = end.add(const Duration(seconds: 10));
        expect(object.latestCountdown(), isNull);
      });

      testWidgets('countdownHoldDuration 为 0: 到期即隐藏', (tester) async {
        final base = smallLatest();
        final candle = await mount(
          tester,
          _Candle(showCountdown: true, inViewPriceMark: base.inViewPriceMark, countdownHoldDuration: 0),
          clock: afterExpiry(Duration.zero),
        );
        final canvas = await paint(tester);
        expect(candle.offViewPriceLabelRect, isNull, reason: '前置条件: 停在视区内分支');
        expect(labelCount(candle, canvas), 1);
      });
    });

    testWidgets('倒计时贴在最新价正下方, 两者同宽且取较宽者, 倒计时不截断', (tester) async {
      final base = smallLatest();
      final wideCountdown = _Candle(
        showCountdown: true,
        inViewPriceMark: base.inViewPriceMark,
        countdown: base.countdown.copyWith(style: const TextStyle(fontSize: 12, height: 1)),
      );
      final candle = await mount(tester, wideCountdown, candles: live());
      final canvas = await paint(tester);
      expect(candle.offViewPriceLabelRect, isNull, reason: '前置条件: 停在视区内分支');

      final width = chart.latestPriceLabelWidth - candle.indicator.inViewPriceMark.spacing;
      final right = candle.chartRect.right - candle.indicator.inViewPriceMark.spacing;
      final labels = canvas.rrectBounds.where((r) => (r.right - right).abs() < 0.01 && r.width == width);
      expect(labels, hasLength(2), reason: '最新价与倒计时两块填充');
      final [latest, countdown] = labels.toList();
      expect(countdown.top, latest.bottom);
      expect(countdown.left, latest.left);

      // 居中对齐的 Paragraph 落点在标签矩形外, 按绘制顺序取 overlay 最后两段。
      final [..., latestText, countdownText] = _paragraphs(canvas);
      final latestPadding = candle.indicator.inViewPriceMark.text.padding?.horizontal ?? 0;
      expect(
        countdownText.longestLine,
        greaterThan(latestText.longestLine + latestPadding),
        reason: '前置条件: 倒计时(无 padding)比最新价整块更宽',
      );
      expect(countdownText.didExceedMaxLines, isFalse);
    });

    testWidgets('倒计时按 controller 的 clock 计算, 不读本地时间', (tester) async {
      /// 贴右、与最新价标签区同宽的填充块: 只有最新价时 1 块, 带倒计时 2 块。
      int labelCount(RecordingCanvas canvas, CandlePaintObject candle) {
        final spacing = candle.indicator.inViewPriceMark.spacing;
        final width = chart.latestPriceLabelWidth - spacing;
        final right = candle.chartRect.right - spacing;
        return canvas.rrectBounds.where((r) => (r.right - right).abs() < 0.01 && r.width == width).length;
      }

      // 最新蜡烛开盘于 1970 年, 按本地时间早已过期; clock 停在开盘后 30 秒, 倒计时应可见。
      final candles = _alternating();
      final latestTs = candles.map((c) => c.ts).reduce(math.max);
      final candle = await mount(
        tester,
        smallLatest(),
        candles: candles,
        clock: () => DateTime.fromMillisecondsSinceEpoch(latestTs + 30000),
      );
      final canvas = await paint(tester);
      expect(candle.offViewPriceLabelRect, isNull, reason: '前置条件: 停在视区内分支');
      expect(labelCount(canvas, candle), 2);

      final local = await mount(tester, smallLatest(), candles: candles);
      expect(labelCount(await paint(tester), local), 1, reason: '未传 clock 时按本地时间, 倒计时已过期');
    });

    testWidgets('倒计时派生下圆角与边框色时保留边框渐变', (tester) async {
      final base = smallLatest();
      final candle = _Candle(
        showCountdown: true,
        inViewPriceMark: base.inViewPriceMark,
        countdown: base.countdown.copyWith(
          border: const BorderSide(width: 1),
          borderGradient: const GradientConfig(colors: [Color(0xFF00FF00), Color(0xFF0000FF)]),
        ),
      );
      await mount(tester, candle, candles: live());
      final canvas = await paint(tester);

      final strokes = canvas.invocations.where(
        (i) => i.memberName == #drawDRRect && (i.positionalArguments[2] as Paint).shader != null,
      );
      expect(strokes, hasLength(1), reason: '只有倒计时配了边框渐变');
    });

    testWidgets('子类复写 inViewPriceLabelStyle 与 countdownStyle: 用复写的样式, 跨帧只取值一次', (tester) async {
      final base = smallLatest();
      final candle = _StyledCandle(showCountdown: true, inViewPriceMark: base.inViewPriceMark);
      final object = await mount(tester, candle, candles: live()) as _StyledObject;
      await paint(tester);
      final canvas = await paint(tester);
      expect(object.offViewPriceLabelRect, isNull, reason: '前置条件: 停在视区内分支');

      final fills = {
        for (final i in canvas.invocations)
          for (final arg in i.positionalArguments)
            if (arg is Paint) arg.color,
      };
      expect(fills, containsAll([_StyledObject.latestBg, _StyledObject.countdownBg]));
      expect(object.latestCalls, 1);
      expect(object.countdownCalls, 1);
    });

    testWidgets('同一秒内的第二帧, 最新价与倒计时都复用 Paragraph', (tester) async {
      await mount(tester, smallLatest(), candles: live());
      await paint(tester);
      // 倒计时以剩余整秒为 key: 两帧跨过秒边界时它理应重建, 重试到两帧落在同一秒。
      for (var attempt = 0; ; attempt++) {
        final before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final first = _paragraphs(await paint(tester));
        final second = _paragraphs(await paint(tester));
        if (DateTime.now().millisecondsSinceEpoch ~/ 1000 != before && attempt < 3) continue;
        expect(second, orderedEquals(first));
        break;
      }
    });
  });

  group('倒计时定时器', () {
    /// 缩小最新价字号, 让最新价停在视区内分支。
    MarkConfig smallMark() {
      final mark = CandleIndicator().inViewPriceMark;
      return mark.copyWith(text: mark.text.copyWith(style: const TextStyle(fontSize: 6, height: 1)));
    }

    /// 之后 [Listenable] 每次通知计一次重画。
    int Function() countRepaints() {
      var count = 0;
      void listener() => count++;
      chart.repaintChart.addListener(listener);
      addTearDown(() => chart.repaintChart.removeListener(listener));
      return () => count;
    }

    testWidgets('最新蜡烛在视区内: 按 clock 对齐到下一个整秒重画', (tester) async {
      // clock 停在某秒的 250ms 处, 每次都应在 750ms 后触发。
      final candle = await mount(
        tester,
        _Candle(showCountdown: true, inViewPriceMark: smallMark()),
        clock: () => DateTime.fromMillisecondsSinceEpoch(1000000250),
      );
      await paint(tester);
      expect(candle.isLatestCandleInView, isTrue, reason: '前置条件: 最新蜡烛在视区内');
      final repaints = countRepaints();

      await tester.pump(const Duration(milliseconds: 740));
      expect(repaints(), 0);
      await tester.pump(const Duration(milliseconds: 20));
      expect(repaints(), 1);
      await tester.pump(const Duration(milliseconds: 750));
      expect(repaints(), 2);
    });

    testWidgets('不画最新价标签(倒计时随之不画): 不重画', (tester) async {
      final candle = await mount(
        tester,
        _Candle(showCountdown: true, inViewPriceMark: smallMark().copyWith(show: false)),
      );
      await paint(tester);
      expect(candle.isLatestCandleInView, isTrue, reason: '前置条件: 最新蜡烛在视区内');
      final repaints = countRepaints();

      await tester.pump(const Duration(seconds: 3));
      expect(repaints(), 0);
    });

    testWidgets('最新蜡烛在视区外: 不重画', (tester) async {
      final candle = await mount(tester, _Candle(showCountdown: true));
      // 首帧标签区宽度为 0, 判定为视区内; 量出最新价宽度后切到最后价。
      await paint(tester);
      await paint(tester);
      expect(candle.isLatestCandleInView, isFalse, reason: '前置条件: 最新蜡烛在视区外');
      final repaints = countRepaints();

      await tester.pump(const Duration(seconds: 3));
      expect(repaints(), 0);
    });

    testWidgets('showCountdown 关闭时不计时, 开启后每秒重画, 再关闭后停止', (tester) async {
      final off = _Candle(inViewPriceMark: smallMark());
      // clock 停在整秒上, 每次都在 1 秒后触发。
      final candle = await mount(tester, off, clock: () => DateTime.fromMillisecondsSinceEpoch(1000000000));
      await paint(tester);
      expect(candle.isLatestCandleInView, isTrue, reason: '前置条件: 最新蜡烛在视区内');
      final repaints = countRepaints();

      await tester.pump(const Duration(seconds: 3));
      expect(repaints(), 0);

      void update(_Candle oldCandle, _Candle newCandle) => chart.updateIndicators(
        oldCandle: oldCandle,
        newCandle: newCandle,
        oldTime: time,
        newTime: time,
        oldMainIndicators: const [],
        newMainIndicators: const [],
        oldSubIndicators: const [],
        newSubIndicators: const [],
      );

      final on = _Candle(showCountdown: true, inViewPriceMark: smallMark());
      update(off, on);
      final afterOn = repaints();
      await tester.pump(const Duration(seconds: 3));
      expect(repaints() - afterOn, 3);

      update(on, _Candle(inViewPriceMark: smallMark()));
      final afterOff = repaints();
      await tester.pump(const Duration(seconds: 3));
      expect(repaints(), afterOff);
    });
  });

  group('最新价标签区宽度(PaintContext.latestPriceLabelWidth)', () {
    testWidgets('主区与副区指标读到蜡烛最近一次绘制的宽度', (tester) async {
      final main = _Probe(const DirectIndicatorKey('probe-main'));
      final sub = _Probe(const DirectIndicatorKey('probe-sub'));
      await mount(tester, _Candle(), mainIndicators: [main], subIndicators: [sub]);
      await paint(tester);
      final width = chart.latestPriceLabelWidth;
      expect(width, greaterThan(0), reason: '前置条件: 首帧画了最新价');

      main.object.seen.clear();
      sub.object.seen.clear();
      await paint(tester);
      expect(main.object.seen, [(width, false)]);
      expect(sub.object.seen, [(width, false)]);
    });
  });

  group('批量蜡烛', () {
    /// 蜡烛影线与实体的批量绘制, 按线宽认: 网格线与最新价虚线也走 drawRawPoints, 不计入。
    List<Invocation> rawPoints(RecordingCanvas canvas) {
      final widths = {CandleIndicator().wickWidth, chart.candleWidth};
      return canvas.invocations
          .where(
            (i) => i.memberName == #drawRawPoints && widths.contains((i.positionalArguments[2] as Paint).strokeWidth),
          )
          .toList();
    }

    testWidgets('实心: 涨跌影线与实体共 4 次 drawRawPoints, 实体线宽为 candleWidth、端帽 butt', (tester) async {
      final candle = await mount(tester, _Candle(chartType: FlexiChartType.barSolid));
      final canvas = await paint(tester);

      final calls = rawPoints(canvas);
      expect(calls, hasLength(4));
      final widths = [for (final c in calls) (c.positionalArguments[2] as Paint).strokeWidth];
      final line = CandleIndicator().wickWidth;
      expect(widths, [line, line, chart.candleWidth, chart.candleWidth], reason: '先画两色影线, 再画两色实体');
      final bodyLines = canvas.invocations.where(
        (i) => i.memberName == #drawLine && (i.positionalArguments[2] as Paint).strokeWidth == chart.candleWidth,
      );
      expect(bodyLines, isEmpty, reason: '实体不再逐根 drawLine');
      for (final call in calls) {
        expect(call.positionalArguments[0], PointMode.lines);
      }
      final drawn = candle.paintEnd - candle.paintStart;
      final bodies = calls.where((c) => (c.positionalArguments[2] as Paint).strokeWidth == chart.candleWidth).toList();
      expect(bodies, hasLength(2), reason: '涨跌实体各一批');
      final bodySegments = bodies.fold<int>(0, (n, c) => n + (c.positionalArguments[1] as Float32List).length ~/ 4);
      expect(bodySegments, drawn, reason: '绘制区间内每根蜡烛一段实体');
      for (final body in bodies) {
        final paint = body.positionalArguments[2] as Paint;
        expect(paint.strokeCap, StrokeCap.butt);
        expect(paint.strokeWidth, chart.candleWidth);
      }

      // 最新一根(上涨)的实体: 从 open 到 close, x 在蜡烛中心。在批量点集里按 x 定位最新根那一段。
      final latest = chart.klineData.latest!;
      final dx = chart.indexToDx(chart.klineData.length - 1);
      Float32List? latestSeg;
      int? latestBase;
      for (final body in bodies) {
        final pts = body.positionalArguments[1] as Float32List;
        for (var b = 0; b < pts.length; b += 4) {
          if ((pts[b] - dx).abs() < 1e-3) {
            latestSeg = pts;
            latestBase = b;
          }
        }
      }
      expect(latestSeg, isNotNull, reason: '最新根实体必须被画出');
      expect(latestSeg![latestBase! + 1], closeTo(candle.valueToDy(latest.open), 1e-3));
      expect(latestSeg[latestBase + 3], closeTo(candle.valueToDy(latest.close), 1e-3));
    });

    testWidgets('空心: 影线批量, 实体按涨跌各一条 Path 用空心画笔描边', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barHollow));
      final canvas = await paint(tester);

      final wicks = rawPoints(canvas);
      expect(wicks, hasLength(2), reason: '只有涨跌两批影线');
      // 只认画笔: Path 跨帧复用, 画完即 reset, 录制下来的实例此时已经清空。
      final hollow = canvas.invocations
          .where((i) => i.memberName == #drawPath)
          .where(
            (i) => (i.positionalArguments[1] as Paint).strokeWidth == CandleIndicator().wickWidth,
          )
          .toList();
      expect(hollow, hasLength(2));
      final calls = canvas.invocations;
      expect(
        calls.indexOf(hollow.first),
        greaterThan(calls.indexOf(wicks.last)),
        reason: '空心边框画在两色影线之上',
      );
      final colors = {for (final i in hollow) (i.positionalArguments[1] as Paint).color.toARGB32()};
      expect(colors, {chart.theme.longColor.toARGB32(), chart.theme.shortColor.toARGB32()});
    });

    /// 本帧所有 drawRawPoints 与 drawPath 的画笔线宽, 按调用顺序。
    List<double> strokeWidths(RecordingCanvas canvas) => [
      for (final i in canvas.invocations)
        if (i.memberName == #drawRawPoints)
          (i.positionalArguments[2] as Paint).strokeWidth
        else if (i.memberName == #drawPath)
          (i.positionalArguments[1] as Paint).strokeWidth,
    ];

    testWidgets('空心: 影线取 wickWidth, 边框固定 1', (tester) async {
      const width = 1.5;
      await mount(tester, _Candle(chartType: FlexiChartType.barHollow, wickWidth: width));
      final canvas = await paint(tester);

      final strokes = strokeWidths(canvas);
      expect(strokes.where((w) => w == width), hasLength(2), reason: '涨跌影线各一批');
      expect(strokes.where((w) => w == 1), hasLength(2), reason: '涨跌空心边框各一条 Path, 不随 wickWidth');
    });

    testWidgets('影线宽度不超过蜡烛宽度的一半, 窄蜡烛的影线比实体细', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barSolid, wickWidth: 4));
      chart.onChartScaleTo(3 / chart.candleWidth);
      final canvas = await paint(tester);

      final strokes = strokeWidths(canvas);
      expect(chart.candleWidth, 3, reason: '前置条件: 蜡烛宽度已生效');
      expect(strokes.where((w) => w == 1.5), hasLength(2), reason: '涨跌影线各一批, 取 candleWidth 的一半而非 wickWidth');
      expect(strokes.where((w) => w == 3), hasLength(2), reason: '涨跌实体各一批, 线宽仍是 candleWidth');
      expect(strokes, isNot(contains(4)));
    });

    testWidgets('空心: 最小宽度下实体的边框仍有宽度, 不退化成与影线重合的一条线', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barHollow), candles: _alternating(count: 1));
      chart.onChartScaleTo(1 / chart.candleWidth);
      final canvas = _PathBoundsCanvas();
      chart.paintChart(canvas, chart.canvasRect.size);

      expect(chart.candleWidth, 1, reason: '前置条件: 已缩到最小宽度');
      expect(canvas.pathWidths, isNotEmpty);
      expect(canvas.pathWidths.where((w) => w > 0), isNotEmpty, reason: '实体矩形宽度不为 0');
    });

    testWidgets('空心: 边框外沿与实心实体等宽, 不随间距变窄', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barHollow), candles: _alternating(count: 1));
      chart.onChartScaleTo(14 / chart.candleWidth);
      final canvas = _PathBoundsCanvas();
      chart.paintChart(canvas, chart.canvasRect.size);

      expect(chart.candleWidth, 14, reason: '前置条件: 间距按宽度派生, 此时为 2');
      expect(canvas.pathWidths, isNotEmpty);
      expect(canvas.pathWidths.first, 13, reason: '边框中线宽 = candleWidth - 边框线宽, 外沿 = candleWidth');
    });

    testWidgets('OHLC: 开收短线各伸出 candleWidth 的一半, 相邻两根之间留有间距', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barOhlc), candles: _alternating(count: 1));
      chart.onChartScaleTo(14 / chart.candleWidth);
      final canvas = await paint(tester);

      expect(chart.candleWidth, 14, reason: '前置条件: 间距按宽度派生, 此时为 2');
      final xs = [
        for (final i in canvas.invocations)
          if (i.memberName == #drawRawPoints && (i.positionalArguments[2] as Paint).strokeWidth == 1)
            for (final (k, v) in (i.positionalArguments[1] as Float32List).indexed)
              if (k.isEven) v,
      ];
      final dx = chart.indexToDx(0);
      expect(xs.reduce(math.min), closeTo(dx - 7, 1e-3), reason: '开盘短线向左伸出 candleWidth / 2');
      expect(xs.reduce(math.max), closeTo(dx + 7, 1e-3), reason: '收盘短线向右伸出 candleWidth / 2');
    });

    testWidgets('OHLC 不读 wickWidth, 竖线与开收短线固定 1', (tester) async {
      final candle = await mount(tester, _Candle(chartType: FlexiChartType.barOhlc, wickWidth: 4));
      chart.onChartScaleTo(3 / chart.candleWidth);
      final canvas = await paint(tester);

      final calls = canvas.invocations
          .where((i) => i.memberName == #drawRawPoints && (i.positionalArguments[2] as Paint).strokeWidth == 1)
          .toList();
      expect(calls, hasLength(2), reason: '涨跌各一批');
      final segments = calls.fold<int>(0, (n, c) => n + (c.positionalArguments[1] as Float32List).length ~/ 4);
      expect(segments, (candle.paintEnd - candle.paintStart) * 3);
      expect(strokeWidths(canvas), isNot(contains(4)));
    });

    testWidgets('wickWidth 为 0: 实心只画实体, 不画影线', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barSolid, wickWidth: 0));
      final canvas = await paint(tester);

      final strokes = strokeWidths(canvas);
      expect(strokes, isNot(contains(0)), reason: '线宽 0 是 hairline, 不能交给画笔');
      expect(strokes.where((w) => w == chart.candleWidth), hasLength(2), reason: '涨跌实体各一批');
      expect(strokes.where((w) => w == 1), isEmpty, reason: '不画影线');
    });

    testWidgets('wickWidth 为 0: 空心只画边框, 不画影线', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.barHollow, wickWidth: 0));
      final canvas = await paint(tester);

      final strokes = strokeWidths(canvas);
      expect(strokes, isNot(contains(0)), reason: '线宽 0 是 hairline, 不能交给画笔');
      final borders = canvas.invocations.where((i) => i.memberName == #drawPath);
      expect(borders, hasLength(2), reason: '涨跌空心边框各一条 Path, 线宽固定 1');
      expect(borders.every((i) => (i.positionalArguments[1] as Paint).strokeWidth == 1), isTrue);
      final wicks = canvas.invocations.where(
        (i) => i.memberName == #drawRawPoints && (i.positionalArguments[2] as Paint).strokeWidth == 1,
      );
      expect(wicks, isEmpty, reason: '不画影线');
    });

    testWidgets('OHLC: 每根三段(影线 + 开盘左短线 + 收盘右短线), 按涨跌两批', (tester) async {
      final candle = await mount(tester, _Candle(chartType: FlexiChartType.barOhlc));
      final canvas = await paint(tester);

      final calls = rawPoints(canvas);
      expect(calls, hasLength(2));
      final drawn = candle.paintEnd - candle.paintStart;
      final segments = calls.fold<int>(0, (n, c) => n + (c.positionalArguments[1] as Float32List).length ~/ 4);
      expect(segments, drawn * 3);
    });
  });

  group('线条渐变', () {
    const gradient = GradientConfig(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      startAlpha: 1,
      endAlpha: 0.2,
    );

    /// 与蜡烛、网格线都不同的线宽, 用来从录制里认出被测的线。
    const width = 2.5;
    const line = PaintConfig(color: Color(0xFF2962FF), strokeWidth: width);

    Future<List<Shader?>> shadersOf(WidgetTester tester, Rect clip) async {
      final canvas = _ShaderCanvas()..clip = clip;
      chart.paintChart(canvas, chart.canvasRect.size);
      await tester.pump();
      return [
        for (final s in canvas.strokes)
          if (s.width == width) s.shader,
      ];
    }

    testWidgets('最新价线的渐变铺在主区上: 裁剪区变化时复用同一个 shader', (tester) async {
      final mark = _Candle().inViewPriceMark;
      final candle = await mount(
        tester,
        _Candle(
          inViewPriceMark: mark.copyWith(
            // 缩小字号让最新价放进右侧留白, 停在视区内分支。
            text: mark.text.copyWith(style: const TextStyle(fontSize: 6, height: 1)),
            line: mark.line.copyWith(paint: line, gradient: gradient),
          ),
        ),
      );

      final first = await shadersOf(tester, chart.mainRect);
      final second = await shadersOf(tester, chart.canvasRect);
      expect(candle.offViewPriceLabelRect, isNull, reason: '前置: 停在视区内分支');
      expect(first, isNotEmpty, reason: '前置: 最新蜡烛在视区内, 画了最新价线');
      expect(first.every((s) => s != null), isTrue);
      expect(second.toSet(), {first.first}, reason: '参照矩形不随裁剪区变化, shader 不重建');
    });

    testWidgets('最高价标记线按 LineConfig 画虚线, 渐变铺在主区上', (tester) async {
      final high = _Candle().high;
      await mount(
        tester,
        _Candle(
          high: high.copyWith(
            line: high.line.copyWith(type: LineType.dashed, paint: line, gradient: gradient),
          ),
        ),
      );

      final canvas = _ShaderCanvas();
      chart.paintChart(canvas, chart.canvasRect.size);
      await tester.pump();
      final strokes = canvas.strokes.where((s) => s.width == width).toList();
      expect(strokes, isNotEmpty);
      expect(strokes.every((s) => s.member == #drawRawPoints && s.shader != null), isTrue);

      final first = await shadersOf(tester, chart.mainRect);
      final second = await shadersOf(tester, chart.canvasRect);
      expect({...first, ...second}, {strokes.first.shader}, reason: '参照矩形不随裁剪区变化, shader 不重建');
    });
  });

  group('线图(CandleIndicator.line)', () {
    /// 与蜡烛、网格线都不同的线宽, 用来从录制里认出线图的线。
    const width = 2.5;
    const color = Color(0xFF2962FF);

    LineConfig lineOf(double smoothness, {Color? color}) => LineConfig(
      paint: PaintConfig(color: color, strokeWidth: width),
      smoothness: smoothness,
    );

    /// 本帧线图的线与填充: 线按 [width] 认, 填充是唯一带 shader 的填充路径。
    Future<({Path line, Paint linePaint, Path fill})> shapes(WidgetTester tester) async {
      final canvas = await paint(tester);
      final paths = [
        for (final i in canvas.invocations)
          if (i.memberName == #drawPath) (i.positionalArguments[0] as Path, i.positionalArguments[1] as Paint),
      ];
      final line = paths.singleWhere((p) => p.$2.style == PaintingStyle.stroke && p.$2.strokeWidth == width);
      final fill = paths.singleWhere((p) => p.$2.style == PaintingStyle.fill && p.$2.shader != null);
      return (line: line.$1, linePaint: line.$2, fill: fill.$1);
    }

    /// 沿线每 1px 取点, 统计填充边沿没贴住线的点: 贴住时沿法线两侧各 1px 恰有一侧在填充内。
    /// 填充不平滑时约七成取样未贴住, 贴住时不到 1%。
    /// 只看 [area] 内、离 [split] 超过 2px 的点; 返回 (取样数, 未贴住数)。
    (int, int) misses(Path line, Path fill, Rect area, {double? split}) {
      var samples = 0, misses = 0;
      for (final metric in line.computeMetrics()) {
        for (var d = 2.0; d < metric.length - 2; d++) {
          final tangent = metric.getTangentForOffset(d)!;
          final p = tangent.position;
          if (!area.deflate(2).contains(p) || (split != null && (p.dy - split).abs() < 2)) continue;
          final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
          samples++;
          if (fill.contains(p + normal) == fill.contains(p - normal)) misses++;
        }
      }
      return (samples, misses);
    }

    double lengthOf(Path path) => path.computeMetrics().fold(0, (sum, m) => sum + m.length);

    testWidgets('normal: 线宽与线色取自 line, 线色为空时取主题色', (tester) async {
      await mount(
        tester,
        _Candle(
          chartType: FlexiChartType.lineNormal,
          line: lineOf(0, color: color),
        ),
      );
      expect((await shapes(tester)).linePaint.color.toARGB32(), color.toARGB32());

      await mount(tester, _Candle(chartType: FlexiChartType.lineNormal, line: lineOf(0)));
      expect((await shapes(tester)).linePaint.color.toARGB32(), chart.theme.lineChartColor.toARGB32());
    });

    testWidgets('normal: smoothness > 0 时画曲线, 填充边沿贴住曲线', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.lineNormal, line: lineOf(0)));
      final polyline = lengthOf((await shapes(tester)).line);

      await mount(tester, _Candle(chartType: FlexiChartType.lineNormal, line: lineOf(1)));
      final (:line, linePaint: _, :fill) = await shapes(tester);
      expect((lengthOf(line) - polyline).abs(), greaterThan(1), reason: '前置: 线已不是折线');

      final (samples, missed) = misses(line, fill, chart.mainRect);
      expect(samples, greaterThan(100), reason: '前置: 取样覆盖主区');
      expect(missed, lessThan(samples ~/ 100), reason: '峰谷急转处 Path.contains 的展平精度会让个别点误判');
    });

    testWidgets('updown: 线型、线宽与平滑度取自 line, 线色取涨色, 填充边沿贴住曲线', (tester) async {
      await mount(tester, _Candle(chartType: FlexiChartType.lineUpdown, line: lineOf(0)));
      final polyline = lengthOf((await shapes(tester)).line);

      final object = await mount(
        tester,
        _Candle(
          chartType: FlexiChartType.lineUpdown,
          line: lineOf(1, color: color),
        ),
      );
      final (:line, :linePaint, :fill) = await shapes(tester);
      expect((lengthOf(line) - polyline).abs(), greaterThan(1), reason: '前置: 线已不是折线');
      expect(linePaint.color.toARGB32(), isNot(color.toARGB32()), reason: 'updown 不读 line 的线色');

      final split = object.valueToDy(object.klineData.latest!.close);
      final (samples, missed) = misses(line, fill, chart.mainRect, split: split);
      expect(samples, greaterThan(100), reason: '前置: 取样覆盖主区');
      expect(missed, lessThan(samples ~/ 100), reason: '峰谷急转处 Path.contains 的展平精度会让个别点误判');
    });

    test('JSON 往返保留 line', () {
      final candle = CandleIndicator(line: lineOf(0.5, color: color));
      final json = jsonDecode(jsonEncode(candle.toJson())) as Map<String, dynamic>;
      final restored = CandleIndicator.fromJson(json).line;
      expect(restored.smoothness, 0.5);
      expect(restored.paint.strokeWidth, width);
      expect(restored.paint.color, color);
    });
  });

  group('线图最新点(paintLatestPoint)', () {
    /// 直接调用 [CandlePaintObject.paintLatestPoint], 返回画出的圆心; 不走整帧绘制, 最新蜡烛停在视区内。
    Future<({CandlePaintObject object, List<Offset> drawn})> centers(
      WidgetTester tester, {
      bool show = true,
      int? end,
    }) async {
      final object = await mount(tester, _Candle(chartType: FlexiChartType.lineNormal, showLatestPoint: show));
      expect(object.isLatestCandleInView, isTrue, reason: '前置: 最新蜡烛在视区内');
      final canvas = RecordingCanvas();
      object.paintLatestPoint(canvas, start: 0, end: end ?? object.klineData.length);
      final drawn = [
        for (final i in canvas.invocations)
          if (i.memberName == #drawCircle) i.positionalArguments[0] as Offset,
      ];
      return (object: object, drawn: drawn);
    }

    testWidgets('画在最新收盘价处', (tester) async {
      final (:object, :drawn) = await centers(tester);
      final dy = object.clampDyInChart(object.valueToDy(object.klineData.latest!.close, correct: true));
      expect(drawn, isNotEmpty);
      expect(drawn, everyElement(Offset(object.latestCandleDx, dy)));
    });

    testWidgets('showLatestPoint 关闭时不画', (tester) async {
      expect((await centers(tester, show: false)).drawn, isEmpty);
    });

    testWidgets('整帧绘制: 线图经 paint 画出最新点, 蜡烛图不画', (tester) async {
      // 缩小最新价字号, 让右侧留白放得下它, 最新蜡烛停在视区内。
      final mark = CandleIndicator().inViewPriceMark;
      final small = mark.copyWith(text: mark.text.copyWith(style: const TextStyle(fontSize: 6, height: 1)));
      List<Offset> circles(RecordingCanvas canvas) => [
        for (final i in canvas.invocations)
          if (i.memberName == #drawCircle) i.positionalArguments[0] as Offset,
      ];

      final object = await mount(tester, _Candle(chartType: FlexiChartType.lineNormal, inViewPriceMark: small));
      await paint(tester);
      final drawn = circles(await paint(tester));
      expect(object.isLatestCandleInView, isTrue, reason: '前置: 最新蜡烛在视区内');
      final dy = object.clampDyInChart(object.valueToDy(object.klineData.latest!.close, correct: true));
      expect(drawn, isNotEmpty);
      expect(drawn, everyElement(Offset(object.latestCandleDx, dy)));

      await mount(tester, _Candle(inViewPriceMark: small));
      await paint(tester);
      expect(circles(await paint(tester)), isEmpty);
    });

    testWidgets('最新蜡烛不在 [start, end) 内时不画', (tester) async {
      expect((await centers(tester, end: chart.klineData.length - 1)).drawn, isEmpty, reason: '展开中尚未画到最新蜡烛');
    });
  });

  group('最高/最低价标记', () {
    /// 高低价按 [highs] / [lows] 给出的 [highs.length] 根蜡烛, 时间升序。
    List<CandleModel> bars(List<num> highs, List<num> lows) => [
      for (var i = 0; i < highs.length; i++)
        CandleModel(
          timestamp: 12000000 + i * 60000,
          open: 100,
          high: highs[i],
          low: lows[i],
          close: 100,
          volume: 1000,
        ),
    ];

    testWidgets('不足一屏: 并列的最高/最低价标在最左那根', (tester) async {
      final candle = _MarkCandle();
      await mount(tester, candle, candles: bars([110, 120, 115, 120, 110], [90, 80, 85, 80, 90]));
      expect(chart.paintDxOffset, lessThanOrEqualTo(0), reason: '前置: 不足一屏');
      await paint(tester);

      expect(candle.marks, [
        (dx: chart.indexToDx(1), value: 120.0),
        (dx: chart.indexToDx(1), value: 80.0),
      ]);
    });

    testWidgets('visibleHigh 与 visibleLow 是可见区的最高、最低价', (tester) async {
      final candle = _MarkCandle();
      final object = await mount(tester, candle, candles: bars([110, 120, 115], [90, 80, 85])) as _MarkObject;
      await paint(tester);

      expect(object.high, 120);
      expect(object.low, 80);
    });

    testWidgets('不足一屏: 极值落在最左一根时也画标记', (tester) async {
      final candle = _MarkCandle();
      await mount(tester, candle, candles: bars([130, 120, 110], [70, 80, 90]));
      await paint(tester);

      expect(candle.marks, [
        (dx: chart.indexToDx(0), value: 130.0),
        (dx: chart.indexToDx(0), value: 70.0),
      ]);
    });

    testWidgets('满一屏: 全局极值并列时标在可视区最左那根', (tester) async {
      final candle = _MarkCandle();
      await mount(tester, candle);
      chart.onChartMove(const Offset(200, 0));
      chart.onChartPanEnd();
      expect(chart.paintDxOffset, greaterThan(0), reason: '前置: 满一屏');
      await paint(tester);

      final left = chart.indexToDx(chart.klineData.start);
      expect(candle.marks, [(dx: left, value: 110.0), (dx: left, value: 90.0)]);
    });
  });

  group('displayLatestCandle', () {
    Future<_DisplayObject> mountDisplay(WidgetTester tester, FlexiChartType chartType) async {
      final candle = _DisplayCandle(chartType: chartType);
      await mount(tester, candle);
      final object = candle.object as _DisplayObject;
      expect(object.isLatestCandleInView, isTrue, reason: '前置: 最新蜡烛在视区内');
      object.display = object.klineData.latest!.copyWith(close: 95);
      return object;
    }

    testWidgets('最新价标记按显示值的价格与位置绘制', (tester) async {
      final object = await mountDisplay(tester, FlexiChartType.barSolid);
      await paint(tester);

      final (:model, :dy) = object.inViewMarks.last;
      expect(model.close, 95);
      expect(dy, object.clampDyInChart(object.valueToDy(95, correct: true)));
    });

    testWidgets('线图最新点画在显示值处', (tester) async {
      final object = await mountDisplay(tester, FlexiChartType.lineNormal);
      await paint(tester);
      // 线图的区间只含收盘价, 显示值取区间正中, 不被夹到边缘。
      final mid = (object.visibleHigh! + object.visibleLow!) / 2;
      expect(mid, isNot(object.klineData.latest!.close), reason: '前置: 显示值不同于真实收盘价');
      object.display = object.klineData.latest!.copyWith(close: mid);
      final canvas = RecordingCanvas();
      object.paintLatestPoint(
        canvas,
        start: 0,
        end: object.klineData.length,
        latest: object.displayLatestCandle(),
      );

      final dy = object.clampDyInChart(object.valueToDy(mid, correct: true));
      final centers = [
        for (final i in canvas.invocations)
          if (i.memberName == #drawCircle) i.positionalArguments[0] as Offset,
      ];
      expect(centers, isNotEmpty);
      expect(centers, everyElement(Offset(object.latestCandleDx, dy)));
    });
  });
}

/// 覆写 [CandlePaintObject.displayLatestCandle], 并记下最新价标记收到的数据与位置。
class _DisplayCandle extends _Candle {
  _DisplayCandle({super.chartType}) : super(showLatestPoint: true);

  @override
  _DisplayObject createPaintObject() => object = _DisplayObject();
}

class _DisplayObject extends CandlePaintObject {
  FlexiCandleModel? display;
  final inViewMarks = <({FlexiCandleModel model, double dy})>[];

  @override
  FlexiCandleModel? displayLatestCandle() => display;

  @override
  double paintInViewPriceMark(Canvas canvas, Size size, {required FlexiCandleModel model, required double dy}) {
    inViewMarks.add((model: model, dy: dy));
    return super.paintInViewPriceMark(canvas, size, model: model, dy: dy);
  }
}

/// 记下每次绘制所用 Paint 的线宽与 shader; 裁剪区可改, 模拟平滑期间 chart 层放宽裁剪。
class _ShaderCanvas extends RecordingCanvas {
  Rect clip = Rect.largest;
  final strokes = <({Symbol member, double width, Shader? shader})>[];

  @override
  Rect getLocalClipBounds() => clip;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    for (final arg in invocation.positionalArguments) {
      if (arg is Paint) strokes.add((member: invocation.memberName, width: arg.strokeWidth, shader: arg.shader));
    }
    return super.noSuchMethod(invocation);
  }
}

/// 记下 [CandlePaintObject.paintPriceMark] 收到的位置与价格。
class _MarkCandle extends _Candle {
  final marks = <({double dx, double value})>[];

  @override
  CandlePaintObject createPaintObject() => object = _MarkObject(marks);
}

class _MarkObject extends CandlePaintObject {
  _MarkObject(this.marks);

  final List<({double dx, double value})> marks;

  double? get high => visibleHigh;
  double? get low => visibleLow;

  @override
  void paintPriceMark(Canvas canvas, Offset offset, double val, MarkConfig markConfig) {
    marks.add((dx: offset.dx, value: val.toDouble()));
  }
}

/// 记下 `drawPath` 调用时的路径宽度: 空心实体的 Path 画完即被复用清空, 事后读不到。
class _PathBoundsCanvas extends RecordingCanvas {
  final pathWidths = <double>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #drawPath) {
      pathWidths.add((invocation.positionalArguments[0] as Path).getBounds().width);
    }
    return super.noSuchMethod(invocation);
  }
}
