import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 守住 AGENTS.md「apps/demo 架构」的依赖规则：下层不引用 presentation，形态目录之间不互相引用，
/// shared 不引用形态目录和形态专属配置。
const _src = 'lib/src';
const _forms = ['kline', 'mini_kline', 'painting'];
const _lowerLayers = ['config', 'data', 'theme', 'utils', 'widgets'];

/// 形态专属的配置文件；各形态只用自己的，shared 一个都不能引用。
const _formConfigs = [
  'config/app_kline_config.dart',
  'config/app_kline_indicator_config.dart',
  'config/mini_kline_config.dart',
  'config/mini_kline_indicator_config.dart',
];

final _importPattern = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);

/// [dir] 下所有 Dart 文件引用到的 `lib/src` 内路径（相对 `lib/src`，如 `presentation/shared/x.dart`）。
Map<String, Set<String>> _importsOf(String dir) {
  final result = <String, Set<String>>{};
  for (final file in Directory(dir).listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    final targets = <String>{};
    for (final match in _importPattern.allMatches(file.readAsStringSync())) {
      final uri = match.group(1)!;
      String? resolved;
      if (uri.startsWith('package:flexi_kline_demo/')) {
        resolved = 'lib/${uri.substring('package:flexi_kline_demo/'.length)}';
      } else if (!uri.contains(':')) {
        resolved = Uri.parse(file.path).resolve(uri).path;
      }
      if (resolved != null && resolved.startsWith('$_src/')) {
        targets.add(resolved.substring(_src.length + 1));
      }
    }
    result[file.path] = targets;
  }
  return result;
}

void _expectNone(String dir, bool Function(String target) forbidden, String rule) {
  final violations = <String>[];
  _importsOf(dir).forEach((file, targets) {
    for (final target in targets.where(forbidden)) {
      violations.add('$file -> $target');
    }
  });
  expect(violations, isEmpty, reason: rule);
}

void main() {
  test('测试能扫到文件与引用，规则不会因路径错误而空转', () {
    final imports = _importsOf('$_src/presentation/shared');
    expect(imports, isNotEmpty);
    expect(imports.values.expand((e) => e), contains('data/models/kline_interval.dart'));
  });

  group('下层目录不引用 presentation', () {
    for (final layer in _lowerLayers) {
      test(layer, () {
        _expectNone('$_src/$layer', (t) => t.startsWith('presentation/'), '$layer 引用了 presentation');
      });
    }
  });

  group('形态目录之间不互相引用', () {
    for (final form in _forms) {
      test(form, () {
        final others = _forms.where((f) => f != form);
        _expectNone(
          '$_src/presentation/$form',
          (t) => others.any((o) => t.startsWith('presentation/$o/')),
          '$form 引用了其他形态目录',
        );
      });
    }
  });

  test('shared 不引用形态目录与形态专属配置', () {
    _expectNone(
      '$_src/presentation/shared',
      (t) => _forms.any((f) => t.startsWith('presentation/$f/')) || _formConfigs.contains(t),
      'shared 引用了形态目录或形态专属配置',
    );
  });
}
