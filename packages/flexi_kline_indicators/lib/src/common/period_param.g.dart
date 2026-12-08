// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'period_param.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$PeriodParamCWProxy {
  PeriodParam period(int period);

  PeriodParam color(Color color);

  PeriodParam label(String? label);

  PeriodParam lineWidth(double? lineWidth);

  /// Creates a new instance with the provided field values.
  /// Passing `null` to a nullable field nullifies it, while `null` for a non-nullable field is ignored. To update a single field use `PeriodParam(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// PeriodParam(...).copyWith(id: 12, name: "My name")
  /// ```
  PeriodParam call({int period, Color color, String? label, double? lineWidth});
}

/// Callable proxy for `copyWith` functionality.
/// Use as `instanceOfPeriodParam.copyWith(...)` or call `instanceOfPeriodParam.copyWith.fieldName(value)` for a single field.
class _$PeriodParamCWProxyImpl implements _$PeriodParamCWProxy {
  const _$PeriodParamCWProxyImpl(this._value);

  final PeriodParam _value;

  @override
  PeriodParam period(int period) => call(period: period);

  @override
  PeriodParam color(Color color) => call(color: color);

  @override
  PeriodParam label(String? label) => call(label: label);

  @override
  PeriodParam lineWidth(double? lineWidth) => call(lineWidth: lineWidth);

  /// Creates a new instance with the provided field values.
  /// Passing `null` to a nullable field nullifies it, while `null` for a non-nullable field is ignored. To update a single field use `PeriodParam(...).copyWith.fieldName(value)`.
  ///
  /// Example:
  /// ```dart
  /// PeriodParam(...).copyWith(id: 12, name: "My name")
  /// ```
  @override
  PeriodParam call({
    Object? period = const $CopyWithPlaceholder(),
    Object? color = const $CopyWithPlaceholder(),
    Object? label = const $CopyWithPlaceholder(),
    Object? lineWidth = const $CopyWithPlaceholder(),
  }) {
    return PeriodParam(
      period: period == const $CopyWithPlaceholder() || period == null
          ? _value.period
          // ignore: cast_nullable_to_non_nullable
          : period as int,
      color: color == const $CopyWithPlaceholder() || color == null
          ? _value.color
          // ignore: cast_nullable_to_non_nullable
          : color as Color,
      label: label == const $CopyWithPlaceholder()
          ? _value.label
          // ignore: cast_nullable_to_non_nullable
          : label as String?,
      lineWidth: lineWidth == const $CopyWithPlaceholder()
          ? _value.lineWidth
          // ignore: cast_nullable_to_non_nullable
          : lineWidth as double?,
    );
  }
}

extension $PeriodParamCopyWith on PeriodParam {
  /// Returns a callable class used to build a new instance with modified fields.
  /// Example: `instanceOfPeriodParam.copyWith(...)` or `instanceOfPeriodParam.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$PeriodParamCWProxy get copyWith => _$PeriodParamCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PeriodParam _$PeriodParamFromJson(Map<String, dynamic> json) => PeriodParam(
  period: (json['period'] as num).toInt(),
  color: const ColorConverter().fromJson(json['color'] as String),
  label: json['label'] as String?,
  lineWidth: (json['lineWidth'] as num?)?.toDouble(),
);

Map<String, dynamic> _$PeriodParamToJson(PeriodParam instance) =>
    <String, dynamic>{
      'period': instance.period,
      'color': const ColorConverter().toJson(instance.color),
      'label': ?instance.label,
      'lineWidth': ?instance.lineWidth,
    };
