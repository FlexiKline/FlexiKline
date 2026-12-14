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
import 'package:flutter/painting.dart';

import 'draw_param.dart';
import 'draw_tools_config.dart';
import 'fib_painters.dart';

class FibFansDrawObject extends DrawObject with FibPaintersMixin {
  FibFansDrawObject(super.overlay, super.config);

  /// 斐波那契扇形绘制参数。通过 [DrawToolsConfig.configure] 定制。
  static FibFansDrawParam get drawParam => DrawToolsConfig.instance.fibFans;

  // ─── 绘制资源与样式 ─────────────────────────────────

  /// 横、纵两排各一个: 默认 7 个比率, 留余量给自定义比率。
  late final _horiLabelPainter = own(LabelPainter(capacity: 8, style: () => drawParam.fibText.toLabelStyle()));
  late final _vertLabelPainter = own(LabelPainter(capacity: 8, style: () => drawParam.fibText.toLabelStyle()));

  /// 扇形网格线: 线型与线宽取 [line], 颜色取 fibFansGridColor, 未设置或全透明时不画。
  late final _gridLinePainter = own(
    LinePainter(
      style: () {
        final color = drawParam.fibFansGridColor;
        if (color == null || color.a == 0) return null;
        return line.copyWith(paint: line.paint.copyWith(color: color)).toLineStyle();
      },
    ),
  );

  // ─── 配置 ───────────────────────────────────────────

  @override
  List<Color> get fibColors => drawParam.fibFansColors;

  /// 扇形不填充。
  @override
  double get fibBgOpacity => 0;

  // ─── 绘制编排 ───────────────────────────────────────

  Rect? getRectangleRect() {
    final points = allPoints;
    final first = points.firstOrNull?.offset;
    final second = points.secondOrNull?.offset;
    if (first == null || second == null) {
      return null;
    }
    return Rect.fromPoints(first, second);
  }

  @override
  bool hitTest(DrawContext context, Offset position, {bool isMove = false}) {
    assertCheck();
    final rectangle = getRectangleRect();
    if (rectangle == null) return false;

    return rectangle.include(position);
  }

  @override
  void drawing(DrawContext context, Canvas canvas, Size size) {
    if (isReady) {
      final points = allPoints;
      final first = points.firstOrNull?.offset;
      final second = points.secondOrNull?.offset;
      if (first == null || second == null) {
        return;
      }
      _drawFibFans(context, canvas, first, second);
    }
    drawConnectingLine(context, canvas, size);
  }

  @override
  void draw(DrawContext context, Canvas canvas, Size size) {
    assertCheck();

    final first = points.firstOrNull?.offset;
    final second = points.secondOrNull?.offset;
    if (first == null || second == null) {
      return;
    }

    _drawFibFans(context, canvas, first, second);
  }

  /// 绘制斐波那契扇形
  void _drawFibFans(
    DrawContext context,
    Canvas canvas,
    Offset A,
    Offset B,
  ) {
    final mainRect = context.mainRect;
    final fibFansParams = drawParam.fibFansParams;
    final fibText = drawParam.fibText;
    final fibTextColor = fibText.style.color != null && fibText.style.color!.a != 0 ? fibText.style.color : null;

    final dxLen = B.dx - A.dx;
    final dyLen = B.dy - A.dy;
    Offset fans1, fans2, hori, vert;
    double dx, dy;

    // 各比率颜色不同: 颜色进 key 与 span, 样式共用一份。
    final horiAlign = dyLen >= 0 ? Alignment.bottomCenter : Alignment.topCenter;
    final vertAlign = dxLen >= 0 ? Alignment.centerRight : Alignment.centerLeft;

    for (final (i, rate) in fibFansParams.indexed) {
      dx = A.dx + dxLen * rate;
      dy = A.dy + dyLen * rate;
      hori = Offset(dx, A.dy);
      vert = Offset(A.dx, dy);
      fans1 = Offset(B.dx, dy);
      fans2 = Offset(dx, B.dy);

      /// 画扇形网格线
      _gridLinePainter.paintSegments(canvas, [vert, fans1, hori, fans2]);

      /// 画扇形线
      final fan = fibLinePainters[i];
      fan.paint(canvas, reflectPointsOnRect(A, fans1, mainRect));
      fan.paint(canvas, reflectPointsOnRect(A, fans2, mainRect));

      /// 画扇形参数值
      final textColor = fibTextColor ?? fibColorAt(i) ?? transparent;
      TextSpan build() => TextSpan(
        text: rate.toString(),
        style: TextStyle(color: textColor),
      );
      _horiLabelPainter.paint(canvas, (rate, textColor), build: build, anchor: hori, align: horiAlign);
      _vertLabelPainter.paint(canvas, (rate, textColor), build: build, anchor: vert, align: vertAlign);
    }
  }
}
