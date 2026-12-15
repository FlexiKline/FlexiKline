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

/// [TimeIndicator] 的序列化: position 写出 `.name`, 未知值回退为 middle; showCrossTimeLabel 缺省为 true。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TimeIndicator.position 序列化', () {
    test('各取值往返, 写出的 key 为枚举名', () {
      for (final position in DrawPosition.values) {
        final json = TimeIndicator(position: position).toJson();
        expect(json['position'], position.name);
        expect(TimeIndicator.fromJson(json).position, position);
      }
    });

    test('未知值回退为 middle', () {
      final json = TimeIndicator().toJson()..['position'] = 'zzz';
      expect(TimeIndicator.fromJson(json).position, DrawPosition.middle);
    });
  });

  group('TimeIndicator.showCrossTimeLabel 序列化', () {
    test('false 往返; 缺省时为 true', () {
      final json = TimeIndicator(showCrossTimeLabel: false).toJson();
      expect(json['showCrossTimeLabel'], false);
      expect(TimeIndicator.fromJson(json).showCrossTimeLabel, isFalse);
      expect(TimeIndicator.fromJson(json..remove('showCrossTimeLabel')).showCrossTimeLabel, isTrue);
    });
  });
}
