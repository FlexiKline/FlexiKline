// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ma.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$MAIndicatorCWProxy {
  MAIndicator zIndex(int zIndex);

  MAIndicator height(double height);

  MAIndicator padding(EdgeInsets padding);

  MAIndicator calcParam(List<PeriodParam> calcParam);

  MAIndicator precision(int? precision);

  MAIndicator tipsPadding(EdgeInsets tipsPadding);

  MAIndicator lineWidth(double lineWidth);

  MAIndicator tipsStyle(TextStyle tipsStyle);

  /// Creates a new instance with the provided field values.
  /// Passing `null` to a nullable field nullifies it, while `null` for a non-nullable field is ignored. To update a single field use `MAIndicator(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// MAIndicator(...).copyWith(id: 12, name: "My name")
  /// ```
  MAIndicator call({
    int zIndex,
    double height,
    EdgeInsets padding,
    List<PeriodParam> calcParam,
    int? precision,
    EdgeInsets tipsPadding,
    double lineWidth,
    TextStyle tipsStyle,
  });
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfMAIndicator.copyWith(...)` or call `instanceOfMAIndicator.copyWith.fieldName(value)` for a single field.
class _$MAIndicatorCWProxyImpl implements _$MAIndicatorCWProxy {
  const _$MAIndicatorCWProxyImpl(this._value);

  final MAIndicator _value;

  @override
  MAIndicator zIndex(int zIndex) => call(zIndex: zIndex);

  @override
  MAIndicator height(double height) => call(height: height);

  @override
  MAIndicator padding(EdgeInsets padding) => call(padding: padding);

  @override
  MAIndicator calcParam(List<PeriodParam> calcParam) =>
      call(calcParam: calcParam);

  @override
  MAIndicator precision(int? precision) => call(precision: precision);

  @override
  MAIndicator tipsPadding(EdgeInsets tipsPadding) =>
      call(tipsPadding: tipsPadding);

  @override
  MAIndicator lineWidth(double lineWidth) => call(lineWidth: lineWidth);

  @override
  MAIndicator tipsStyle(TextStyle tipsStyle) => call(tipsStyle: tipsStyle);

  /// Creates a new instance with the provided field values.
  /// Passing `null` to a nullable field nullifies it, while `null` for a non-nullable field is ignored. To update a single field use `MAIndicator(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// MAIndicator(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  MAIndicator call({
    Object? zIndex = const $CopyWithPlaceholder(),
    Object? height = const $CopyWithPlaceholder(),
    Object? padding = const $CopyWithPlaceholder(),
    Object? calcParam = const $CopyWithPlaceholder(),
    Object? precision = const $CopyWithPlaceholder(),
    Object? tipsPadding = const $CopyWithPlaceholder(),
    Object? lineWidth = const $CopyWithPlaceholder(),
    Object? tipsStyle = const $CopyWithPlaceholder(),
  }) {
    return MAIndicator(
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
      calcParam: calcParam == const $CopyWithPlaceholder() || calcParam == null
          ? _value.calcParam
          // ignore: cast_nullable_to_non_nullable
          : calcParam as List<PeriodParam>,
      precision: precision == const $CopyWithPlaceholder()
          ? _value.precision
          // ignore: cast_nullable_to_non_nullable
          : precision as int?,
      tipsPadding:
          tipsPadding == const $CopyWithPlaceholder() || tipsPadding == null
          ? _value.tipsPadding
          // ignore: cast_nullable_to_non_nullable
          : tipsPadding as EdgeInsets,
      lineWidth: lineWidth == const $CopyWithPlaceholder() || lineWidth == null
          ? _value.lineWidth
          // ignore: cast_nullable_to_non_nullable
          : lineWidth as double,
      tipsStyle: tipsStyle == const $CopyWithPlaceholder() || tipsStyle == null
          ? _value.tipsStyle
          // ignore: cast_nullable_to_non_nullable
          : tipsStyle as TextStyle,
    );
  }
}

extension $MAIndicatorCopyWith on MAIndicator {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfMAIndicator.copyWith(...)` or `instanceOfMAIndicator.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$MAIndicatorCWProxy get copyWith => _$MAIndicatorCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MAIndicator _$MAIndicatorFromJson(Map<String, dynamic> json) => MAIndicator(
  zIndex: (json['zIndex'] as num?)?.toInt() ?? 0,
  height: (json['height'] as num?)?.toDouble() ?? defaultMainIndicatorHeight,
  padding: json['padding'] == null
      ? defaultMainIndicatorPadding
      : const EdgeInsetsConverter().fromJson(
          json['padding'] as Map<String, dynamic>,
        ),
  calcParam:
      (json['calcParam'] as List<dynamic>?)
          ?.map((e) => PeriodParam.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [
        PeriodParam(period: 5, color: Color(0xFFDD93E2)),
        PeriodParam(period: 10, color: Color(0xFFFCA744)),
        PeriodParam(period: 30, color: Color(0xFF6951FF)),
        PeriodParam(period: 60, color: Color(0xFFF15866)),
      ],
  precision: (json['precision'] as num?)?.toInt(),
  tipsPadding: json['tipsPadding'] == null
      ? defaultTipsPadding
      : const EdgeInsetsConverter().fromJson(
          json['tipsPadding'] as Map<String, dynamic>,
        ),
  lineWidth:
      (json['lineWidth'] as num?)?.toDouble() ?? defaultIndicatorLineWidth,
  tipsStyle: json['tipsStyle'] == null
      ? const TextStyle(
          fontSize: defaultTextSize,
          overflow: TextOverflow.ellipsis,
          height: defaultTipsTextHeight,
        )
      : const TextStyleConverter().fromJson(
          json['tipsStyle'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$MAIndicatorToJson(MAIndicator instance) =>
    <String, dynamic>{
      'height': instance.height,
      'padding': const EdgeInsetsConverter().toJson(instance.padding),
      'zIndex': instance.zIndex,
      'calcParam': instance.calcParam.map((e) => e.toJson()).toList(),
      'precision': ?instance.precision,
      'tipsPadding': const EdgeInsetsConverter().toJson(instance.tipsPadding),
      'lineWidth': instance.lineWidth,
      'tipsStyle': const TextStyleConverter().toJson(instance.tipsStyle),
    };
