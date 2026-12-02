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

/// [TipsConfig.toLineStyle]: 颜色与线宽的回退。
library;

import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const red = Color(0xFFFF0000);
  const blue = Color(0xFF0000FF);

  test('文本色与 lineWidth 优先', () {
    final tips = TipsConfig.style(color: red, lineWidth: 2);
    expect(tips.toLineStyle(themeColor: blue, width: 1), const LineStyle.solid(color: red, width: 2));
  });

  test('文本色为空或全透明时取 themeColor, lineWidth 为空时取 width', () {
    expect(
      const TipsConfig().toLineStyle(themeColor: blue, width: 1.5),
      const LineStyle.solid(color: blue, width: 1.5),
    );
    expect(TipsConfig.style(color: const Color(0x00FF0000)).toLineStyle(themeColor: blue, width: 1).color, blue);
  });
}
