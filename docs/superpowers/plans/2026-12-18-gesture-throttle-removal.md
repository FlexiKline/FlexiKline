# Gesture Throttle Removal Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the `Timer`-based `throttleOnFps` from all gesture update paths so every frame reflects the latest input, proven by a new benchmark metric that is red on 2.9.0 and green after the fix.

**Architecture:** First add a per-frame motion probe to `apps/benchmark` (stall % and step CV per window) and record a red result on 2.9.0. Then, test-first, drop `.throttleOnFps` at the three call sites, delete the public throttle API, and fix the tests and comments built around its timing. Release as 2.10.0; mexc_next bumps in a separate MR.

**Tech Stack:** Flutter / Dart (fvm), flutter_test widget tests, `apps/benchmark` integration_test + `tool/benchmark` scripts.

**Spec:** `docs/superpowers/specs/2026-12-18-gesture-throttle-removal-design.md`

## Global Constraints

- All work on a feature branch `fix/gesture-unthrottle` off `main`; GitHub PR, no direct commits to `main`.
- Commit messages in English, `<type>(<scope>): <subject>`, matching `git log` style (e.g. `fix(core): ...`, `docs(benchmark): ...`).
- Run Flutter/Dart through `fvm` from the repository root.
- Benchmark rule (`apps/benchmark/README.md`): bump `scenarioVersion` only when a scenario constant changes. This plan changes no gesture, data or window constant, so `scenarioVersion` stays `1`.
- Do not touch `GestureBinding.resamplingEnabled` (host app's call).
- No change to gesture feel beyond removing stalls: speed, deceleration (`scaledDecelerate`), `scaleSpeed` stay as is.
- Version 2.10.0; CHANGELOG marks the API removal `(Breaking Changes)`.

## Review Focus

- **High-rate input (240 Hz touch, 1000 Hz mice):** without the throttle every event runs the handler; handlers must stay allocation-light (state update + `markRepaint*` only). Reviewer reads `onScaleUpdate`, `onLongPressMoveUpdate`, non-touch `onPanUpdate` for per-event work beyond that. Task 3 Step 1 test `two moves in one frame both apply` pins the correctness side.
- **No update after the gesture ends:** the throttle used to replay a deferred trailing call after `onScaleEnd` / `onPanEnd`. With it gone nothing may run after end. Task 3 test `no update after pointer up` pins it.
- **Slow pinch:** the `> 0.01` scale threshold in `onScaleUpdate` can still stall frames. Task 4 compares stall % on `scale/full`; if it is not near 0, stop and report before changing the threshold (spec: builder decides with the metric as evidence).
- **Inertial pan after release:** fling velocity comes from the recognizer, not the throttled handler; existing `test/view/touch/inertial_pan_test.dart` must pass unchanged.
- **Cross drag clamping:** per-event `onCrossUpdate` still clamps to `canvasRect`; existing `long_press_keep_cross_test.dart` must pass unchanged.

---

### Task 1: Benchmark motion metric

**Files:**
- Create: `apps/benchmark/lib/src/motion.dart`
- Create: `apps/benchmark/test/motion_test.dart`
- Modify: `apps/benchmark/integration_test/src/scenario.dart` (`Scenario`, `ScenarioContext`)
- Modify: `apps/benchmark/integration_test/src/recorder.dart` (`recordWindows`, `report`)
- Modify: `apps/benchmark/integration_test/src/scenarios/interaction.dart` (`pan/base`, `pan/full`, `scale/full`, `cross/full` entries)
- Modify: `tool/benchmark/src/device.dart` (`_windowStats`, both summary tables, the column legend line)
- Modify: `apps/benchmark/README.md` (scenario/metric description)

**Interfaces:**
- Produces: `({double stall, double stepCv}) motionStats(List<double> samples)` in `motion.dart`.
  - `stall` = share of consecutive sample pairs with `delta == 0`, over `samples.length - 1` pairs.
  - `stepCv` = population std-dev / mean of `|delta|` over the non-zero deltas; `0` when fewer than 2 non-zero deltas.
  - Fewer than 2 samples → `(stall: 0, stepCv: 0)`.
- Produces: `Scenario.motion` — optional `double Function(FlexiKlineController c)`: `pan/*` → `c.paintDxOffset`, `scale/full` → `c.candleWidth`, `cross/full` → `c.crossOffset?.dx ?? double.nan` (NaN samples are dropped before `motionStats`).
- Produces: window report keys `'stall'` and `'stepCv'` (doubles), present only for scenarios with `motion`; `_windowStats` passes them through as `stall` and `step_cv`.

- [ ] **Step 1: Write `motion_test.dart`**

```dart
test('uniform steps: no stall, zero cv', () {
  expect(motionStats([0, 1, 2, 3, 4]), (stall: 0.0, stepCv: 0.0));
});
test('every other frame frozen', () {
  final r = motionStats([0, 0, 2, 2, 4, 4, 6]);
  expect(r.stall, closeTo(3 / 6, 1e-9));
  expect(r.stepCv, 0.0);
});
test('uneven steps 1 and 3', () {
  final r = motionStats([0, 1, 4, 5, 8]); // |d| = 1,3,1,3 → mean 2, sd 1
  expect(r.stall, 0.0);
  expect(r.stepCv, closeTo(0.5, 1e-9));
});
test('direction reversal is not a stall', () {
  expect(motionStats([0, 2, 0, 2]).stall, 0.0);
});
test('fewer than 2 samples', () {
  expect(motionStats([]), (stall: 0.0, stepCv: 0.0));
  expect(motionStats([1]), (stall: 0.0, stepCv: 0.0));
});
```

- [ ] **Step 2: Run, expect FAIL** (`motionStats` undefined)

Run: `cd apps/benchmark && fvm flutter test --reporter=compact test/motion_test.dart`

- [ ] **Step 3: Implement `motionStats` in `motion.dart`**

- [ ] **Step 4: Run, expect PASS** (same command)

- [ ] **Step 5: Wire sampling**

`recordWindows`: when the scenario has `motion`, sample it once per frame between `ctx.startWindow()` and the end of `drive()` with a post-frame callback that re-arms itself while a `bool sampling` flag is set (no persistent callback: it cannot be removed). Clear the samples per window. `report` adds `'stall'` and `'stepCv'` from `motionStats(samples.where((v) => !v.isNaN).toList())`. `recordWindows` needs the scenario's probe: add a parameter `double Function()? motion` and pass `() => scenario.motion!(ctx.controller)` from `bench_test.dart` when set.

- [ ] **Step 6: Summary columns**

`device.dart`: add `stall` (`pct`) and `step CV` (two decimals) after `over budget` in both tables; `-` when absent. Extend the legend line: "`stall` is the share of frames whose driven state (offset / candle width / cross x) did not change; `step CV` is the spread of the per-frame change; gesture start, end and reversal frames set a small floor that is the same on both sides".

- [ ] **Step 7: Smoke on device**

Run: `tool/benchmark/device.sh --device <id> --hz 60 --scenario 'scale/full' --windows 1 --window-seconds 3 --allow-dirty`
Expected: run ends with `wrote build/benchmark/device/...`, and `summary.md` in that folder shows a numeric `stall` and `step CV` for `scale/full`.

- [ ] **Step 8: Commit**

```bash
git add apps/benchmark tool/benchmark/src/device.dart
git commit -m "feat(benchmark): add per-frame stall and step CV to gesture scenarios"
```

### Task 2: Red result on 2.9.0

**Files:** none changed (result stays under ignored `build/benchmark/`; it is published in Task 4).

- [ ] **Step 1: Capture on the current library code (still throttled)**

Run: `tool/benchmark/device.sh --device <id> --hz 60 --scenario 'scale/full,pan/*,cross/full'`
(working tree clean after Task 1's commit, so no `--allow-dirty`). Repeat on one 120 Hz device with `--hz 120`.

- [ ] **Step 2: Record the reading in the PR draft**

Expected: `scale/full` stall clearly above the gesture-boundary floor (two move events per frame, one always deferred). Write down each scenario's stall / step CV. If `pan/*` or `cross/full` show no stall above floor, note that the synthetic frame-aligned input does not reproduce them there (spec §1).

### Task 3: Remove the throttle

> Superseded during execution: updates are coalesced per frame (`FrameCoalescedCallback`) instead of handled per event; see the spec's Approaches. Test file landed as `gesture_update_per_frame_test.dart`.

**Files:**
- Create: `packages/flexi_kline/test/view/touch/gesture_update_per_event_test.dart`
- Modify: `packages/flexi_kline/lib/src/view/touch_gesture_detector.dart:132,151,391`
- Modify: `packages/flexi_kline/lib/src/view/non_touch_gesture_detector.dart:168`
- Modify: `packages/flexi_kline/lib/src/extension/functions_ext.dart` (delete `currentFps`, `refreshInterval` and their caches, and every `throttleOnFps` getter; keep `throttle` / `debounce`, the demo app uses `throttle()`)
- Modify (comments only): `lib/src/view/touch_gesture_owner.dart:98`, `lib/src/core/chart.dart:477`
- Modify (tests): `test/support/builders/chart_widget_scenario.dart:188-193`, `test/view/move_to_date_time_widget_test.dart:26,544`, `test/view/touch/chart_fallback_gesture_test.dart:52`, `test/view/touch/scrollable_drag_arena_test.dart:52`, `test/view/touch/gesture_drive_convergence_test.dart` (library doc), `test/view/non_touch/drag_test.dart:303-320`

**Interfaces:**
- Consumes: `startTwoFingers`, `toChartGlobal`, `toNonTouchChartGlobal`, `chartGestureFrame`, `createChartController`, `disposeChart` from `test/support/support.dart`.
- Produces: nothing new public. Removes public `throttleOnFps`, `refreshInterval`, `currentFps`.

- [ ] **Step 1: Write the failing tests** in `gesture_update_per_event_test.dart` (touch) plus a replacement group in `drag_test.dart` (non-touch). Each sends events with explicit timestamps and **no pump between the two moves**, then asserts synchronously:

```dart
testWidgets('two-finger pinch: both fingers in one frame apply', (tester) async {
  // after startTwoFingers + one claimed spread step and pump(chartGestureFrame):
  await a.moveBy(const Offset(-20, 0), timeStamp: at);
  final afterA = controller.candleWidth;
  await b.moveBy(const Offset(20, 0), timeStamp: at);
  expect(controller.candleWidth, isNot(afterA), reason: 'second finger must not be deferred');
});
testWidgets('single-finger pan: two moves in one frame both apply', ...);   // paintDxOffset, 10 px steps
testWidgets('long-press cross: two moves in one frame both apply', ...);    // crossOffset.dx, after kLongPressTimeout
testWidgets('no update after pointer up', ...);                            // record paintDxOffset at up, pump 60 ms, expect unchanged except inertia off (lift velocity 0: hold still one frame before up)
// drag_test.dart, replaces group 'throttleOnFps':
testWidgets('mouse pan: two moves in one frame both apply', ...);
```

- [ ] **Step 2: Run, expect FAIL** on the four "both apply" tests (second event deferred by the throttle); `no update after pointer up` may already pass.

Run: `cd packages/flexi_kline && fvm flutter test --reporter=compact test/view/touch/gesture_update_per_event_test.dart test/view/non_touch/drag_test.dart`

- [ ] **Step 3: Remove `.throttleOnFps` at the three call sites; delete the API from `functions_ext.dart`; rewrite the `touch_gesture_detector.dart:391` doc** ("每个事件都执行; 重绘由框架按帧合并") and the two lib comments that justify anchor-based math with "节流丢帧" — the invariant stays, the reason becomes "events may arrive several per frame or be coalesced by resampling".

- [ ] **Step 4: Run the new tests, expect PASS** (same command)

- [ ] **Step 5: Update the timing comments in the listed tests** (they explain waits by the throttle's trailing call). Keep `chartGestureFrame` / `chartGestureSettle` values unless a test now fails because of them; reword their docs to the remaining reason (velocity tracking needs real timestamps; inertia timers need settling).

- [ ] **Step 6: Full package tests**

Run: `cd packages/flexi_kline && fvm flutter test --reporter=compact`
Expected: `All tests passed!`. Also `cd apps/demo && fvm flutter test --reporter=compact` (demo uses `throttle()`, which stays).

- [ ] **Step 7: Analyze**

Run: `fvm dart analyze packages/flexi_kline apps/demo apps/benchmark`
Expected: `No issues found!` (FlexiKline repo; the mexc_next analyze guard does not apply here).

- [ ] **Step 8: Commit**

```bash
git add packages/flexi_kline
git commit -m "fix(gesture): apply every gesture update instead of throttling on a timer"
```

### Task 4: Green result and published comparison

**Files:**
- Create: `docs/benchmark/results/<session>/` (via `publish.sh`)
- Modify: `docs/benchmark/README.md` (results table row)

- [ ] **Step 1: Matrix run, 2.9.0 → this branch**

Run: `tool/benchmark/matrix.sh --session 20261218-unthrottle --baseline flexi_kline-v2.9.0 --hz 60` then `--hz 120` on the high-refresh device (same `--session`), then `--publish`.
Expected, per scenario: `stall` on `scale/full` drops to the floor (≈ the value it has on `zoom/full`-style continuous single-pointer input), `step CV` lower; cost columns within `noise` or better; no `not comparable` warning.

- [ ] **Step 2: Gate**

If `scale/full` stall is not near the floor, stop and report with the numbers (Review Focus: `0.01` threshold). Do not change the threshold in this task.

- [ ] **Step 3: Add the README row** (`2026-12-18 | 2.9.0 → fix/gesture-unthrottle | devices | summary link`), commit.

```bash
git add docs/benchmark
git commit -m "docs(benchmark): add gesture throttle removal on-device results"
```

### Task 5: Release 2.10.0 and PR

**Files:**
- Modify: `packages/flexi_kline/pubspec.yaml`, `CHANGELOG.md`
- Modify: `packages/flexi_kline_indicators/` and `packages/flexi_kline_draw_tools/` `pubspec.yaml` + `CHANGELOG.md` (versions are kept aligned with `flexi_kline`; entry "Align the version with `flexi_kline` 2.10.0.")

- [ ] **Step 1: CHANGELOG `## 2.10.0` for flexi_kline**, one entry:
  "Apply every gesture update as it arrives instead of throttling scale, pan, crosshair drag and mouse pan on a `Timer`: the timer was not aligned with vsync and deferred the second finger of a pinch, so frames got uneven updates; repaints are still coalesced to one per frame by the framework. Remove `throttleOnFps`, `refreshInterval` and `currentFps` (Breaking Changes)."
- [ ] **Step 2: Bump versions to 2.10.0**; run `fvm flutter pub get` at the root; `fvm flutter test --reporter=compact` in `packages/flexi_kline` still green.
- [ ] **Step 3: Commit, push the branch, open the PR** with the Task 2 red / Task 4 green tables in the body. Pushing and opening the PR need Hamber's go-ahead.

```bash
git commit -m "chore(release): bump to 2.10.0"
```

### Task 6: mexc_next bump (separate repository, after 2.10.0 is on pub)

**Files:** `mexc/next/pubspec.yaml:196-199`, `pubspec.lock`

- [ ] **Step 1:** In mexc_next, branch off `develop`; set `flexi_kline`, `flexi_kline_draw_tools`, `flexi_kline_indicators` to `2.10.0`; `fvm dart run melos bootstrap`.
- [ ] **Step 2:** `bash script/verify.sh` green (mexc_next rules: no bare `dart analyze`).
- [ ] **Step 3:** On a real device (Hamber's approval for the build first), pinch-zoom the spot and futures K-line; confirm no visible judder. Commit `chore(deps): bump flexi_kline to 2.10.0`.
