# FlexiKline

[![flexi_kline](https://img.shields.io/pub/v/flexi_kline.svg?label=flexi_kline)](https://pub.dev/packages/flexi_kline)
[![flexi_painting](https://img.shields.io/pub/v/flexi_painting.svg?label=flexi_painting)](https://pub.dev/packages/flexi_painting)
[![flexi_kline_draw_tools](https://img.shields.io/pub/v/flexi_kline_draw_tools.svg?label=flexi_kline_draw_tools)](https://pub.dev/packages/flexi_kline_draw_tools)
[![flexi_kline_indicators](https://img.shields.io/pub/v/flexi_kline_indicators.svg?label=flexi_kline_indicators)](https://pub.dev/packages/flexi_kline_indicators)
[![CI](https://github.com/FlexiKline/FlexiKline/actions/workflows/ci.yml/badge.svg)](https://github.com/FlexiKline/FlexiKline/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](LICENSE)

English | [简体中文](README_zh.md)

FlexiKline is a Flutter candlestick (K-line) chart framework for stock and crypto markets. Indicators, drawing tools, styles and gestures are all replaceable extension points, composed by your app as needed.

**[Try the online demo](https://flexikline.github.io)**

[Android demo APK](https://github.com/FlexiKline/FlexiKline/releases/download/flexi_kline_demo-v1.0.0/flexi_kline_demo.apk)

## Features

- **Indicator framework**: direct, computed and external indicators; calculation is decoupled from painting and testable on its own; indicators can animate.
- **Drawing tool framework**: implement `DrawObject` for your own shape and hit test; [flexi_kline_draw_tools](packages/flexi_kline_draw_tools) ships 19 tools.
- **Everything configurable**: styles, params, indicators and drawings serialize as a whole; when to persist is up to your app.
- **Main/sub panes**: fullscreen and landscape switching, chart size adjustable at runtime.
- **Gestures**: touch, mouse, trackpad and keyboard; pan with inertia, pinch or wheel zoom, crosshair, price-axis scaling, pane resizing; tunable, and works inside scrollable containers.
- **Platforms**: Android, iOS, Web, macOS, Windows, Linux.

## Packages

| Package | Pub | Description |
| --- | --- | --- |
| [flexi_kline](packages/flexi_kline) | [![pub](https://img.shields.io/pub/v/flexi_kline.svg)](https://pub.dev/packages/flexi_kline) | Core framework: chart widget and controller, indicator framework, crosshair and tooltip, gestures, theme and configuration |
| [flexi_painting](packages/flexi_painting) | [![pub](https://img.shields.io/pub/v/flexi_painting.svg)](https://pub.dev/packages/flexi_painting) | Painting primitives that extend Flutter's `painting` library for custom-drawn widgets and charts: cached labels, shaped borders, code-drawn icons; no dependency beyond Flutter, used and re-exported by flexi_kline |
| [flexi_kline_draw_tools](packages/flexi_kline_draw_tools) | [![pub](https://img.shields.io/pub/v/flexi_kline_draw_tools.svg)](https://pub.dev/packages/flexi_kline_draw_tools) | 19 drawing tools: lines, rectangle and channels, Fibonacci, Elliott waves |
| [flexi_kline_indicators](packages/flexi_kline_indicators) | [![pub](https://img.shields.io/pub/v/flexi_kline_indicators.svg)](https://pub.dev/packages/flexi_kline_indicators) | Technical indicators with incremental calculation |

The core package ships the candle and time-axis indicators; [flexi_kline_indicators](packages/flexi_kline_indicators) adds the common ones, and your own are built on the indicator framework, see [Indicators](packages/flexi_kline/README.md#indicators).

## Quick start

```yaml
dependencies:
  flexi_kline: ^2.9.0
  flexi_kline_draw_tools: ^2.9.0 # optional
  flexi_kline_indicators: ^2.9.0 # optional
```

Usage, configuration and the indicator system are documented in the [flexi_kline README](packages/flexi_kline/README.md); a minimal app is in [example/main.dart](packages/flexi_kline/example/main.dart).

> 2.x is a refactoring phase and any 2.x release may contain breaking changes; see [Versioning](packages/flexi_kline/README.md#versioning) before upgrading.

## Performance

Real devices, profile mode, `flexi_kline` 2.8.4: p90 of UI-thread frame time (share of frame budget in brackets).

| Device | Frame budget | Basic | Full |
| --- | ---: | ---: | ---: |
| iPhone 16 · 60Hz | 16.67 ms | 1.4 ms (8%) | 4.4 ms (26%) |
| OnePlus 15T · 60Hz | 16.67 ms | 1.7 ms (10%) | 5.8 ms (35%) |
| Honor 80 Pro · 60Hz | 16.67 ms | 3.9 ms (23%) | 9.7 ms (58%) |
| Honor 80 Pro · 120Hz | 8.33 ms | 2.4 ms (28%) | 7.3 ms (87%) |

Scenario: dragging the chart back and forth continuously. Basic: candles and time axis. Full: plus main-pane VOL and MA, and sub-pane MACD and VOLMA.

Against 2.7.2, first load, period switching and indicator changes take 37%–70% less UI-thread time on every device. Drag is not compared: 2.7.2 kept drawing frames while the chart was idle, so its drag windows hold extra frames with no work. Method and every scenario: [docs/benchmark](docs/benchmark/README.md).

## Repository layout

A Dart `pub workspaces` monorepo:

```
packages/
├── flexi_painting/           painting primitives package
├── flexi_kline/              core package
├── flexi_kline_draw_tools/   drawing tools package
└── flexi_kline_indicators/   indicators package
apps/
├── demo/                     multi-platform demo
└── benchmark/                on-device benchmark app
docs/benchmark/               benchmark results
tool/                         repository scripts
```

## License

[Apache License 2.0](LICENSE)
