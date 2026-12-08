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

part of 'macd.dart';

@CopyWith()
@FlexiSerializable
final class MACDParam extends Equatable {
  final int s;
  final int l;
  final int m;

  const MACDParam({required this.s, required this.l, required this.m});

  /// 首值种子(通达信): 从第一根起出值，有 1 根数据即可。
  /// `l > s` 保留: DIF 定义为快线减慢线。
  bool isValid(int len) => s > 0 && l > s && m > 0 && len > 0;

  factory MACDParam.fromJson(Map<String, dynamic> json) => _$MACDParamFromJson(json);
  Map<String, dynamic> toJson() => _$MACDParamToJson(this);

  @override
  bool? get stringify => true;

  @override
  List<Object?> get props => [s, l, m];
}
