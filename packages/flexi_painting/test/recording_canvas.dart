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

import 'dart:typed_data';
import 'dart:ui';

/// 记录绘制调用的 [Canvas] 替身。
///
/// 容器类绘制扩展的实际落点读不全: `drawText` 只返回 [Size], `drawRectBackground` 只返回
/// 矫正后的原点。用它捕获背景路径、文本段落与图片的真实坐标, 以便断言边界矫正结果。
///
/// 经 [noSuchMethod] 吞掉全部调用, 因此不随 [Canvas] 接口增减方法而失效; 代价是只有下面
/// 显式暴露的几类调用可读, 其余需自行从 [invocations] 取。
class RecordingCanvas implements Canvas {
  /// 按调用顺序记录的全部调用。
  final List<Invocation> invocations = <Invocation>[];

  /// 全部 `drawPath` 的路径包围盒。
  ///
  /// 容器背景与边框共用一条路径, 传了背景色或边框时各产生一次调用, 包围盒即容器区域。
  List<Rect> get pathBounds => _argsOf(#drawPath).map((args) => (args[0] as Path).getBounds()).toList();

  /// 全部 `drawRRect` 的圆角矩形外接区域。
  List<Rect> get rrectBounds => _argsOf(#drawRRect).map((args) => (args[0] as RRect).outerRect).toList();

  /// 全部 `drawParagraph` 的绘制原点, 即文本左上角。
  List<Offset> get paragraphOffsets => _argsOf(#drawParagraph).map((args) => args[1] as Offset).toList();

  /// 全部 `drawImageRect` 的目标区域。
  List<Rect> get imageDstRects => _argsOf(#drawImageRect).map((args) => args[2] as Rect).toList();

  /// 指定方法的调用次数。
  int countOf(Symbol member) => _argsOf(member).length;

  void clear() => invocations.clear();

  Iterable<List<Object?>> _argsOf(Symbol member) =>
      invocations.where((i) => i.memberName == member).map((i) => i.positionalArguments);

  /// save / translate / restore 累计的平移; 只跟踪平移, 不支持缩放与旋转。
  final List<Offset> _translations = [Offset.zero];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #save:
        _translations.add(_translations.last);
      case #restore:
        _translations.removeLast();
      case #translate:
        final [dx as double, dy as double] = invocation.positionalArguments;
        _translations.last += Offset(dx, dy);
    }
    invocations.add(_toCanvasSpace(invocation));
    return null;
  }

  /// 平移下的 drawPath / drawRRect / drawRect 换算回画布坐标后再记录, 断言读到的就是实际落点。
  Invocation _toCanvasSpace(Invocation invocation) {
    final offset = _translations.last;
    if (offset == Offset.zero) return invocation;
    final [first, ...rest] = invocation.positionalArguments;
    final shifted = switch (first) {
      final Path path => path.shift(offset),
      final RRect rrect => rrect.shift(offset),
      final Rect rect => rect.shift(offset),
      _ => null,
    };
    if (shifted == null) return invocation;
    return Invocation.method(invocation.memberName, [shifted, ...rest]);
  }
}

/// 裁剪区固定为 (0, 0, 100, 100) 的记录画布, 供跨调用复用缓冲与 Path 的 Painter 测试使用。
///
/// 记录时复制坐标与路径, 断言读到的是调用当时的内容; Paint 只记录引用, 读属性要在下次绘制前。
class ClippedCanvas extends RecordingCanvas {
  /// 每次 drawPath 收到的原始 Path, 用来断言复用的是同一个对象。
  final List<Path> rawPaths = [];

  @override
  Rect getLocalClipBounds() => const Rect.fromLTRB(0, 0, 100, 100);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final args = invocation.positionalArguments;
    if (invocation.memberName == #drawRawPoints) {
      final points = Float32List.fromList(args[1] as Float32List);
      return super.noSuchMethod(Invocation.method(#drawRawPoints, [args[0], points, args[2]]));
    }
    if (invocation.memberName == #drawPath) {
      final path = args[0] as Path;
      rawPaths.add(path);
      return super.noSuchMethod(Invocation.method(#drawPath, [Path.from(path), args[1]]));
    }
    return super.noSuchMethod(invocation);
  }

  List<(PointMode, Float32List, Paint)> get rawPoints => [
    for (final i in invocations.where((i) => i.memberName == #drawRawPoints))
      (
        i.positionalArguments[0] as PointMode,
        i.positionalArguments[1] as Float32List,
        i.positionalArguments[2] as Paint,
      ),
  ];
}
