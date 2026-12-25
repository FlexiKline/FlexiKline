## 0.3.1
* Add `TooltipStyle.rowSpacing` (default 0) for the gap between rows of `TooltipPainter`: the card height includes it, the row hit rects do not.

## 0.3.0
* Add `LinePainter` and `LineStyle` (built from a `LinePattern`, or through `LineStyle.solid`, `dashed` and `dotted`) to draw a polyline from its vertices, reusing its paint, shader, buffers and path across frames: dashes and dots are computed only inside `bounds` (the clip bounds by default), so cost follows the visible length however far the points lie off the canvas, and each call submits a single draw.
* Add `LinePainter.paintSegments` to draw separate segments (grid lines, crosshairs, a line with a gap) in one draw call.
* Add `AreaPainter` and `AreaStyle` to fill the area between a polyline and a baseline, a band between two polylines, or a polygon, reusing its paint, shader and path.
* Let `LinePainter` and `AreaPainter` take a `style` function that is read on the first paint and again after `reset`, so per-frame calls pass only geometry; `paintWith` and the `...With` methods take a style per call for styles that follow the data, and a `null` style skips drawing.
* Add `belowColor` and `belowGradient` to `LineStyle` and `AreaStyle`: passing `split` colors each side of that line separately with one draw call, and shaders are reused while the reference rect and split stay the same.
* Change `LabelPainter`, `ImagePainter` and `TooltipPainter` to take a `style` function that is read on the first paint and again after `reset`: `paint` and `measure` no longer take a style, and the new `paintWith` and `measureWith` take one per call for styles that follow the data (Breaking Changes).
* Add `TooltipStyle` holding the column text style, `spacing`, `alignment`, `decoration` and `padding`, which `TooltipPainter.paint` no longer takes (Breaking Changes).
* Fix `TooltipPainter` truncating a row's value when another row in the same frame has identical value text and style under `maxContentWidth`.
* Add `TooltipPainter.measureWith` returning the card size with padding and `AnchoredBorder` outsets; a `paintWith` call with the same rows, style and constraints reuses that layout.
* Replace `LabelPainter.paintAround` with `AroundLabelPainter`, which takes a style per side and caches each one until `reset` (Breaking Changes).
* Add `PaintResourceList` to create painters lazily per index when their count follows the configuration.
* Add `PointBuffer.addDashLine` and `PointBuffer.addDottedLine` so several lines with the same paint share one `drawRawPoints`.
* Fix `ShapeImage` disposing the bitmap of the previous color while a `LabelPainter` with `capacity` above 1 still cached a span drawing it: it keeps one bitmap per color until `reset` or `dispose`.
* Reuse the previous layout in `TooltipPainter.paint` when the rows, `style` and constraints equal those of the last call, including a new list with the same content; `TooltipPainter.debugMeasureCount` counts the layouts that were not reused.
* Keep the outline and shadow paths of `ShapeDecoration`s other than rounded rectangles cached while a label or image moves, by painting the decoration at the origin of a translated canvas.
* Add `TextLayoutCache.debugThrashCount` and a one-time debug warning when a pool keeps laying out text it just evicted, which means its `capacity` is smaller than the keys drawn per frame.
* Add `smoothness` to `LineStyle` and `AreaStyle`: above 0, lines and area edges become a curve through every point that never goes past the y range of neighboring points, with flat tangents at peaks and troughs; 0 keeps the polyline, and `paintPolygon` is not affected.
* Add `SmoothCurve` to build, flatten and sample that curve, and to find where two curves drawn on the same x points cross; `SmoothCurve.alignX` keeps the points two lines share an x for, so they can be passed to `crossingAt`.
* Add `RawImageSpan.shape` to clip an inline image to a shape and paint its border, such as a round avatar with a ring; `CircleBorder` clips with `clipRRect` in `ImagePainter` as well.
* Add `LabelStyle.capHeight`: with the ratio of capital letter height to `fontSize`, the text moves vertically so the capitals above the first baseline are centered in the content area, which centers a letter or digit in a round badge whatever the font's line spacing.
* Add `LineStyle.copyWith` and `AreaStyle.copyWith`; `LineStyle.copyWith` goes through the main constructor, so fields that do not apply to the new pattern are normalized again.
* Fix `TooltipPainter` ignoring the outsets of an `AnchoredBorder` decoration: like labels and images, the arrow now lands on the anchor and stays inside `bounds`.
* Change `LabelPainter`, `ImagePainter` and `TooltipPainter` to paint the decoration border after their content (shadows and fill still come first), so the border covers an image's anti-aliased clip edge instead of leaving a faint seam, and covers text that overflows onto it.
* Add `ProviderImage` to resolve any `ImageProvider` into a `ui.Image` for `ImagePainter` and `RawImageSpan`: it calls `onChange` when an image arrives asynchronously, keeps failures without retrying until `reset`, and releases the least recently used image beyond `capacity`.
* Add the `flexi-painting-guide` skill under `skills/`, installed in an app with `dart run skills@ get`.

## 0.2.0
* Change `TooltipPainter.paint` under `alignment: MainAxisAlignment.spaceEvenly` to size the card like `spaceAround` and align labels right and values left toward the gap, splitting any extra width between both sides; it used to fall back to `spaceBetween` (Breaking Changes).

## 0.1.0
* Initial release: the painting primitives of `flexi_kline` as a standalone package with no dependency beyond Flutter.
* Add `IconShape`, an immutable shape description shared by canvas and widgets, with eleven built-in shapes including the circled plus `CirclePlusShape`; `ShapeImage` caches a shape as a bitmap for inline labels.
* Add `ShapeIcon`, which paints a shape as a vector widget using `IconTheme` defaults like `Icon`, and `ShapeImageProvider` for APIs that only accept an `ImageProvider`.
* Add `roundedShapeDecoration`, which combines background, border, radius, gradients and shadows into a rounded-rectangle `ShapeDecoration`, and `bubbleShapeDecoration`, which takes the same parts as explicit parameters and builds a `BubbleBorder` pointing in a given direction; `TooltipPainter.paint` takes a `decoration` for its card.
* `TooltipPainter.paint` lays each row out by `alignment` (`MainAxisAlignment`, default `spaceBetween`): the card is as wide as the widest row, except under `spaceAround`, which is repurposed to size the card by the widest label plus the widest value so the columns stay aligned; `spaceEvenly` is not supported and falls back to `spaceBetween`, and `spacing` stays the minimum label-value gap.
