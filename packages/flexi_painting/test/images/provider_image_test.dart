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
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../painting_doubles.dart';

/// 由测试决定何时出图、何时失败的 completer。
final class _Completer extends ImageStreamCompleter {
  void emit() => setImage(ImageInfo(image: solidImage(2, 2)));

  void fail() => reportError(exception: StateError('load failed'), silent: true);

  bool get listening => hasListeners;
}

/// 以 [id] 比较的 provider; 每次 loadImage 记一次解析。
final class _Provider extends ImageProvider<_Provider> {
  _Provider(this.id, this.completer);

  final int id;
  final _Completer completer;
  int loads = 0;

  @override
  Future<_Provider> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Provider key, ImageDecoderCallback decode) {
    loads++;
    return completer;
  }

  @override
  bool operator ==(Object other) => other is _Provider && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 不经 [ImageCache] 的 provider: completer 上只有 ProviderImage 自己的监听, [_Completer.listening] 可精确断言。
final class _UncachedProvider extends _Provider {
  _UncachedProvider(super.id, super.completer);

  @override
  void resolveStreamForKey(
    ImageConfiguration configuration,
    ImageStream stream,
    _Provider key,
    ImageErrorListener handleError,
  ) => stream.setCompleter(completer);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int changes;
  late List<Object> errors;
  late ProviderImage images;

  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    changes = 0;
    errors = [];
    images = ProviderImage(onChange: () => changes++, capacity: 2, onError: (e, _) => errors.add(e));
  });

  tearDown(() => images.dispose());

  test('异步就绪: 首次返回 null, 出图后调一次 onChange, 之后返回图片', () {
    final provider = _Provider(1, _Completer());
    expect(images.of(provider), isNull);
    expect(changes, 0);

    provider.completer.emit();
    expect(changes, 1);
    expect(images.of(provider), isNotNull);
    expect(provider.loads, 1);
  });

  test('已有图片时同步返回, 不调 onChange', () {
    final completer = _Completer()..emit();
    final provider = _Provider(1, completer);
    expect(images.of(provider), isNotNull);
    expect(changes, 0);
  });

  test('相等的 provider 复用同一条目', () {
    final completer = _Completer()..emit();
    final image = images.of(_Provider(1, completer));
    final other = _Provider(1, _Completer());
    expect(images.of(other), same(image));
    expect(other.loads, 0);
  });

  test('失败: 返回 null, onError 只报一次, 之后不再解析; reset 后重新解析', () {
    final provider = _Provider(1, _Completer());
    images.of(provider);
    provider.completer.fail();
    expect(errors, hasLength(1));
    // 失败后已摘掉监听: 之后同一个流再出图也不会请求重绘。
    provider.completer.emit();
    expect(changes, 0);

    for (var i = 0; i < 3; i++) {
      expect(images.of(provider), isNull);
    }
    expect(provider.loads, 1);
    expect(errors, hasLength(1));

    PaintingBinding.instance.imageCache.clear();
    images.reset();
    images.of(provider);
    expect(provider.loads, 2);
  });

  test('解析时同步失败也摘掉监听', () {
    final provider = _UncachedProvider(1, _Completer()..fail());
    expect(images.of(provider), isNull);
    expect(errors, hasLength(1));
    expect(provider.completer.listening, isFalse);
  });

  test('超出 capacity 时释放最久未用的一张并摘掉监听', () {
    final a = _Provider(1, _Completer()..emit());
    final b = _Provider(2, _Completer()..emit());
    final c = _Provider(3, _Completer()..emit());
    final imageA = images.of(a)!;
    images.of(b);
    images.of(a); // a 变成最近使用, b 最久未用。
    images.of(c);

    expect(b.completer.listening, isFalse);
    expect(a.completer.listening, isTrue);
    expect(imageA.debugDisposed, isFalse);
    expect(images.of(a), same(imageA));
  });

  test('reset 与 dispose 释放图片; dispose 后出图不再调 onChange', () {
    final provider = _Provider(1, _Completer()..emit());
    final image = images.of(provider)!;
    images.reset();
    expect(image.debugDisposed, isTrue);
    expect(provider.completer.listening, isFalse);

    final pending = _Provider(2, _Completer());
    images.of(pending);
    images.dispose();
    pending.completer.emit();
    expect(changes, 0);
  });
}
