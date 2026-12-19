# FlexiKline device benchmark

On-device frame benchmark (L3) for `flexi_kline`: drives the chart with real gestures and data operations in a profile build and records raw build / raster frame times, per-operation latency and RSS. It is not published and is not an example of how to use the library.

## Quick start

```bash
# 1. iOS only, once: signing team in ios/Flutter/Local.xcconfig (git-ignored)
#      DEVELOPMENT_TEAM = ABCDE12345
#      CODE_SIGN_STYLE = Automatic
# 2. find the device id
fvm flutter devices
# 3. smoke: one quick scenario to check the device link (from the repository root)
tool/benchmark/device.sh --device <id> --hz 60 --scenario pan/base --windows 1 --window-seconds 3 --allow-dirty
```

`--scenario` picks what to run: names are `<action>/<preset>` (`pan/base` = drag back and forth on a candles-only chart). The smoke run above uses `pan/base` just to confirm the device builds, signs, connects and reports its refresh rate. Drop `--scenario` to run **all 14 scenarios** (adds a few minutes, checks every scenario's precondition on this device); use `'pan/*'` for a prefix match. A run ends with `wrote build/benchmark/device/... (refresh rate 60.0Hz)`. For the full multi-device capture use `tool/benchmark/matrix.sh` (see `tool/README.md`).

Try the chart by hand: `fvm flutter run --profile -d <id> --dart-define=PRESET=full`, then watch frames in DevTools.

## Layout

| path | what it is |
| --- | --- |
| `lib/src/app.dart`, `chart.dart` | `BenchApp` / `BenchChart`; `BenchChartState.controller` and `subKeys` are the test hooks |
| `lib/src/preset.dart` | `BenchPreset { base, full }` (which indicators) and `BenchFeature { draw, resize, zoom }` (opt-in interactions) |
| `lib/src/config/` | non-persisting `BenchConfiguration` (activates the preset's indicators, turns features on) and a fixed theme |
| `lib/src/data/candles.dart` | fixed-seed candles and realtime ticks |
| `lib/src/data/digest.dart` | `scenarioVersion` and `dataDigest`: proof that two runs fed the same workload, independent of data direction |
| `lib/src/indicators/` | VOL, MA, MACD, VOLMA: minimal configuration, calculation and painting ported from `flexi_kline_indicators` |
| `integration_test/bench_test.dart` | device-side entry: mounts each scenario, warms up, records windows, reports raw data |
| `integration_test/src/` | `ScenarioContext`, recorder, gesture primitives, scenario tables, `compat.dart` / `compat_baseline.dart` |
| `test_driver/bench_driver.dart` | host side: checks the refresh rate, writes `frames.json` / trace summary |
| `test/` | indicator calculation and preset activation tests (`fvm flutter test`) |

## Scenarios

Names are `<action>/<preset>`; existing names never change so results stay comparable across versions. Only `pan` keeps a `base` variant as the candles-only reference: every other action's `full` does all of its `base` work. Each scenario drives a 3 s warmup (not recorded), then 3 windows of 6 s (`WINDOWS` / `WINDOW_SECONDS`). Presets: `base` (candles and time axis), `full` (main VOL + MA, sub MACD + VOLMA). Input is emitted at the measured refresh rate, so high-refresh devices get an event every vsync.

| action | what it does | presets |
| --- | --- | --- |
| `pan` | drag back and forth | `base`, `full` |
| `fling` | fling and wait for inertia | `full` |
| `scale` | two-finger pinch (candle width) | `full` |
| `zoom` | vertical drag on the price axis (Y range), feature `zoom` | `full` |
| `cross` | crosshair sweep | `full` |
| `resize` | long-press the main / sub divider, then drag it up and down, feature `resize` | `full` |
| `realtime` | a tick every 100 ms, view still | `full` |
| `startup` | unmount and mount a fresh chart; op = mount to first painted frame | `full` |
| `switch` | switch between two symbols (2000 / 5000 candles); op = call until the data pipeline is idle | `full` |
| `history` | append 500 older candles mid-drag; op = the append call until the pipeline is idle and the next frame is painted | `full` |
| `indicators` | show / hide the sub indicators; op = toggle until the pipeline is idle | `full` |
| `draw` | 30 drawings + `pan`, feature `draw` | `base` |
| `memory` | 20000 candles + `pan`; watch RSS | `full` |

`pan/*`, `scale/full` and `cross/full` also sample, once per frame, the state their gesture drives (`paintDxOffset`, `candleWidth`, cross x) and report `stall` (share of frames where it did not change) and `step CV` (spread of the per-frame change). Frame times cannot show a gesture whose updates land unevenly across frames; these two columns can.

`SCENARIO` takes a comma list and `/*` prefixes, e.g. `pan/*,zoom/full`. Every scenario asserts that its action took effect (offset changed, candle width changed, zoom entered...), so a gesture that silently misses fails instead of producing fast, empty frames.

## Rules for changes

- Bump `scenarioVersion` in `lib/src/data/digest.dart` whenever a scenario constant changes (candle count, seed, gesture parameters, windows). Two runs are comparable only when `scenarioVersion` and every scenario's `dataDigest` match; `bench.dart summarize device` warns otherwise.
- New scenarios are appended; never rename an existing one.
- Default comparison (2.7.0 against 2.6.1): the baseline is the bridge branch `bench/bridge-v2.6.1`, and each side runs its own benchmark code (`--own-code`, added automatically for `bench/bridge-*`). A bridge branch is the release tag plus one commit that adds `digest.dart` and the two `bench_test.dart` fields; its library code must stay identical to the tag. See `tool/README.md`.
- Comparing two versions with the same data direction and numeric type (2.8.0 and later) overlays the current benchmark code onto the baseline: `--baseline <ref>`, with version differences in `integration_test/src/compat.dart` and its baseline twin `compat_baseline.dart`, same signatures.
- A 2.7.x baseline needs `--own-code`: the hand-written indicators use `double`, which does not compile against 2.7.x `FlexiNum`.
- After a change: `fvm flutter analyze`, `fvm flutter test`, then `fvm flutter test -d flutter-tester integration_test/bench_test.dart --dart-define=WINDOWS=1 --dart-define=WINDOW_SECONDS=2` here and in the baseline tree.
