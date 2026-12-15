import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_demo/src/config/app_kline_config.dart';
import 'package:flexi_kline_demo/src/config/mini_kline_config.dart';
import 'package:flexi_kline_demo/src/config/mini_kline_indicator_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MiniKlineConfig', () {
    test('配置取 FlexiKlineConfig.simple, 主区高度固定且不读存储', () {
      final config = MiniKlineConfig(mainHeight: 120);
      config.setConfig('anything', {'x': 1});

      final flexi = config.getFlexiKlineConfig();

      expect(flexi.mainIndicator.height, 120);
      expect(flexi.gesture.enableScale, isFalse);
      expect(flexi.cross.enable, isFalse);
      expect(flexi.setting.autoLoadMoreData, isFalse);
    });

    test('hideTime 默认 false 保留时间轴高度, 为 true 时高度置 0', () {
      final shown = MiniKlineIndicatorConfig();
      final hidden = MiniKlineIndicatorConfig(hideTime: true);
      addTearDown(shown.dispose);
      addTearDown(hidden.dispose);

      expect(shown.hideTime, isFalse);
      expect(shown.time.height, defaultTimeIndicatorHeight);
      expect(hidden.time.height, 0);
    });

    test('存储键与 K 线页分开, 互不读到对方写入的值', () {
      final app = AppKlineConfig();
      final mini = MiniKlineConfig(mainHeight: 120);
      final indicators = MiniKlineIndicatorConfig();
      addTearDown(indicators.dispose);

      app.setConfig(flexiKlineConfigKey, {'from': 'app'});
      expect(mini.getConfig(flexiKlineConfigKey), isNot({'from': 'app'}));

      mini.setConfig('shared', {'from': 'mini'});
      expect(app.getConfig('shared'), isNull);
      expect(indicators.getConfig('shared'), isNull);
    });
  });
}
