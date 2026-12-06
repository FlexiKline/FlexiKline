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

/// 画线对象的刻度区域与刻度文本遇到非有限坐标或数值时不抛异常。
///
/// 覆盖层级：[DrawObject.getTicksMarksBounds] 与 [DrawObject.formatValueTicksText]。
/// 不覆盖：非有限坐标从何而来（视口换算、绘制工具几何）。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/support.dart';

TestDrawObject _object(List<Offset> offsets) {
  final overlay = Overlay(
    id: 1,
    key: 'ticks',
    type: testDrawLineType,
    line: const LineConfig(),
    points: [for (final (i, offset) in offsets.indexed) Point(index: i, offset: offset)],
  );
  return TestDrawObject(overlay, const DrawConfig());
}

void main() {
  group('getTicksMarksBounds', () {
    test('跳过 NaN 坐标, 只用有限点构成矩形', () {
      final object = _object(const [Offset(10, double.nan), Offset(40, 60)]);

      expect(object.getTicksMarksBounds(), Rect.fromPoints(const Offset(40, 60), const Offset(40, 60)));
    });

    test('全部非有限时返回 null', () {
      final object = _object(const [Offset(double.nan, 20), Offset.infinite]);

      expect(object.getTicksMarksBounds(), isNull);
    });
  });

  group('formatValueTicksText', () {
    test('NaN 与无穷返回空串', () {
      final object = _object(const [Offset(10, 20), Offset(40, 60)]);

      for (final value in [double.nan, double.infinity, double.negativeInfinity]) {
        // ignore: invalid_use_of_protected_member
        expect(object.formatValueTicksText(value, precision: 2), isEmpty, reason: 'value=$value');
      }
      // ignore: invalid_use_of_protected_member
      expect(object.formatValueTicksText(12.5, precision: 2), '12.50');
    });
  });
}
