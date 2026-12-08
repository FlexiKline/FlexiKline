import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter/material.dart';

/// 指标切换栏: 主区指标在左, 副区指标在右, 点击切换显隐。
///
/// 可选指标取自 [controller] 的配置。
///
/// 激活集合在 `FlexiKlineWidget` 挂载时才建立, 本栏必须排在它之后构建, 否则读取激活集合会抛
/// `LateInitializationError`。
class KlineIndicatorBar extends StatefulWidget {
  const KlineIndicatorBar({
    super.key,
    required this.controller,
  });

  final FlexiKlineController controller;

  @override
  State<KlineIndicatorBar> createState() => _KlineIndicatorBarState();
}

class _KlineIndicatorBarState extends State<KlineIndicatorBar> {
  FlexiKlineController get _controller => widget.controller;

  void _toggleMain(IIndicatorKey key) {
    _controller.mainIndicatorKeys.contains(key)
        ? _controller.hideMainIndicator(key)
        : _controller.showMainIndicator(key);
    setState(() {});
  }

  void _toggleSub(IIndicatorKey key) {
    _controller.subIndicatorKeys.contains(key) ? _controller.hideSubIndicator(key) : _controller.showSubIndicator(key);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mainKeys = _controller.mainIndicatorKeys.toSet();
    final subKeys = _controller.subIndicatorKeys.toSet();
    return Container(
      height: 36,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant, width: 0.5)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: [
          for (final key in _controller.getSupportMainIndicatorKeys())
            _IndicatorItem(
              label: key.label,
              selected: mainKeys.contains(key),
              onTap: () => _toggleMain(key),
            ),
          Center(
            child: Container(
              width: 0.5,
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: colors.outlineVariant,
            ),
          ),
          for (final key in _controller.getSupportSubIndicatorKeys())
            _IndicatorItem(
              label: key.label,
              selected: subKeys.contains(key),
              onTap: () => _toggleSub(key),
            ),
        ],
      ),
    );
  }
}

class _IndicatorItem extends StatelessWidget {
  const _IndicatorItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap.throttle(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            color: selected ? colors.onSurface : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
