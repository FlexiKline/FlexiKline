import 'package:flexi_formatter/date_time.dart';
import 'package:flexi_kline/flexi_kline.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Interval implements ITimeInterval {
  line(1, TimeUnit.minute),
  minute1(1, TimeUnit.minute);

  const _Interval(this.multiplier, this.unit);

  @override
  String get key => name;

  @override
  final int multiplier;

  @override
  final TimeUnit unit;
}

void main() {
  group('FlexiTimeInterval', () {
    test('key defaults to debugLabel', () {
      expect(const FlexiTimeInterval(15, TimeUnit.minute).key, '15m');
      expect(const FlexiTimeInterval(1, TimeUnit.minute, key: 'line').key, 'line');
    });

    test('== compares key, isSameAs compares duration', () {
      const line = FlexiTimeInterval(1, TimeUnit.minute, key: 'line');
      const minute1 = FlexiTimeInterval(1, TimeUnit.minute);
      expect(line == minute1, isFalse);
      expect(line.isSameAs(minute1), isTrue);
      expect(line, const FlexiTimeInterval(1, TimeUnit.minute, key: 'line'));
      expect(line.hashCode, const FlexiTimeInterval(1, TimeUnit.minute, key: 'line').hashCode);
    });
  });

  test('KlineSpec distinguishes intervals with the same duration', () {
    const line = KlineSpec(symbol: 'BTC', interval: _Interval.line);
    const minute1 = KlineSpec(symbol: 'BTC', interval: _Interval.minute1);
    expect(line == minute1, isFalse);
    expect(line.key == minute1.key, isFalse);
  });
}
