---
name: flexi-painting-guide
description: Use when drawing text labels, tooltips, lines, areas, images, icons or bubble borders on a Canvas in a custom-painted Flutter widget or chart, or when managing paint resources reused across frames.
metadata:
  install-from: package
---

# flexi_painting guide

## Guidelines

- This package extends Flutter's `painting` library and has no chart semantics: coordinate mapping, ticks, axes, gestures and animation are not here.
- Reuse painters across frames instead of creating them per frame; register them with `PaintResourceOwner.own()` and call `disposeResources()` when the owner is destroyed.
- Pass styles one of two ways: a `style` function in the constructor, then `paint`; or `paintWith` when the style follows the data every frame. Do not alternate between the two on one instance.
- The key of a label must fully determine its text (String, num or record); values that affect the content, such as a color, belong in the key. Text is not laid out again while the key and style stay the same. Do not create your own `TextPainter`.
- A style function returning `null` means "do not draw"; call the painter's `reset()` after the theme or configuration changes.
- The package does not import `material.dart` or `cupertino.dart`. During 0.x, minor versions may contain breaking changes; write the constraint like `^0.3.0`.

## Features and APIs

| Feature | API | Notes |
| ------- | --- | ----- |
| Text labels | `LabelPainter`, `LabelStyle` | `paint` / `paintWith` draw and return the container rect, `measure` / `measureWith` only measure; placed by `anchor` and `align`, clamped by `bounds`, `minWidth` to match neighboring labels |
| Labels around a target | `AroundLabelPainter` | `styleOf(side)` gives a style per side (such as a bubble whose arrow points at the target); flips to the other side when it does not fit |
| Placement | `placeAround`, `AlignmentPlace` | Places a label on one side of a target rect and returns the actual side, anchor and alignment |
| Centered text | `LabelStyle.capHeight` | Centers vertically by capital letter height, for a single letter or digit in a round badge |
| Inline images | `RawImageSpan` | An image inside label text, sized by itself; `shape` clips it, such as a round avatar with a ring |
| Loading images | `ProviderImage` | Resolves any `ImageProvider` into a `ui.Image` for `ImagePainter` and `RawImageSpan`; calls `onChange` when an image arrives, keeps failures until `reset`, releases the least recently used beyond `capacity` |
| Images | `ImagePainter`, `ImageStyle` | With background and border, clipped to the decoration's shape by default; does not own the `ui.Image`, loading and releasing are the caller's |
| Tooltips | `TooltipPainter`, `TooltipStyle`, `TooltipRow` | A two-column card returning the card and per-row hit rects; rows align like `MainAxisAlignment`; reuses the last layout while rows and style are unchanged |
| Polylines and segments | `LinePainter`, `LineStyle`, `LinePattern` | `paint` draws a polyline, `paintSegments` draws separate segments in one call; solid, dashed, dotted, gradient, and up/down colors split at `split`; dashes are cut only inside `bounds` |
| Smooth curves | `LineStyle.smoothness`, `AreaStyle.smoothness`, `SmoothCurve` | Above 0, lines and area edges become a curve through every point that never passes the y range of neighboring points; `SmoothCurve` samples it and finds where two curves cross |
| Fills | `AreaPainter`, `AreaStyle` | `paintToBaseline`, `paintBand`, `paintPolygon`; fill only, no stroke |
| Batched points and segments | `PointBuffer` | `addSegment`, `addDashLine`, `addDottedLine` collect coordinates, `flush` draws them with one `drawRawPoints`; the buffer is reused across frames |
| Vector icons | `ShapeIcon`, `IconShape` | `IconShape` describes a shape and only paints; `ShapeIcon` is a widget taking size and color from `IconTheme` |
| Built-in shapes | `TriangleShape`, `DiamondShape`, `CircleShape`, `SquareShape`, `PlusShape`, `MinusShape` and others | Size, radius, stroke width and other details are constructor parameters; write your own icons as `IconShape` subclasses |
| Bitmap icons | `ShapeImage`, `ShapeImageProvider` | `ShapeImage(shape, size)` caches a bitmap per color, `span(color)` puts it into label text; `ShapeImageProvider` serves APIs that only accept an `ImageProvider` |
| Bubble borders | `BubbleBorder`, `AnchoredBorder` | A rounded rectangle with an arrow outside the body; implement `AnchoredBorder` for your own shapes with outsets |
| Gradient borders | `GradientRoundedRectangleBorder` | A rounded rectangle whose stroke is a gradient |
| Rounded polygons | `Path.addRoundedPolygon`, `PathCorner` | Rounds each vertex by a radius |
| Resource management | `PaintResource`, `PaintResourceOwner`, `PaintResourceList` | `own()` registers resources for a single `reset` and `dispose`; `PaintResourceList` creates resources lazily per index |

## Examples

```dart
class PriceTag with PaintResourceOwner {
  late final _label = own(
    LabelPainter(
      style: () => const LabelStyle(
        text: TextStyle(color: Color(0xFF000000), fontSize: 12),
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: ShapeDecoration(color: Color(0xFFFFC107), shape: BubbleBorder()),
      ),
    ),
  );

  void paint(Canvas canvas, Size size, double price, Offset anchor) {
    _label.paint(
      canvas,
      price, // the key fully determines the text
      build: () => price.toStringAsFixed(2),
      anchor: anchor,
      align: Alignment.bottomCenter,
      bounds: Offset.zero & size,
    );
  }

  void dispose() => disposeResources();
}
```
