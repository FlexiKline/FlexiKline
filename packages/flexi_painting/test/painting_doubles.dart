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

/// 本包测试共用的替身。
library;

import 'dart:ui' as ui;

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flexi_painting/src/painters/decoration_painter.dart';
import 'package:flutter/painting.dart';

/// 同步现画一张 [width] x [height] 的图片; 调用方负责 dispose。
ui.Image solidImage(int width, int height) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint());
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

const _bubble = BubbleBorder(borderRadius: BorderRadius.all(Radius.circular(4)), arrowSize: Size(10, 6));

/// 记录 anchorTo 收到的锚点, 其余委托给圆角 4、箭头 10x6 的 [BubbleBorder]; 用来观测装饰是否重建。
final class ProbeBorder extends AnchoredBorder {
  ProbeBorder();

  final List<Offset> anchors = <Offset>[];

  @override
  EdgeInsets get outsets => _bubble.outsets;

  @override
  ShapeBorder anchorTo(Offset anchor) {
    anchors.add(anchor);
    return _bubble.anchorTo(anchor);
  }

  @override
  EdgeInsetsGeometry get dimensions => _bubble.dimensions;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _bubble.getInnerPath(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _bubble.getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) => _bubble.paint(canvas, rect);

  @override
  ShapeBorder scale(double t) => _bubble.scale(t);
}

/// 圆角 4 的纯色 ShapeDecoration; 每次调用都是新实例, 值相等。
ShapeDecoration probeDecoration({Color color = const Color(0xFFFF0000)}) => ShapeDecoration(
  color: color,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
);

/// [DecorationPainter] 全部实例累计创建与释放的 BoxPainter 数; 用例开头先 [resetBoxCounts]。
({int created, int disposed}) get boxCounts =>
    (created: DecorationPainter.debugCreated, disposed: DecorationPainter.debugDisposed);

void resetBoxCounts() {
  DecorationPainter.debugCreated = 0;
  DecorationPainter.debugDisposed = 0;
}
