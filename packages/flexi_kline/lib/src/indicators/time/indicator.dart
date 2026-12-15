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

part of 'time.dart';

/// 时间刻度指标图
@CopyWith()
@FlexiSerializable
class TimeIndicator extends TimeBaseIndicator {
  TimeIndicator({
    super.zIndex = 0,
    super.height = defaultTimeIndicatorHeight,
    super.padding = EdgeInsets.zero,
    super.position = DrawPosition.middle,
    // 时间刻度.
    this.timeLabel = const TextAreaConfig(
      style: TextStyle(
        fontSize: defaultTextSize,
        overflow: TextOverflow.ellipsis,
        height: defaultTextHeight,
      ),
      textWidth: 80,
      textAlign: TextAlign.center,
    ),
    this.clipToDrawableRect = true,
    this.showCrossTimeLabel = true,
    this.tickFormatter,
  });

  /// 时间刻度.
  final TextAreaConfig timeLabel;

  /// 确保在时间刻度绘制区域内画图: 启用会启用裁切
  final bool clipToDrawableRect;

  /// 十字线打开时是否在时间轴上画所指蜡烛的时间标签。
  final bool showCrossTimeLabel;

  @JsonKey(includeFromJson: false, includeToJson: false)
  final DateTimeFormatter? tickFormatter;

  @override
  TimePaintObject createPaintObject() => TimePaintObject();

  factory TimeIndicator.fromJson(Map<String, dynamic> json) => _$TimeIndicatorFromJson(json);

  @override
  Map<String, dynamic> toJson() => _$TimeIndicatorToJson(this);
}

/// [TimeIndicator] 的绘制: 时间刻度与十字线处的时间标签。
///
/// 子类可覆写 create* 工厂换样式, 覆写 [formatTimeLabel] 换文本。
class TimePaintObject<T extends TimeIndicator> extends TimeBasePaintObject<T> {
  // ─── 绘制资源与样式 ─────────────────────────────────
  //
  // 不要覆写字段本身(overridden_fields), 换样式覆写对应的 create* 工厂。

  /// 时间刻度标签, 由 [createTimeLabelPainter] 创建。
  @protected
  late final timeLabelPainter = own(createTimeLabelPainter());

  /// 时间刻度标签: 样式取自 [TimeIndicator.timeLabel], 颜色缺省取主题的刻度文本色。
  ///
  /// key 为 (ts, interval, tickFormatter): 宿主换了格式器, 函数身份不同, 文本随之重建。
  /// 约每 60px 一个刻度, 1200px 宽同屏已有 15 个; 容量 64 覆盖桌面宽度, 并给缩放时来回切换的刻度组留余量。
  @protected
  LabelPainter createTimeLabelPainter() {
    return LabelPainter(
      capacity: 64,
      style: () => indicator.timeLabel.toLabelStyle(textColor: theme.ticksTextColor),
    );
  }

  /// 十字线处的时间标签, 由 [createCrossTimeLabelPainter] 创建。
  @protected
  late final crossTimeLabelPainter = own(createCrossTimeLabelPainter());

  /// 十字线处的时间标签: 样式取自十字线的刻度文本配置, 颜色缺省取主题的十字线文本色与底色。
  @protected
  LabelPainter createCrossTimeLabelPainter() {
    return LabelPainter(
      style: () =>
          crossConfig.ticksText.toLabelStyle(textColor: theme.crossTextColor, backgroundColor: theme.crossTextBg),
    );
  }

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size, {required int start, required int end}) {
    if (indicator.clipToDrawableRect) {
      canvas.save();
      canvas.clipRect(drawableRect);
      paintTimeChart(canvas, size, start: start, end: end);
      canvas.restore();
    } else {
      paintTimeChart(canvas, size, start: start, end: end);
    }
  }

  @override
  void paintCross(Canvas canvas, Offset offset, {FlexiCandleModel? model}) {
    if (!indicator.showCrossTimeLabel) return;
    final selectedModel = model ?? offsetToCandle(offset);
    final interval = klineData.interval;
    if (selectedModel == null || !interval.isValid) return;

    crossTimeLabelPainter.paint(
      canvas,
      (selectedModel.ts, interval, indicator.tickFormatter),
      build: () => formatTimeLabel(selectedModel, interval),
      anchor: Offset(offset.dx, chartRect.top + height / 2),
      align: Alignment.center,
    );
  }

  // ─── 时间刻度 ───────────────────────────────────────

  /// 两个时间刻度间隔的蜡烛数
  @protected
  int get timeLabelIntervalCount {
    return math.max(1, (math.max(60, indicator.timeLabel.textWidth ?? 0) / candleActualWidth).round());
  }

  /// 绘制 [start, end) 内的时间刻度, 每 [timeLabelIntervalCount] 根一个。
  @protected
  void paintTimeChart(Canvas canvas, Size size, {required int start, required int end}) {
    final data = klineData;
    final interval = data.interval;
    if (!interval.isValid) return;
    final formatter = indicator.tickFormatter;
    final dy = chartRect.top + height / 2;
    final step = timeLabelIntervalCount;
    // 标签以最新一根为锚点, 最新蜡烛下方恒有刻度; 加载历史不改变距最新根的根数, 标签不跳。
    final latestIndex = data.length - 1;
    for (var i = start; i < end; i++) {
      if ((latestIndex - i) % step != 0) continue;
      final model = data.list[i];
      timeLabelPainter.paint(
        canvas,
        (model.ts, interval, formatter),
        build: () => formatTimeLabel(model, interval),
        anchor: Offset(indexToDx(i), dy),
        align: Alignment.center,
      );
    }
  }

  /// 时间刻度与十字线时间标签的文本, 默认优先用 [TimeIndicator.tickFormatter]。
  ///
  /// 仅在缓存未命中时调用, 结果须只由 (ts, interval, tickFormatter) 决定。
  @protected
  String formatTimeLabel(FlexiCandleModel model, ITimeInterval interval) {
    if (indicator.tickFormatter != null) {
      return indicator.tickFormatter!.call(model.dateTime, interval);
    }
    return model.formatDateTime(interval);
  }
}
