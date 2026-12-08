import 'package:flexi_kline_demo/src/config/app_kline_theme.dart';
import 'package:flexi_kline_demo/src/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => appThemeMode.value = ThemeMode.system);

  testWidgets('跟随系统时 K 线主题取系统亮度', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    expect(appThemeMode.value, ThemeMode.system);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    expect(appKlineTheme.brightness, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    expect(appKlineTheme.brightness, Brightness.light);
  });

  testWidgets('显式模式不受系统亮度影响', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

    appThemeMode.value = ThemeMode.light;
    expect(appKlineTheme.brightness, Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    appThemeMode.value = ThemeMode.dark;
    expect(appKlineTheme.brightness, Brightness.dark);
  });
}
