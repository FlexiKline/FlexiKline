# L3 device summary

- device: SM-S9310 (Android_16), impeller, 120Hz, budget 8.33ms
- target: `2.10.0` (`501a7c27bc`), 2 runs
- baseline: `2.9.0` (`c53638a25b`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate); `stall` is the share of frames in which the state the gesture drives (offset, candle width, cross x) did not change, `step CV` the spread of its per-frame change; gesture start, end and reversal frames give both a floor that is the same on both sides

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | stall | step CV | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 1.12 → 1.25 | 1.19 → 1.23 ~ | 1.30 → 1.33 | 1.99 → 1.95 | 0.0% → 0.0% | 8.3% → 0.7% | 0.26 → 0.00 | - | 225 → 225 | 20 → 21 | 840 → 720 ! | 6.1% |
| pan/full | 4.26 → 4.18 ~ | 1.92 → 1.97 | 2.05 → 2.07 | 6.43 → 6.57 | 0.0% → 0.0% | 12.4% → 0.7% | 0.30 → 0.00 | - | 235 → 235 | 9 → 9 | 720 → 720 | 2.4% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
