import 'package:flutter/material.dart';

import '../../widgets/theme_toggle_button.dart';
import 'widgets/mini_candle_kline_section.dart';

/// 小 K 线用法页: 纵向滚动, 每种形态一个固定高度的区域, 后续形态往 [ListView] 追加。
class MiniKlinePage extends StatelessWidget {
  const MiniKlinePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('小 K 线'),
        centerTitle: true,
        actions: const [ThemeToggleButton()],
      ),
      body: ListView(
        children: const [
          MiniCandleKlineSection(),
        ],
      ),
    );
  }
}
