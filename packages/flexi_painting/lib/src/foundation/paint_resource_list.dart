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

import 'paint_resource.dart';

/// 按下标惰性创建的一组 [PaintResource], 用于数量随配置变化、每个下标样式固定的场景(如斐波那契的各档)。
///
/// 下标首次访问时经 create 创建, 之后同一下标返回同一实例; [reset] 与 [dispose] 转发给已创建的全部子项。
/// shortcut: 数量变少时多出的子项保留到 [dispose](KB 级), 出现频繁大幅收缩的场景再加裁剪。
final class PaintResourceList<R extends PaintResource> implements PaintResource {
  PaintResourceList(this._create);

  final R Function(int index) _create;
  final List<R> _items = [];

  R operator [](int index) {
    assert(index >= 0, 'PaintResourceList index must not be negative: $index');
    while (_items.length <= index) {
      _items.add(_create(_items.length));
    }
    return _items[index];
  }

  @override
  void reset() {
    for (final item in _items) {
      item.reset();
    }
  }

  /// 释放并清空子项; 之后再访问会重新创建。
  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    _items.clear();
  }
}
