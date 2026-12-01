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

import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Resource implements PaintResource {
  _Resource(this.index);

  final int index;
  int resets = 0;
  int disposes = 0;

  @override
  void reset() => resets++;

  @override
  void dispose() => disposes++;
}

void main() {
  test('下标首次访问时创建, 同一下标返回同一实例', () {
    final created = <int>[];
    final list = PaintResourceList((i) {
      created.add(i);
      return _Resource(i);
    });
    expect(created, isEmpty, reason: '构造时不创建');
    final second = list[1];
    expect(created, [0, 1]);
    expect(list[1], same(second));
    expect(list[0].index, 0);
    expect(created, [0, 1]);
  });

  test('reset 与 dispose 转发给已创建的全部子项', () {
    final list = PaintResourceList(_Resource.new);
    final items = [list[0], list[1]];
    list.reset();
    expect(items.map((r) => r.resets), [1, 1]);
    list.dispose();
    expect(items.map((r) => r.disposes), [1, 1]);
  });

  test('dispose 后再访问会重新创建', () {
    final list = PaintResourceList(_Resource.new);
    final first = list[0];
    list.dispose();
    expect(list[0], isNot(same(first)));
  });

  test('负下标断言失败', () {
    final list = PaintResourceList(_Resource.new);
    expect(() => list[-1], throwsAssertionError);
  });
}
