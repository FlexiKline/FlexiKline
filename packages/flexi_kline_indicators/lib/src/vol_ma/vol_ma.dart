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

library;

import 'dart:math' as math;

import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:flexi_formatter/flexi_formatter.dart';
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/painting.dart';

import '../common/paint.dart';
import '../common/period_param.dart';

part 'indicator.dart';
part 'calculator.dart';
part 'vol_ma.g.dart';

const volMaIndicatorKey = ComputedIndicatorKey('volMa', label: 'MAVOL');
