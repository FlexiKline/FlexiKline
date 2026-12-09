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

import 'dart:ui';

/// Liang-Barsky: 线段 `start + t * delta` (t 属于 [0, 1]) 落在 [bounds] 内的长度区间, 不相交返回 null。
///
/// [length] 为线段长度, 返回值按它从 t 换算成沿线距离。
(double, double)? clipSegment(Offset start, Offset delta, double length, Rect bounds) {
  double t0 = 0, t1 = 1;
  for (final (p, q) in [
    (-delta.dx, start.dx - bounds.left),
    (delta.dx, bounds.right - start.dx),
    (-delta.dy, start.dy - bounds.top),
    (delta.dy, bounds.bottom - start.dy),
  ]) {
    if (p == 0) {
      if (q < 0) return null;
      continue;
    }
    final t = q / p;
    if (p < 0) {
      if (t > t1) return null;
      if (t > t0) t0 = t;
    } else {
      if (t < t0) return null;
      if (t < t1) t1 = t;
    }
  }
  return (t0 * length, t1 * length);
}
