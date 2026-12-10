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

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../foundation/paint_resource.dart';

/// 把 [ImageProvider](如 `NetworkImage`)解析成画布可用的 [ui.Image], 交给 `ImagePainter` 或 `RawImageSpan`。
///
/// 画布只在有人请求时重绘, 图片异步就绪时调 onChange 请求重绘(在绘制对象里传 `setState`);
/// 命中 [ImageCache] 时 [of] 当次就返回图片, 不调 onChange。解码与内存交给 [ImageCache],
/// 解码尺寸用 `ResizeImage` 或 provider 自身的参数控制。
///
/// 失败后记住失败, 不再解析: 画布平移时每帧都会调 [of], 自动重试等于每帧发一次请求;
/// [reset] 后重新解析。最多保留 capacity 张, 超出时释放最久未用的一张; 失败记录同样占位、同样被淘汰,
/// 淘汰后再遇到该 provider 会重新请求, 同时在用的图片数应不超过 capacity。
///
/// 图片放进 `RawImageSpan` 时, 标签的 key 要带上图片(如 `(text, image)`), 否则就绪后命中旧排版;
/// 未就绪时用同尺寸的占位 span, 标签宽度在加载前后不变。
final class ProviderImage implements PaintResource {
  ProviderImage({
    required VoidCallback onChange,
    this.configuration = ImageConfiguration.empty,
    this.capacity = 8,
    ImageErrorListener? onError,
  }) : assert(capacity > 0),
       _onChange = onChange,
       _onError = onError;

  /// 解析时传给 [ImageProvider.resolve] 的配置, 如 devicePixelRatio。
  final ImageConfiguration configuration;

  /// 同时保留的图片数上限。
  final int capacity;

  final VoidCallback _onChange;
  final ImageErrorListener? _onError;

  /// 按最近使用排序, 最久未用的在最前。
  final _entries = <ImageProvider, _Entry>{};

  bool _disposed = false;

  /// [provider] 已解码的图片; 首次调用开始解析, 未就绪或失败时返回 null。
  ///
  /// 按 provider 的 `==` 复用; 返回的图片归本对象所有, 调用方不要 dispose。
  ui.Image? of(ImageProvider provider) {
    assert(!_disposed, 'ProviderImage.of() called after dispose().');
    var entry = _entries.remove(provider);
    if (entry == null) {
      entry = _Entry(this);
      _entries[provider] = entry;
      while (_entries.length > capacity) {
        _entries.remove(_entries.keys.first)!.release();
      }
      entry.resolve(provider, configuration);
    } else {
      _entries[provider] = entry;
    }
    return entry.info?.image;
  }

  /// 释放全部图片并清空失败记录, 下次 [of] 重新解析。
  @override
  void reset() {
    for (final entry in _entries.values) {
      entry.release();
    }
    _entries.clear();
  }

  /// 同 [reset], 之后不再调 onChange。
  @override
  void dispose() {
    _disposed = true;
    reset();
  }
}

final class _Entry {
  _Entry(this._owner);

  final ProviderImage _owner;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? info;
  bool _released = false;

  void resolve(ImageProvider provider, ImageConfiguration configuration) {
    final listener = _listener = ImageStreamListener(_onImage, onError: _onError);
    // 先记下流再挂监听: 已失败的流会在 addListener 内同步回调 _onError, 那时要能摘掉监听。
    final stream = _stream = provider.resolve(configuration);
    stream.addListener(listener);
  }

  void _onImage(ImageInfo image, bool synchronousCall) {
    if (_released) {
      image.dispose();
      return;
    }
    info?.dispose();
    info = image;
    // 同步回调发生在 of() 内, 通常处于绘制阶段, 本帧已能画上, 此时请求重绘会触发断言。
    if (!synchronousCall && !_owner._disposed) _owner._onChange();
  }

  void _onError(Object error, StackTrace? stackTrace) {
    // 摘掉监听即记住失败: 条目留在表里, of() 命中后返回 null, 不再解析。
    _detach();
    final onError = _owner._onError;
    if (onError != null) {
      onError(error, stackTrace);
    } else {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'flexi_painting',
          context: ErrorDescription('while resolving an image for ProviderImage'),
        ),
      );
    }
  }

  void _detach() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  void release() {
    _released = true;
    _detach();
    info?.dispose();
    info = null;
  }
}
