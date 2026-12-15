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
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FlexiKlineConfig.simple', () {
    test('defaults turn off everything but panning', () {
      final config = FlexiKlineConfig.simple();

      expect(config.setting.autoLoadMoreData, isFalse);
      expect(config.setting.showYAxisTick, isFalse);
      expect(config.gesture.enableScale, isFalse);
      expect(config.gesture.enableZoom, isFalse);
      expect(config.gesture.enableLongPress, isFalse);
      expect(config.gesture.supportKeyboardShortcuts, isFalse);
      expect(config.gesture.enableInertialPan, isTrue);
      expect(config.setting.candleWidth, 7);
      expect(config.setting.latestCandleInitOffset, 80);
      expect(config.mainIndicator.padding, defaultMainIndicatorPadding);
      expect(config.cross.enable, isFalse);
      expect(config.grid.horizontal.show, isFalse);
      expect(config.grid.vertical.show, isFalse);
      expect(config.grid.isAllowDragIndicatorHeight, isFalse);
      expect(config.draw.enable, isFalse);
      expect(config.setting.reveal.enabled, isFalse);
      expect(config.sub, isEmpty);
      expect(config.mainIndicator.children, isEmpty);
    });

    test('parameters turn the switches back on', () {
      final config = FlexiKlineConfig.simple(
        mainHeight: 180,
        mainPadding: const EdgeInsets.symmetric(vertical: 12),
        candleWidth: 16,
        latestCandleInitOffset: 20,
        autoLoadMoreData: true,
        enableScale: true,
        enableZoom: true,
        enableCross: true,
        showYAxisTick: true,
      );

      expect(config.mainIndicator.height, 180);
      expect(config.mainIndicator.padding, const EdgeInsets.symmetric(vertical: 12));
      expect(config.setting.candleWidth, 16);
      expect(config.setting.latestCandleInitOffset, 20);
      expect(config.setting.autoLoadMoreData, isTrue);
      expect(config.setting.showYAxisTick, isTrue);
      expect(config.gesture.enableScale, isTrue);
      expect(config.gesture.enableZoom, isTrue);
      expect(config.cross.enable, isTrue);
      expect(config.gesture.enableLongPress, isTrue, reason: '长按只用于开十字线, 随 enableCross 开启');
    });
  });
}
