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

import 'dart:async';
import 'dart:math' as math;

import 'package:flexi_formatter/flexi_formatter.dart';
import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter/widgets.dart' show TickerModeData;

import '../config/export.dart';
import '../constant.dart';
import '../data/kline_data.dart';
import '../extension/export.dart';
import '../framework/export.dart';
import '../framework/kline_data_pipeline.dart';
import '../model/export.dart';
import '../types.dart';
import '../utils/algorithm_util.dart' show yAxisFollowFactor;
import '../utils/convert_util.dart' show parseCurve;
import '../utils/platform_util.dart';

part 'binding_base.dart';
part 'chart.dart';
part 'cross.dart';
part 'draw.dart';
part 'draw_context.dart';
part 'grid.dart';
part 'paint_context.dart';
part 'setting.dart';
part 'state.dart';
