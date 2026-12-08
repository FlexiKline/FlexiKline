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

// 对所有指标共用的绘制不变量: 任意窗口可绘制、同一窗口重复绘制结果一致、刻度与 tips 返回有效值。
// 每个指标的具体绘制值在各自的 test/<name>/<name>_test.dart 里断言。

@Tags(['contract'])
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/line_paint_cases.dart';
import '../support/paint_registry.dart';
import '../support/recording_canvas.dart';

const _len = registryLength;

/// 绘制窗口: 完整、空、单根、头尾、短于暖机的窗口, 以及靠近末尾的窗口。
const _windows = [(0, _len), (0, 0), (_len - 1, _len), (0, 1), (0, 3), (_len - 5, _len)];

void main() {
  for (final subject in paintSubjects) {
    group('${subject.name} 绘制不变量', () {
      KlineData dataFor(Indicator indicator, {int start = 0, int? end}) {
        final data = registryData(indicator)
          ..start = start
          ..end = end ?? registryLength;
        return data;
      }

      test('paint_any_window_does_not_throw: 完整、空、单根、头尾与短窗口都能绘制', () {
        final indicator = subject.indicator();
        for (final (start, end) in _windows) {
          final data = dataFor(indicator, start: start, end: end);
          final bound = subject.bind(indicator, data);
          expect(() => bound.paint(RecordingCanvas(), start, end), returnsNormally, reason: '窗口 [$start, $end)');
        }
      });

      test('paint_repeat_same_window_is_stable: 同一窗口连续绘制两次, 指令与点完全一致', () {
        final indicator = subject.indicator();
        final bound = subject.bind(indicator, dataFor(indicator));

        final first = RecordingCanvas();
        bound.paint(first, bound.paintStart, bound.paintEnd);
        final second = RecordingCanvas();
        bound.paint(second, bound.paintStart, bound.paintEnd);

        expect(second.paths.length, first.paths.length, reason: '路径数不累积');
        expect(
          [for (final p in second.paths) pathLength(p.path)],
          [for (final p in first.paths) pathLength(p.path)],
          reason: '路径长度不累积',
        );
        expect(
          [for (final r in second.rawPoints) r.points],
          [for (final r in first.rawPoints) r.points],
          reason: '原始点不累积',
        );
      });

      test('paint_y_axis_ticks_height_is_non_negative: 刻度区高度是有限的非负数', () {
        final indicator = subject.indicator();
        final bound = subject.bind(indicator, dataFor(indicator));
        final height = bound.yAxisTicks(RecordingCanvas());
        expect(height.isFinite, isTrue);
        expect(height, greaterThanOrEqualTo(0));
      });

      test('paint_tips_returns_size_for_latest_candle: 最新一根的 tips 返回非空尺寸', () {
        final indicator = subject.indicator();
        final data = dataFor(indicator);
        final bound = subject.bind(indicator, data);
        expect(bound.tips(RecordingCanvas(), data.list.last), isNotNull);
      });
    });
  }
}
