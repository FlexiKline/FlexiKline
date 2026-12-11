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

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';

/// 记录指标绘制指令的 Canvas: 文本段数、点批次、路径。其余调用走 noSuchMethod 抛错, 新增的绘制依赖能及时暴露。
///
/// 颜色记 ARGB 整数: 新版 Color 是浮点分量, 直接 == 不可靠。
final class RecordingCanvas implements Canvas {
  int paragraphCount = 0;
  final rawPoints = <({ui.PointMode mode, int count, double strokeWidth, int color, List<double> points})>[];

  /// 路径记副本: 指标画完会 reset 复用的 Path。
  final paths = <({Path path, int color, PaintingStyle style, double strokeWidth})>[];

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) => paragraphCount++;

  @override
  void drawRawPoints(ui.PointMode pointMode, Float32List points, Paint paint) => rawPoints.add((
    mode: pointMode,
    count: points.length ~/ 2,
    strokeWidth: paint.strokeWidth,
    color: paint.color.toARGB32(),
    // 批次缓冲会被下一帧复用, 记副本。
    points: List<double>.of(points),
  ));

  @override
  void drawPath(Path path, Paint paint) => paths.add((
    path: Path.from(path),
    color: paint.color.toARGB32(),
    style: paint.style,
    strokeWidth: paint.strokeWidth,
  ));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 只提供指标绘制会读到的主题色; 字段可改, 用于模拟主题切换。
final class FakeTheme implements IFlexiKlineTheme {
  @override
  Color textColor = const Color(0xFF000001);
  @override
  Color ticksTextColor = const Color(0xFF000002);
  @override
  Color lineChartColor = const Color(0xFF000003);
  @override
  Color tooltipTextColor = const Color(0xFF000004);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 可替换 [klineData] 与 [theme] 的绘制上下文: 模拟 spec 切换(精度变化)与主题切换, 而 PaintObject 不重建。
final class MutablePaintContext implements PaintContext {
  MutablePaintContext(this.klineData, {this.dataIndex = 0});

  @override
  KlineData klineData;

  @override
  FakeTheme theme = FakeTheme();

  final int dataIndex;

  @override
  int? getComputedDataIndex(ComputedIndicatorKey key) => dataIndex;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [paint] 期间 TextLayoutCache 的未命中(重设文本并排版)次数; 只在 debug 下计数。
int layoutMisses(void Function() paint) {
  final before = TextLayoutCache.debugMissCount;
  paint();
  return TextLayoutCache.debugMissCount - before;
}
