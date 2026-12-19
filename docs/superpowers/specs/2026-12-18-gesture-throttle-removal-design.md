# Remove timer-based gesture throttling

Date: 2026-12-18 · Size: small change · Status: approved

## Intent

Pinch-zooming the K-line stutters in mexc_next. The on-device benchmark rules out paint cost: `scale/full` build p90 ≤ 3.7 ms and 0% frames over budget on iPhone 16, OnePlus 15T and Honor 80 Pro (`docs/benchmark/results/20261216-v2.9.0/summary.md`). The stutter comes from how gesture updates reach the chart:

- `throttleOnFps` (`lib/src/extension/functions_ext.dart`) throttles with a wall-clock `Timer` of `refreshInterval`. The timer is not aligned with vsync: when it expires a little late, the next event is deferred to the timer callback and lands in the following frame, so frames get 0, 1 or 2 updates instead of 1 each — visible judder even though every frame is within budget.
- `refreshInterval` is cached on first read. On Android the app raises the refresh rate asynchronously after cold start; if the cache was filled at 60 Hz, a 120 Hz screen updates the chart every other frame.
- A pinch delivers two move events per touch sample (one per finger). The throttle always defers the second one, which is why scaling stutters more than panning.
- The throttle saves nothing: event handlers only update state, `markNeedsPaint` already coalesces repaints to one per frame, and positions are computed as anchor + total delta. Handling every event instead is not enough either: a pinch's one-finger-moved intermediate state drifts content anchored on the focal point, so updates are coalesced per frame (see Approaches).

## Goals

- Every frame during a gesture reflects the latest input; no stall frames caused by the library.
- A benchmark metric that shows the judder on 2.9.0 (red) and its absence after the fix (green).

## Non-goals

- Touch resampling (`GestureBinding.resamplingEnabled`): a global app setting, left to the host app.
- Paint-cost optimisation; mexc_next order-marker `TextPainter` caching (noted, deferred until measured).

## Anti-goals

- Any regression in the existing cost columns (build / raster p90, p99, worst, over budget).
- Making the gesture *feel* different (speed, deceleration, scale curve) beyond removing stalls.

## Approaches

| Approach | Trade-off | Decision |
| --- | --- | --- |
| Remove the throttle; handle every event | Smallest change, no new mechanism | First choice, **dropped during implementation**: a pinch delivers one event per finger, and handling the one-finger-moved intermediate state drifted content under the centroid (1.4 px over a 30 px two-finger translate in `chart_fallback_gesture_test`) |
| Coalesce per frame via `scheduleFrameCallback` | Exactly one update per frame from the latest event, both fingers moved; a small helper plus a flush before every gesture end | **Chosen** (2026-12-18, after the drift above) |
| Keep the `Timer`, read the refresh rate each time | Most conservative; the vsync misalignment remains | Rejected: not a root-cause fix |

Order of work (decided): add the metric first and show it red, then fix.

## Design

### 1. Benchmark metric (apps/benchmark)

- In the scale, pan and cross scenarios, record per frame the chart state the gesture drives: `candleWidth` (scale), `paintDxOffset` (pan), cross position (cross). `pinch` already exposes `onFrame`; pan and cross get the same hook.
- Report two new columns per scenario:
  - **stall %**: frames during active input where the recorded state did not change;
  - **step CV**: coefficient of variation of the per-frame absolute change.
- Run on 2.9.0 first and record the red result. If pan or cross does not reproduce under the synthetic, frame-aligned events, say so in the result; the metric then proves only the scale case.

### 2. Fix (packages/flexi_kline)

- Replace `.throttleOnFps` at all three call sites with a per-frame coalescer (`FrameCoalescedCallback`, internal to `lib/src/view/`): keep the latest details, run once at the next frame's transient callbacks (before paint), `flush()` before every start / end / pointer-up handler, `cancel()` on dispose:
  - `touch_gesture_detector.dart:151` (`onScaleUpdate`, scale and pan)
  - `touch_gesture_detector.dart:132` (`onLongPressMoveUpdate`, cross drag)
  - `non_touch_gesture_detector.dart:168` (`onPanUpdate`, desktop pan)
- Delete the public API `throttleOnFps` (all arities), `refreshInterval` and `currentFps` with their caches; update the doc comment at `touch_gesture_detector.dart:391` ("每帧最多执行一次").
- Update the four tests written around the throttle's tail-call timing: `test/support/builders/chart_widget_scenario.dart`, `test/view/move_to_date_time_widget_test.dart`, `test/view/touch/chart_fallback_gesture_test.dart`, `test/view/touch/scrollable_drag_arena_test.dart`; replace the `throttleOnFps` group in `test/view/non_touch/drag_test.dart` with a test that every move is applied.

### 3. Release

- Version 2.10.0. CHANGELOG entry marks the API removal `(Breaking Changes)`, following the existing convention of breaking changes in minor releases.
- GitHub PR from a feature branch.

### 4. Acceptance

- New metric: red on 2.9.0, green on the fix, same devices and session (baseline → target, per `docs/benchmark/README.md`).
- Existing cost columns not worse beyond noise.
- Benchmark result folder committed under `docs/benchmark/results/` with its `summary.md`.

### 5. mexc_next follow-up (separate MR)

- Bump `flexi_kline` (and sibling packages pinned to the same version) to 2.10.0; confirm on a real device that pinch-zoom is smooth.

## Left to the builder

- **Scale threshold**: `onScaleUpdate` applies a change only when `|details.scale - lastScale| > 0.01`. Slow pinches may still produce stall frames from this threshold alone. If stall % does not drop to near 0 after removing the throttle, decide whether to replace the threshold in the same PR, with the metric as evidence.
- Exact metric thresholds for "green" (expected: stall % near 0; step CV clearly lower than baseline).
- Naming and placement of the new recorder fields in `integration_test/src/recorder.dart`.
