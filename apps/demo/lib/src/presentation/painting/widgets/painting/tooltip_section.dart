import 'package:flexi_painting/flexi_painting.dart';
import 'package:flutter/material.dart';

import '../section.dart';

/// [TooltipPainter]: 两列卡片, 返回卡片与逐行矩形, 行矩形可直接作点击命中区。
class TooltipSection extends StatelessWidget {
  const TooltipSection({super.key});

  @override
  Widget build(BuildContext context) => PaintingSection(
    title: 'Tooltip',
    caption:
        '单行可单独着色; 点击某行高亮, 命中区来自行矩形。示例中最长的 value(Time)与最长的 label(Amplitude)不在同一行。'
        '下方切换 alignment: start / center / end 按最宽一行定宽后整体排布, spaceBetween 两端对齐, '
        'spaceAround 两列定宽、两列各自左右贴边, spaceEvenly 同样两列定宽, label 右对齐、value 左对齐, 向中缝靠拢。'
        '打开 maxContentWidth 后内容区限宽 140, 只压缩 value 列, 过长的 value 换行。'
        '打开 rowSpacing 后相邻行间隔 4, 行矩形仍是各行自身高度。',
    height: 136,
    create: _TooltipPainter.new,
    onTap: (painter, position) => painter.select(position),
    footer: (painter) => _AlignmentPicker(painter: painter),
  );
}

/// alignment、maxContentWidth 与 rowSpacing 切换按钮。
class _AlignmentPicker extends StatefulWidget {
  const _AlignmentPicker({required this.painter});

  final _TooltipPainter painter;

  @override
  State<_AlignmentPicker> createState() => _AlignmentPickerState();
}

class _AlignmentPickerState extends State<_AlignmentPicker> {
  @override
  Widget build(BuildContext context) {
    final painter = widget.painter;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final alignment in _TooltipPainter.alignmentOptions)
          ChoiceChip(
            label: Text(alignment.name),
            selected: alignment == painter.alignment,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            onSelected: (_) => setState(() => painter.setAlignment(alignment)),
          ),
        _toggle('maxContentWidth', painter.limited, painter.setLimited),
        _toggle('rowSpacing', painter.spaced, painter.setSpaced),
      ],
    );
  }

  Widget _toggle(String label, bool selected, ValueChanged<bool> onSelected) => FilterChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    labelPadding: const EdgeInsets.symmetric(horizontal: 6),
    onSelected: (value) => setState(() => onSelected(value)),
  );
}

class _TooltipPainter extends SectionPainter {
  static const alignmentOptions = [
    MainAxisAlignment.start,
    MainAxisAlignment.center,
    MainAxisAlignment.end,
    MainAxisAlignment.spaceBetween,
    MainAxisAlignment.spaceAround,
    MainAxisAlignment.spaceEvenly,
  ];

  static const _limitedWidth = 140.0;
  static const _rowSpacing = 4.0;

  // ─── 状态 ───────────────────────────────────────────

  MainAxisAlignment _alignment = MainAxisAlignment.spaceBetween;

  /// 上一帧画出的行矩形, 供点击命中。
  List<Rect> _rows = const [];
  int? _selected;

  /// 内容区限宽, 用于演示 value 列压缩换行。
  bool _limited = false;

  /// 相邻行间隔 [_rowSpacing]。
  bool _spaced = false;

  MainAxisAlignment get alignment => _alignment;

  bool get limited => _limited;

  bool get spaced => _spaced;

  void setSpaced(bool value) {
    if (value == _spaced) return;
    _spaced = value;
    markNeedsPaint();
  }

  void setLimited(bool value) {
    if (value == _limited) return;
    _limited = value;
    markNeedsPaint();
  }

  void setAlignment(MainAxisAlignment value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsPaint();
  }

  void select(Offset position) {
    final index = _rows.indexWhere((row) => row.inflate(2).contains(position));
    _selected = index < 0 ? null : index;
    markNeedsPaint();
  }

  // ─── 绘制资源与样式 ─────────────────────────────────

  late final _tooltipPainter = own(TooltipPainter());

  // ─── 绘制编排 ───────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;
    final up = TextStyle(fontSize: 11, color: c.primary);
    final card = _tooltipPainter.paintWith(
      canvas,
      [
        (label: 'Time', labelStyle: null, value: '2026-10-09 14:30', valueStyle: null),
        (label: 'Open', labelStyle: null, value: '1234.50', valueStyle: null),
        (label: 'Close', labelStyle: null, value: '1240.00', valueStyle: up),
        (label: 'Change', labelStyle: null, value: '+0.45%', valueStyle: up),
        (label: 'Amplitude', labelStyle: null, value: '1.8%', valueStyle: null),
      ],
      TooltipStyle(
        text: TextStyle(fontSize: 11, color: c.onSurface),
        spacing: 12,
        rowSpacing: _spaced ? _rowSpacing : 0,
        alignment: _alignment,
        decoration: ShapeDecoration(
          color: c.surfaceContainerHighest,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      anchor: Offset(size.width / 2, 0),
      align: Alignment.topCenter,
      maxContentWidth: _limited ? _limitedWidth : double.infinity,
    );
    final selected = _selected;
    if (selected != null) {
      canvas.drawRect(card.rows[selected], Paint()..color = c.primary.withValues(alpha: 0.2));
    }
    _rows = card.rows;
  }
}
