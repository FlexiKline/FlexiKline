import 'package:flexi_kline/flexi_kline.dart';
import 'package:flexi_kline_indicators/flexi_kline_indicators.dart';

import '../data/models/kline_interval.dart';
import 'app_kline_storage.dart';

/// 内置蜡烛 + 时间轴指标，加 flexi_kline_indicators 的主区与副区指标。
///
/// 继承框架 [BaseIndicatorConfig]（提供可监听 + 可释放 + 指标契约），
/// 混入 [AppKlineStorageMixin]（提供进程内存储）。
class AppKlineIndicatorConfig extends BaseIndicatorConfig with AppKlineStorageMixin {
  @override
  String cacheKey(String key) => key;

  /// CANDLE Indicator ///

  CandleIndicator? _candle;
  CandleIndicator get initialCandle => CandleIndicator(
    intervalChartTypes: {KlineInterval.line.key: FlexiChartType.lineNormal},
  );
  @override
  CandleIndicator get candle {
    _candle ??= getIndicator<CandleIndicator>(candleIndicatorKey, CandleIndicator.fromJson);
    return _candle ??= initialCandle;
  }

  set candle(CandleIndicator newCandle) {
    _candle = newCandle;
    saveIndicator(newCandle);
    notifyListeners();
  }

  /// TIME Indicator ///

  TimeIndicator? _time;
  TimeIndicator get initialTime => TimeIndicator(position: DrawPosition.bottom);
  @override
  TimeIndicator get time {
    _time ??= getIndicator<TimeIndicator>(timeIndicatorKey, TimeIndicator.fromJson);
    return _time ??= initialTime;
  }

  set time(TimeIndicator newTime) {
    _time = newTime;
    saveIndicator(newTime);
    notifyListeners();
  }

  /// VOLUME Indicator ///

  VolumeIndicator? _volume;
  VolumeIndicator get initialVolume => VolumeIndicator();
  VolumeIndicator get volume {
    _volume ??= getIndicator<VolumeIndicator>(volumeIndicatorKey, VolumeIndicator.fromJson);
    return _volume ??= initialVolume;
  }

  set volume(VolumeIndicator newVolume) {
    _volume = newVolume;
    saveIndicator(newVolume);
    notifyListeners();
  }

  /// MA Indicator ///

  MAIndicator? _ma;
  MAIndicator get initialMa => MAIndicator();
  MAIndicator get ma {
    _ma ??= getIndicator<MAIndicator>(maIndicatorKey, MAIndicator.fromJson);
    return _ma ??= initialMa;
  }

  set ma(MAIndicator newMa) {
    _ma = newMa;
    saveIndicator(newMa);
    notifyListeners();
  }

  /// VOLMA Indicator ///

  VolMaIndicator? _volMa;
  VolMaIndicator get initialVolMa => VolMaIndicator();
  VolMaIndicator get volMa {
    _volMa ??= getIndicator<VolMaIndicator>(volMaIndicatorKey, VolMaIndicator.fromJson);
    return _volMa ??= initialVolMa;
  }

  set volMa(VolMaIndicator newVolMa) {
    _volMa = newVolMa;
    saveIndicator(newVolMa);
    notifyListeners();
  }

  /// MACD Indicator ///

  MACDIndicator? _macd;
  MACDIndicator get initialMacd => MACDIndicator();
  MACDIndicator get macd {
    _macd ??= getIndicator<MACDIndicator>(macdIndicatorKey, MACDIndicator.fromJson);
    return _macd ??= initialMacd;
  }

  set macd(MACDIndicator newMacd) {
    _macd = newMacd;
    saveIndicator(newMacd);
    notifyListeners();
  }

  @override
  List<Indicator> get mainIndicators => [volume, ma];

  @override
  List<Indicator> get subIndicators => [volMa, macd];
}
