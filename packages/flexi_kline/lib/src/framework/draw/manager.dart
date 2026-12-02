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

part of 'overlay.dart';

/// Overlay 管理：持久化/加载、品种切换时保存/恢复、HitTest 列表、DrawObjectBuilder 注册
final class OverlayDrawObjectManager with FlexiLog {
  OverlayDrawObjectManager({
    required this.configuration,
    IFlexiLogger? logger,
  }) {
    this.logger = logger;
    final drawObjectbuilders = configuration.drawObjectBuilders;
    for (final MapEntry(key: type, value: builder) in drawObjectbuilders.entries) {
      registerDrawOverlayObjectBuilder(type, builder);
    }
  }

  final IConfiguration configuration;

  IFlexiKlineTheme get theme => configuration.theme;

  @override
  String get logTag => 'OverlayDrawObjectManager';

  /// DrawType的Overlay对应DrawObject的构建生成器集合
  final Map<IDrawType, DrawObjectBuilder> _overlayBuilders = {};

  Iterable<IDrawType>? _supportDrawTypes;
  Iterable<IDrawType> get supportDrawTypes {
    return _supportDrawTypes ??= _overlayBuilders.keys;
  }

  Map<String, Iterable<IDrawType>>? _supportDrawGroupTypes;
  Map<String, Iterable<IDrawType>> get supportDrawGroupTypes {
    if (_supportDrawGroupTypes == null || _supportDrawGroupTypes!.isEmpty) {
      final groupMap = <String, Set<IDrawType>>{};
      for (final type in supportDrawTypes) {
        final set = groupMap[type.groupId] ??= LinkedHashSet<IDrawType>(
          equals: (p0, p1) {
            return p0.groupId == p1.groupId && p0.id == p1.id && p0.steps == p1.steps;
          },
        );
        set.add(type);
      }
      _supportDrawGroupTypes = groupMap;
    }
    return _supportDrawGroupTypes!;
  }

  /// 自定义[IDrawType]构建器
  void registerDrawOverlayObjectBuilder(
    IDrawType type,
    DrawObjectBuilder builder,
  ) {
    _overlayBuilders[type] = builder;
    _supportDrawTypes = null;
    _supportDrawGroupTypes = null;
  }

  /// 当前KlineData唯一标识
  String _instId = '';

  /// 当前[_instId]对应[Overlay]集合
  final _overlayObjectList = SortableHashSet<DrawObject>();
  Iterable<DrawObject> get overlayObjectList => _overlayObjectList;
  Iterable<DrawObject> get overlayObjectReversedList {
    return _overlayObjectList.reversed;
  }

  bool get hasObject => _overlayObjectList.isNotEmpty;

  /// 品种切换时保存旧 Overlay 并加载新品种的 Overlay
  void onSymbolChanged(KlineSpec spec, DrawConfig config) {
    if (spec.symbol.isEmpty || spec.symbol == _instId) return;
    logd('onSymbolChanged $_instId => ${spec.symbol}');
    // 缓存上一次OverlayObject到本地.
    if (_instId.isNotEmpty && hasObject) {
      storeAndCleanAllDrawObject();
    }
    // 加载新的OverlayObject.
    _overlayObjectList.clear();
    _instId = spec.symbol;
    final list = configuration.getDrawOverlayList(_instId);
    for (final overlay in list) {
      final object = generateDrawObject(overlay, config);
      if (object != null) {
        addDrawObject(object);
      }
    }
  }

  /// 将当前[Overlay]列表缓存到本地
  void storeDrawOverlaysConfig() {
    configuration.saveDrawOverlayList(
      _instId,
      _overlayObjectList.map((obj) => obj._overlay),
    );
  }

  /// 从本地缓存重新加载OverlayObject列表
  void updateDrawOverlaysConfig(DrawConfig config) {
    _overlayObjectList.clear();
    final list = configuration.getDrawOverlayList(_instId);
    for (final overlay in list) {
      final object = generateDrawObject(overlay, config);
      if (object != null) {
        addDrawObject(object);
      }
    }
  }

  /// reset 列表中全部 DrawObject 的资源; 尚未入列表的半成品归 `DrawState`, 由持有者 reset。
  void resetPaintResources() {
    for (final obj in _overlayObjectList) {
      obj.doResetResources();
    }
  }

  void dispose() {
    for (final obj in _overlayObjectList) {
      obj.dispose();
    }
    _overlayObjectList.clear();
  }

  /// 清理当前所有的Overlay.
  void storeAndCleanAllDrawObject() {
    storeDrawOverlaysConfig();
    for (final obj in _overlayObjectList) {
      obj.dispose();
    }
    _overlayObjectList.clear();
  }

  /// 通过[type]创建Overlay.
  DrawObject? createDrawObject(
    IDrawType type, {
    required DrawConfig drawConfig,
  }) {
    return generateDrawObject(
      Overlay.fromType(
        key: _instId,
        type: type,
        line: drawConfig.drawLine.ensure(theme.drawToolColor),
      ),
      drawConfig,
    );
  }

  DrawObject? generateDrawObject(Overlay overlay, DrawConfig config) {
    final builder = _overlayBuilders[overlay.type];
    if (builder == null) return null;
    final object = builder.call(overlay, config);
    object?.doDidChangeTheme(configuration.theme);
    return object;
  }

  /// 添加新的[object].
  /// [replaceIfPresent] true: 如果[object]已存在替换之; 否则不处理.
  /// [addToTop] true: 添加[object]并保持在顶层绘制.
  void addDrawObject(
    DrawObject object, {
    bool replaceIfPresent = true,
    bool addToTop = false,
  }) {
    // 先入集合，再调整层级——对尚未在集合中的对象调 moveToTop 只会空转 resetSort。
    final old = _overlayObjectList.append(
      object,
      replaceIfPresent: replaceIfPresent,
    );
    old?.dispose();
    if (addToTop) moveToTop(object);
  }

  void removeAllDrawObjects() {
    dispose();
    configuration.delDrawOverlayList(_instId);
  }

  bool removeDrawObject(DrawObject object) {
    final removed = _overlayObjectList.remove(object);
    if (removed) {
      object.dispose();
      configuration.saveDrawOverlayList(
        _instId,
        _overlayObjectList.map((e) => e._overlay),
      );
    }
    return removed;
  }

  void resetObjectListSort() => _overlayObjectList.resetSort();

  void moveToTop(DrawObject object) {
    final last = _overlayObjectList.lastOrNull;
    if (last == object) return;
    object._overlay.zIndex = (last?.zIndex ?? drawObjectDefaultZIndex) + 1;
    resetObjectListSort();
  }

  void moveToBottom(DrawObject object) {
    final first = _overlayObjectList.firstOrNull;
    if (first == object) return;
    object._overlay.zIndex = (first?.zIndex ?? drawObjectDefaultZIndex) - 1;
    resetObjectListSort();
  }

  bool isOnTop(DrawObject<Overlay> object) {
    final last = _overlayObjectList.lastOrNull;
    return last == object;
  }

  bool isOnBottom(DrawObject<Overlay> object) {
    final first = _overlayObjectList.firstOrNull;
    return first == object;
  }
}
