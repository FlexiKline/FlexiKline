# L3 device summary

- device: SM-S9310 (Android_16), impeller, 120Hz, budget 8.33ms
- target: `2.9.0` (`a4e255c683`), 2 runs
- baseline: `2.9.0` (`c53638a25b`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate); `stall` is the share of frames in which the state the gesture drives (offset, candle width, cross x) did not change, `step CV` the spread of its per-frame change; gesture start, end and reversal frames give both a floor that is the same on both sides

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | stall | step CV | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| scale/full | 2.57 → 3.06 ~ | 2.07 → 2.30 ~ | 2.88 → 3.00 | 5.16 → 5.65 | 0.0% → 0.0% | 13.2% → 4.8% | 0.47 → 0.37 | - | 237 → 237 | 29 → 29 | 726 → 726 | 41.3% |
| pan/base | 1.17 → 1.36 ~ | 1.64 → 2.73 ~ | 2.75 → 3.01 | 2.96 → 3.20 | 0.0% → 0.0% | 5.7% → 0.0% | 0.31 → 0.35 | - | 243 → 241 | 2 → 2 | 685 → 543 ! | 68.5% |
| pan/full | 4.26 → 6.27 | 2.26 → 3.47 | 3.51 → 3.92 | 8.65 → 9.08 | 0.2% → 0.9% | 4.2% → 0.0% | 0.34 → 0.33 | - | 250 → 246 | 6 → 4 | 627 → 466 ! | 41.9% |
| cross/full | 3.81 → 3.81 ~ | 2.44 → 2.46 ~ | 2.58 → 2.59 | 7.15 → 6.57 | 0.0% → 0.0% | 71.7% → 71.3% | 0.30 → 0.32 | - | 255 → 251 | 4 → 5 | 864 → 864 | 3.6% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
