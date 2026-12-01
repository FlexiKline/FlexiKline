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

/// Painter 构造时传入的样式取值函数: 首次读取时取值, [invalidate] 后的下一次读取重新取值。
///
/// 取值函数返回 null 表示不画, null 同样缓存到下次 [invalidate]。
final class StyleSource<S extends Object> {
  StyleSource(this._resolve);

  final S? Function()? _resolve;
  bool _stale = true;
  S? _value;

  bool get hasResolver => _resolve != null;

  S? get value {
    if (_stale) {
      _value = _resolve!();
      _stale = false;
    }
    return _value;
  }

  void invalidate() {
    _stale = true;
    _value = null;
  }
}
