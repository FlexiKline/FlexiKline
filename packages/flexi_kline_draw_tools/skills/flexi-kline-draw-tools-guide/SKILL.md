---
name: flexi-kline-draw-tools-guide
description: Use when enabling drawing tools such as trend lines, Fibonacci and parallel channels on a flexi_kline chart, changing their styles, or implementing your own drawing tool (DrawObject).
metadata:
  install-from: package
---

# flexi_kline_draw_tools guide

## Guidelines

- Set up the chart with `flexi-kline-integration` first; this package only provides drawing tools.
- Register the tools in one of two ways:
  - Function call: `registerAllDrawObjectBuilder(controller)`.
  - Mixin: add `DrawObjectBuildersConfigMixin` to your `IConfiguration` implementation; it provides `drawObjectBuilders`.
- Drawing also requires `DrawConfig.enable` to be `true`; start a drawing with `controller.startDraw(type)`.
- Set styles through `DrawToolsConfig.configure(...)`, passing only the tools you change, then call `controller.resetPaintResources()` so existing drawings refresh.
- Line color, width and dashes come from the core package's `Overlay.line`, not from this package's params.
- Drawings are persisted per symbol by the framework; they need no `storeFlexiKlineConfig()` call.
- This package's major.minor matches the required `flexi_kline`: `flexi_kline` 2.9.x needs 2.9.x, and 2.6.x cannot be used with it.
- Dots of dotted lines are spaced at 3x the line width; `PaintConfig.blendMode` and `isAntiAlias` do not apply to drawings.

## Tools

| Group | Tools | Points |
| ----- | ----- | ------ |
| Lines | trendLine, arrowLine, extendedTrendLine, trendAngle, rayLine, horizontalTrendLine, horizontalRayLine | 2 |
| Lines | horizontalLine, verticalLine, crossLine, priceLine | 1 |
| Projection | rectangle | 2 |
| Projection | parallelChannel, parallelogram | 3 |
| Fibonacci | fibRetracement, fibFans | 2 |
| Fibonacci | fibExpansion | 3 |
| Patterns | tripleWaves | 4 |
| Patterns | pentaWaves | 6 |

## Examples

```dart
registerAllDrawObjectBuilder(controller);

DrawToolsConfig.configure(
  rectangle: const RectangleDrawParam(rectangleBgOpacity: 0.2),
  arrowLine: const ArrowLineDrawParam(arrowsLen: 20),
);
controller.resetPaintResources();

controller.startDraw(trendLine);
```

## Custom tools

Extend `DrawObject` and register its type in `drawObjectBuilders`, or call `controller.registerDrawObjectBuilder(type, builder)`.

- Implement `draw(context, canvas, size)` to draw the finished shape.
- Override as needed: `drawing` for the in-progress preview, `hitTest` for hit testing (point-to-segment distance by default), `onUpdateDrawPoint` to correct a point.
- `onUpdateDrawPoint` handles both dragging one point and moving the whole shape; when linking points, tell the two apart by `point.index`, or the anchor gets aligned to itself.
