# L3 device summary

- device: iPhone_16 (iOS_27.2.1_24B156), impeller, 60Hz, budget 16.67ms
- target: `2.8.4` (`def48937ed`), 2 runs
- baseline: `2.7.2` (`fea8ea1bde`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 1.66 → 1.35 | 0.97 → 1.08 | 1.05 → 1.20 | 2.00 → 1.97 | 0.0% → 0.0% | - | 79 → 80 | 14 → 15 | 371 → 317 ! | 7.9% |
| pan/full | 4.46 → 4.41 ~ | 1.22 → 1.33 | 1.40 → 1.62 | 5.33 → 5.56 | 0.0% → 0.0% | - | 87 → 88 | 4 → 6 | 370 → 312 ! | 1.1% |
| fling/full | 4.10 → 3.94 ~ | 1.16 → 1.24 | 1.31 → 1.43 | 5.06 → 4.86 | 0.0% → 0.0% | - | 90 → 91 | 1 → 1 | 384 → 384 | 5.2% |
| scale/full | 3.54 → 3.23 | 1.63 → 1.63 ~ | 2.35 → 2.35 | 4.76 → 4.32 | 0.0% → 0.0% | - | 95 → 93 | 3 → 1 | 366 → 366 | 1.6% |
| zoom/full | 3.33 → 3.00 | 1.40 → 1.41 ~ | 1.53 → 1.55 | 3.71 → 3.44 | 0.0% → 0.0% | - | 95 → 99 | 1 → 4 | 366 → 366 | 3.5% |
| cross/full | 4.53 → 4.37 | 1.31 → 1.33 ~ | 1.60 → 1.64 | 5.75 → 5.34 | 0.0% → 0.0% | - | 102 → 102 | 6 → 2 | 472 → 472 | 1.9% |
| resize/full | 3.35 → 3.21 | 1.37 → 1.37 ~ | 1.50 → 1.48 | 4.18 → 3.86 | 0.0% → 0.0% | - | 102 → 107 | 1 → 2 | 471 → 471 | 3.5% |
| realtime/full | 2.84 → 2.56 | 1.47 → 1.48 ~ | 1.59 → 1.58 | 4.80 → 4.67 | 0.0% → 0.0% | - | 105 → 107 | -0 → -3 | 362 → 362 | 2.1% |
| startup/full | 0.59 → 0.29 | 1.40 → 1.41 ~ | 1.53 → 1.54 | 4.23 → 4.03 | 0.0% → 0.0% | 34.04 → 33.83 | 107 → 109 | 1 → 1 | 390 → 390 | 3.2% |
| switch/full | 0.62 → 0.26 | 1.47 → 1.44 ~ | 1.59 → 1.53 | 3.73 → 3.22 | 0.0% → 0.0% | 13.66 → 13.95 | 114 → 111 | 8 → 2 | 366 → 366 | 2.5% |
| history/full | 4.36 → 4.34 ~ | 1.21 → 1.29 | 1.35 → 1.53 | 5.44 → 5.13 | 0.0% → 0.0% | 14.22 → 15.43 | 112 → 109 | -4 → -3 | 369 → 312 ! | 2.7% |
| indicators/full | 0.60 → 0.27 | 1.41 → 1.42 ~ | 1.51 → 1.54 | 4.16 → 4.20 | 0.0% → 0.0% | 14.56 → 14.37 | 110 → 108 | -9 → -2 | 366 → 366 | 5.8% |
| memory/full | 4.47 → 4.46 ~ | 1.24 → 1.33 | 1.38 → 1.54 | 5.61 → 5.54 | 0.0% → 0.0% | - | 120 → 124 | 11 → 16 | 370 → 318 ! | 3.6% |
| draw/base | 3.63 → 3.40 ~ | 1.01 → 1.18 | 1.29 → 1.46 | 4.27 → 4.12 | 0.0% → 0.0% | - | 120 → 119 | -14 → -11 | 370 → 313 ! | 8.2% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
# L3 device summary

- device: PLZ110 (Android_17), impeller, 60Hz, budget 16.67ms
- target: `2.8.4` (`def48937ed`), 2 runs
- baseline: `2.7.2` (`fea8ea1bde`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 2.00 → 1.73 ~ | 2.21 → 2.46 ~ | 2.28 → 2.62 | 2.65 → 2.65 | 0.0% → 0.0% | - | 264 → 266 | 19 → 22 | 370 → 335 | 20.9% |
| pan/full | 6.51 → 5.77 ~ | 2.74 → 3.38 | 3.29 → 3.54 | 7.62 → 7.25 | 0.0% → 0.0% | - | 272 → 271 | 7 → 6 | 372 → 320 ! | 18.0% |
| fling/full | 6.01 → 5.33 | 2.04 → 2.10 ~ | 2.92 → 3.11 | 7.80 → 6.82 | 0.0% → 0.0% | - | 278 → 276 | 4 → 5 | 385 → 385 | 10.2% |
| scale/full | 4.17 → 3.71 | 3.08 → 3.20 ~ | 3.79 → 4.08 | 6.17 → 5.49 | 0.0% → 0.0% | - | 283 → 280 | 5 → 4 | 366 → 366 | 8.3% |
| zoom/full | 3.86 → 3.30 | 2.87 → 3.26 | 3.28 → 3.36 | 4.76 → 4.06 | 0.0% → 0.0% | - | 285 → 282 | 1 → 2 | 366 → 366 | 7.9% |
| cross/full | 5.74 → 5.44 | 3.21 → 3.41 | 3.55 → 3.55 | 6.74 → 6.76 | 0.0% → 0.0% | - | 289 → 287 | 3 → 4 | 366 → 366 | 3.1% |
| resize/full | 4.13 → 3.86 | 2.94 → 2.95 ~ | 3.28 → 3.28 | 5.71 → 5.49 | 0.0% → 0.0% | - | 292 → 289 | 2 → 2 | 471 → 471 | 1.9% |
| realtime/full | 3.58 → 3.35 | 3.01 → 2.98 ~ | 3.22 → 3.19 | 5.70 → 5.24 | 0.0% → 0.0% | - | 293 → 291 | 0 → 1 | 365 → 365 | 6.3% |
| startup/full | 0.76 → 0.36 | 2.74 → 2.75 ~ | 3.02 → 2.98 | 6.38 → 5.72 | 0.0% → 0.0% | 34.85 → 34.16 | 302 → 294 | 10 → 3 | 390 → 390 | 4.3% |
| switch/full | 0.77 → 0.27 | 2.96 → 2.94 ~ | 3.07 → 3.01 | 4.78 → 4.67 | 0.0% → 0.0% | 14.66 → 12.31 | 306 → 298 | 4 → 6 | 366 → 366 | 5.9% |
| history/full | 5.39 → 5.11 | 2.82 → 3.33 | 3.43 → 3.62 | 8.19 → 7.07 | 0.0% → 0.0% | 13.29 → 14.02 | 306 → 303 | -1 → 5 | 371 → 320 ! | 4.1% |
| indicators/full | 0.90 → 0.27 | 2.94 → 2.82 ~ | 3.07 → 3.06 | 5.51 → 5.41 | 0.0% → 0.0% | 13.46 → 13.43 | 304 → 302 | -1 → -1 | 366 → 366 | 11.1% |
| memory/full | 5.58 → 5.29 | 2.94 → 3.43 | 3.47 → 3.66 | 6.66 → 6.43 | 0.0% → 0.0% | - | 312 → 309 | 8 → 7 | 371 → 318 ! | 2.6% |
| draw/base | 4.60 → 4.12 | 2.65 → 2.91 | 3.02 → 3.36 | 5.89 → 5.37 | 0.0% → 0.0% | - | 313 → 310 | -2 → -2 | 370 → 330 ! | 5.5% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
# L3 device summary

- device: ANP-AN00 (Android_14), impeller, 60Hz, budget 16.67ms
- target: `2.8.4` (`def48937ed`), 2 runs
- baseline: `2.7.2` (`fea8ea1bde`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 4.34 → 3.85 ~ | 4.41 → 4.40 ~ | 5.50 → 5.50 | 6.25 → 7.72 | 0.0% → 0.0% | - | 161 → 161 | 19 → 19 | 371 → 336 | 17.6% |
| pan/full | 10.65 → 9.71 ~ | 5.11 → 5.63 ~ | 5.99 → 7.92 | 14.20 → 13.07 | 0.0% → 0.0% | - | 170 → 169 | 9 → 8 | 373 → 320 ! | 13.8% |
| fling/full | 9.34 → 8.96 ~ | 5.31 → 5.25 ~ | 6.19 → 7.01 | 11.31 → 11.46 | 0.0% → 0.0% | - | 177 → 176 | 5 → 5 | 388 → 388 | 24.2% |
| scale/full | 7.12 → 6.78 ~ | 5.74 → 5.91 ~ | 7.42 → 7.51 | 10.19 → 10.26 | 0.0% → 0.0% | - | 184 → 180 | 5 → 4 | 366 → 366 | 10.9% |
| zoom/full | 6.61 → 5.96 | 5.08 → 5.26 ~ | 5.78 → 5.88 | 8.63 → 8.73 | 0.0% → 0.0% | - | 187 → 184 | 3 → 2 | 366 → 366 | 9.7% |
| cross/full | 9.64 → 8.98 | 5.36 → 5.38 ~ | 6.23 → 6.20 | 12.20 → 11.07 | 0.0% → 0.0% | - | 189 → 187 | 2 → 3 | 448 → 448 | 3.0% |
| resize/full | 7.18 → 6.72 | 5.23 → 5.25 ~ | 6.16 → 5.96 | 21.95 → 21.91 | 0.4% → 0.9% | - | 189 → 190 | 0 → 3 | 471 → 469 | 2.0% |
| realtime/full | 6.98 → 14.73 | 5.84 → 5.39 ~ | 6.59 → 6.27 | 20.80 → 21.04 | 2.7% → 2.7% | - | 189 → 190 | 1 → 1 | 367 → 330 ! | 13.6% |
| startup/full | 1.66 → 1.05 | 5.45 → 5.15 ~ | 6.25 → 6.20 | 23.96 → 24.71 | 1.7% → 2.2% | 50.40 → 56.23 | 200 → 197 | 11 → 7 | 395 → 356 | 26.3% |
| switch/full | 2.90 → 0.95 | 5.91 → 5.53 ~ | 7.34 → 7.40 | 12.50 → 13.69 | 0.0% → 0.0% | 24.76 → 28.72 | 203 → 200 | 7 → 3 | 371 → 369 | 10.7% |
| history/full | 9.38 → 8.57 | 5.22 → 5.43 | 6.69 → 6.43 | 11.20 → 17.56 | 0.0% → 0.3% | 15.98 → 13.31 | 201 → 201 | 0 → 3 | 373 → 311 ! | 3.1% |
| indicators/full | 3.07 → 0.94 | 5.51 → 5.37 ~ | 6.25 → 6.23 | 13.86 → 14.77 | 0.0% → 0.0% | 26.56 → 29.04 | 201 → 201 | 1 → -1 | 373 → 369 | 7.4% |
| memory/full | 9.63 → 8.89 | 5.25 → 5.62 | 5.99 → 6.16 | 12.23 → 18.54 | 0.0% → 0.3% | - | 209 → 209 | 8 → 8 | 372 → 312 ! | 5.4% |
| draw/base | 8.79 → 7.68 | 4.66 → 4.68 ~ | 5.38 → 5.63 | 38.54 → 43.70 | 0.3% → 0.6% | - | 209 → 211 | -3 → 1 | 371 → 313 ! | 8.1% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
# L3 device summary

- device: ANP-AN00 (Android_14), impeller, 120Hz, budget 8.33ms
- target: `2.8.4` (`def48937ed`), 2 runs
- baseline: `2.7.2` (`fea8ea1bde`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 2.82 → 2.37 | 3.15 → 3.14 ~ | 4.02 → 3.96 | 6.79 → 9.13 | 0.0% → 0.2% | - | 164 → 162 | 19 → 17 | 735 → 621 ! | 6.0% |
| pan/full | 6.61 → 7.27 ~ | 4.07 → 4.07 ~ | 4.77 → 5.09 | 10.38 → 11.67 | 1.6% → 2.8% | - | 173 → 173 | 8 → 10 | 736 → 572 ! | 34.9% |
| fling/full | 5.38 → 5.36 ~ | 3.60 → 3.69 ~ | 4.35 → 4.48 | 8.73 → 9.89 | 0.1% → 0.3% | - | 181 → 180 | 6 → 5 | 768 → 768 | 36.0% |
| scale/full | 5.25 → 4.46 ~ | 4.04 → 4.20 ~ | 5.35 → 5.45 | 11.08 → 8.37 | 0.3% → 0.1% | - | 187 → 184 | 5 → 4 | 726 → 726 | 128.1% |
| zoom/full | 4.90 → 4.17 ~ | 3.91 → 4.27 ~ | 4.99 → 4.92 | 8.44 → 7.17 | 0.1% → 0.0% | - | 190 → 187 | 2 → 1 | 726 → 726 | 36.9% |
| cross/full | 6.19 → 6.05 ~ | 4.45 → 4.46 ~ | 5.17 → 5.28 | 10.60 → 11.91 | 2.3% → 1.7% | - | 193 → 190 | 3 → 2 | 904 → 904 | 46.6% |
| resize/full | 4.69 → 4.55 ~ | 4.06 → 4.34 ~ | 4.82 → 5.01 | 8.78 → 15.02 | 0.1% → 2.1% | - | 193 → 203 | 0 → 14 | 940 → 940 | 113.2% |
| realtime/full | 2.06 → 0.92 | 4.33 → 4.41 ~ | 5.23 → 5.26 | 9.48 → 10.02 | 0.3% → 0.4% | - | 191 → 203 | -2 → -0 | 736 → 730 | 6.3% |
| startup/full | 1.24 → 0.65 | 4.34 → 4.41 ~ | 4.97 → 4.99 | 9.47 → 10.72 | 0.3% → 0.5% | 30.31 → 29.25 | 202 → 202 | 11 → -1 | 764 → 762 | 13.0% |
| switch/full | 1.32 → 0.56 | 4.45 → 4.49 ~ | 5.25 → 5.17 | 10.95 → 7.26 | 0.1% → 0.0% | 12.13 → 11.23 | 206 → 206 | 3 → 3 | 733 → 731 | 9.0% |
| history/full | 6.01 → 7.09 | 3.92 → 4.12 ~ | 4.79 → 5.08 | 14.88 → 16.22 | 1.4% → 2.6% | 9.29 → 7.97 | 206 → 206 | -0 → 0 | 735 → 574 ! | 5.5% |
| indicators/full | 1.41 → 0.54 ~ | 7.46 → 4.40 ~ | 10.04 → 5.00 | 11.83 → 8.44 | 5.4% → 0.1% | 14.02 → 14.08 | 205 → 205 | -1 → -0 | 735 → 732 | 120.7% |
| memory/full | 6.09 → 7.41 | 4.02 → 4.14 ~ | 4.72 → 5.18 | 12.48 → 15.53 | 1.4% → 1.9% | - | 213 → 212 | 10 → 7 | 735 → 571 ! | 5.8% |
| draw/base | 6.58 → 6.36 ~ | 3.51 → 3.61 ~ | 4.36 → 4.72 | 32.86 → 31.87 | 1.8% → 1.4% | - | 217 → 214 | 2 → 1 | 717 → 577 ! | 11.1% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
