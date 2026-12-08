// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'volume.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$VolumeIndicatorCWProxy {
  VolumeIndicator zIndex(int zIndex);

  VolumeIndicator height(double height);

  VolumeIndicator padding(EdgeInsets padding);

  VolumeIndicator heightRatio(double heightRatio);

  VolumeIndicator tips(TipsConfig tips);

  VolumeIndicator opacity(double opacity);

  VolumeIndicator tipsPadding(EdgeInsets tipsPadding);

  VolumeIndicator precision(int precision);

  /// Creates a new instance with the provided field values.
  /// Passing `null` to a nullable field nullifies it, while `null` for a non-nullable field is ignored. To update a single field use `VolumeIndicator(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// VolumeIndicator(...).copyWith(id: 12, name: "My name")
  /// ```
  VolumeIndicator call({
    int zIndex,
    double height,
    EdgeInsets padding,
    double heightRatio,
    TipsConfig tips,
    double opacity,
    EdgeInsets tipsPadding,
    int precision,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfVolumeIndicator.copyWith(...)` or call `instanceOfVolumeIndicator.copyWith.fieldName(value)` for a single field.
class _$VolumeIndicatorCWProxyImpl implements _$VolumeIndicatorCWProxy {
  const _$VolumeIndicatorCWProxyImpl(this._value);

  final VolumeIndicator _value;

  @override
  VolumeIndicator zIndex(int zIndex) => call(zIndex: zIndex);

  @override
  VolumeIndicator height(double height) => call(height: height);

  @override
  VolumeIndicator padding(EdgeInsets padding) => call(padding: padding);

  @override
  VolumeIndicator heightRatio(double heightRatio) =>
      call(heightRatio: heightRatio);

  @override
  VolumeIndicator tips(TipsConfig tips) => call(tips: tips);

  @override
  VolumeIndicator opacity(double opacity) => call(opacity: opacity);

  @override
  VolumeIndicator tipsPadding(EdgeInsets tipsPadding) =>
      call(tipsPadding: tipsPadding);

  @override
  VolumeIndicator precision(int precision) => call(precision: precision);

  /// Creates a new instance with the provided field values.
  /// Passing `null` to a nullable field nullifies it, while `null` for a non-nullable field is ignored. To update a single field use `VolumeIndicator(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// VolumeIndicator(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  VolumeIndicator call({
    Object? zIndex = const $CopyWithPlaceholder(),
    Object? height = const $CopyWithPlaceholder(),
    Object? padding = const $CopyWithPlaceholder(),
    Object? heightRatio = const $CopyWithPlaceholder(),
    Object? tips = const $CopyWithPlaceholder(),
    Object? opacity = const $CopyWithPlaceholder(),
    Object? tipsPadding = const $CopyWithPlaceholder(),
    Object? precision = const $CopyWithPlaceholder(),
  }) {
    return VolumeIndicator(
      zIndex: zIndex == const $CopyWithPlaceholder() || zIndex == null
          ? _value.zIndex
          // ignore: cast_nullable_to_non_nullable
          : zIndex as int,
      height: height == const $CopyWithPlaceholder() || height == null
          ? _value.height
          // ignore: cast_nullable_to_non_nullable
          : height as double,
      padding: padding == const $CopyWithPlaceholder() || padding == null
          ? _value.padding
          // ignore: cast_nullable_to_non_nullable
          : padding as EdgeInsets,
      heightRatio:
          heightRatio == const $CopyWithPlaceholder() || heightRatio == null
          ? _value.heightRatio
          // ignore: cast_nullable_to_non_nullable
          : heightRatio as double,
      tips: tips == const $CopyWithPlaceholder() || tips == null
          ? _value.tips
          // ignore: cast_nullable_to_non_nullable
          : tips as TipsConfig,
      opacity: opacity == const $CopyWithPlaceholder() || opacity == null
          ? _value.opacity
          // ignore: cast_nullable_to_non_nullable
          : opacity as double,
      tipsPadding:
          tipsPadding == const $CopyWithPlaceholder() || tipsPadding == null
          ? _value.tipsPadding
          // ignore: cast_nullable_to_non_nullable
          : tipsPadding as EdgeInsets,
      precision: precision == const $CopyWithPlaceholder() || precision == null
          ? _value.precision
          // ignore: cast_nullable_to_non_nullable
          : precision as int,
    );
  }
}

extension $VolumeIndicatorCopyWith on VolumeIndicator {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfVolumeIndicator.copyWith(...)` or `instanceOfVolumeIndicator.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$VolumeIndicatorCWProxy get copyWith => _$VolumeIndicatorCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

VolumeIndicator _$VolumeIndicatorFromJson(Map<String, dynamic> json) =>
    VolumeIndicator(
      zIndex: (json['zIndex'] as num?)?.toInt() ?? -2,
      height: (json['height'] as num?)?.toDouble() ?? defaultSubIndicatorHeight,
      padding: json['padding'] == null
          ? defaultMainIndicatorPadding
          : const EdgeInsetsConverter().fromJson(
              json['padding'] as Map<String, dynamic>,
            ),
      heightRatio: (json['heightRatio'] as num?)?.toDouble() ?? 0.2,
      tips: json['tips'] == null
          ? const TipsConfig(
              label: 'Vol:$nbsp',
              precision: 4,
              style: TextStyle(
                fontSize: defaultTextSize,
                overflow: TextOverflow.ellipsis,
                height: defaultTextHeight,
              ),
            )
          : TipsConfig.fromJson(json['tips'] as Map<String, dynamic>),
      opacity: (json['opacity'] as num?)?.toDouble() ?? 0.5,
      tipsPadding: json['tipsPadding'] == null
          ? defaultTipsPadding
          : const EdgeInsetsConverter().fromJson(
              json['tipsPadding'] as Map<String, dynamic>,
            ),
      precision: (json['precision'] as num?)?.toInt() ?? 4,
    );

Map<String, dynamic> _$VolumeIndicatorToJson(VolumeIndicator instance) =>
    <String, dynamic>{
      'height': instance.height,
      'padding': const EdgeInsetsConverter().toJson(instance.padding),
      'zIndex': instance.zIndex,
      'heightRatio': instance.heightRatio,
      'tips': instance.tips.toJson(),
      'opacity': instance.opacity,
      'tipsPadding': const EdgeInsetsConverter().toJson(instance.tipsPadding),
      'precision': instance.precision,
    };
