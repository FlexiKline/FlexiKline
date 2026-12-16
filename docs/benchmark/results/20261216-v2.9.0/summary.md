# L3 device summary

- device: iPhone_16 (iOS_27.2.1_24B156), impeller, 60Hz, budget 16.67ms
- target: `2.9.0` (`c53638a25b`), 2 runs
- baseline: `2.8.5` (`494b73b29e`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 1.30 → 0.99 | 0.97 → 1.07 | 1.08 → 1.18 | 1.76 → 1.59 | 0.0% → 0.0% | - | 80 → 79 | 15 → 14 | 323 → 320 | 2.5% |
| pan/full | 4.89 → 4.06 | 1.43 → 1.42 ~ | 1.70 → 1.78 | 6.26 → 5.76 | 0.0% → 0.0% | - | 84 → 86 | 3 → 5 | 315 → 307 | 14.4% |
| fling/full | 4.00 → 3.76 | 1.25 → 1.29 | 1.41 → 1.43 | 4.96 → 4.76 | 0.0% → 0.0% | - | 90 → 90 | 4 → 3 | 384 → 384 | 2.8% |
| scale/full | 3.25 → 3.21 ~ | 1.60 → 1.67 | 2.33 → 2.33 | 4.25 → 5.54 | 0.0% → 0.0% | - | 91 → 93 | 1 → 1 | 366 → 366 | 2.4% |
| zoom/full | 3.03 → 2.87 | 1.39 → 1.41 | 1.53 → 1.53 | 3.37 → 3.29 | 0.0% → 0.0% | - | 96 → 94 | -2 → -1 | 366 → 366 | 1.2% |
| cross/full | 4.39 → 4.04 | 1.31 → 1.64 | 1.59 → 1.96 | 5.85 → 4.99 | 0.0% → 0.0% | - | 100 → 101 | 4 → 5 | 472 → 472 | 4.4% |
| resize/full | 3.22 → 3.05 | 1.36 → 1.40 | 1.46 → 1.54 | 4.12 → 3.63 | 0.0% → 0.0% | - | 105 → 103 | 3 → 2 | 471 → 471 | 1.2% |
| realtime/full | 2.58 → 2.51 | 1.44 → 1.45 ~ | 1.56 → 1.57 | 4.60 → 4.43 | 0.0% → 0.0% | - | 107 → 105 | 3 → -1 | 362 → 362 | 1.8% |
| startup/full | 0.27 → 0.26 ~ | 1.37 → 1.39 ~ | 1.46 → 1.50 | 3.92 → 3.89 | 0.0% → 0.0% | 33.84 → 33.85 | 107 → 107 | 0 → 1 | 390 → 390 | 6.2% |
| switch/full | 0.25 → 0.24 | 1.41 → 1.41 ~ | 1.50 → 1.53 | 3.23 → 3.13 | 0.0% → 0.0% | 13.44 → 13.76 | 109 → 110 | 3 → 3 | 366 → 366 | 3.7% |
| history/full | 4.27 → 4.02 ~ | 1.25 → 1.41 | 1.54 → 1.74 | 5.08 → 4.84 | 0.0% → 0.0% | 14.77 → 13.46 | 106 → 105 | -3 → -6 | 315 → 305 | 9.1% |
| indicators/full | 0.24 → 0.24 ~ | 1.36 → 1.39 ~ | 1.45 → 1.49 | 4.38 → 4.02 | 0.0% → 0.0% | 14.67 → 14.61 | 108 → 108 | -2 → -2 | 366 → 366 | 2.6% |
| memory/full | 4.62 → 4.00 | 1.32 → 1.40 | 1.60 → 1.78 | 5.40 → 4.87 | 0.0% → 0.0% | - | 122 → 118 | 15 → 7 | 312 → 307 | 2.6% |
| draw/base | 3.43 → 2.83 | 1.11 → 1.53 | 1.42 → 1.93 | 4.40 → 3.33 | 0.0% → 0.0% | - | 116 → 112 | -15 → -20 | 319 → 312 | 12.0% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
# L3 device summary

- device: PLZ110 (Android_17), impeller, 60Hz, budget 16.67ms
- target: `2.9.0` (`c53638a25b`), 2 runs
- baseline: `2.8.5` (`494b73b29e`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 1.74 → 1.37 | 2.33 → 2.46 | 2.48 → 2.62 | 2.51 → 2.67 | 0.0% → 0.0% | - | 278 → 278 | 23 → 22 | 335 → 335 | 2.3% |
| pan/full | 5.43 → 4.91 ~ | 2.99 → 3.21 ~ | 3.37 → 3.57 | 7.85 → 6.91 | 0.0% → 0.0% | - | 286 → 283 | 6 → 6 | 322 → 321 | 16.9% |
| fling/full | 5.27 → 4.95 | 2.07 → 2.21 | 3.10 → 3.10 | 6.67 → 6.33 | 0.0% → 0.0% | - | 291 → 286 | 4 → 3 | 385 → 385 | 1.7% |
| scale/full | 3.69 → 3.71 ~ | 3.05 → 3.20 | 3.68 → 4.11 | 5.22 → 6.56 | 0.0% → 0.0% | - | 296 → 291 | 5 → 4 | 366 → 366 | 2.0% |
| zoom/full | 3.29 → 3.11 | 3.11 → 3.18 | 3.23 → 3.31 | 4.17 → 4.03 | 0.0% → 0.0% | - | 298 → 294 | 1 → 2 | 366 → 366 | 1.5% |
| cross/full | 5.34 → 4.72 | 3.25 → 3.74 | 3.42 → 3.90 | 6.27 → 5.59 | 0.0% → 0.0% | - | 302 → 297 | 3 → 2 | 366 → 366 | 2.8% |
| resize/full | 3.82 → 3.43 | 2.84 → 3.05 | 3.15 → 3.36 | 5.14 → 4.33 | 0.0% → 0.0% | - | 304 → 300 | 1 → 3 | 471 → 471 | 5.3% |
| realtime/full | 3.28 → 3.01 ~ | 2.88 → 2.88 ~ | 3.09 → 3.07 | 5.22 → 4.33 | 0.0% → 0.0% | - | 306 → 302 | 1 → 1 | 365 → 365 | 22.0% |
| startup/full | 0.38 → 0.35 ~ | 2.74 → 2.80 ~ | 2.90 → 2.97 | 5.69 → 5.54 | 0.0% → 0.0% | 34.33 → 34.43 | 307 → 303 | 0 → 1 | 390 → 390 | 13.0% |
| switch/full | 0.26 → 0.26 ~ | 2.82 → 2.91 ~ | 3.02 → 3.02 | 4.99 → 4.58 | 0.0% → 0.0% | 11.87 → 12.68 | 312 → 311 | 7 → 8 | 366 → 366 | 12.7% |
| history/full | 5.08 → 4.55 ~ | 3.22 → 3.20 ~ | 3.48 → 3.65 | 6.92 → 6.29 | 0.0% → 0.0% | 13.77 → 16.18 | 319 → 315 | 5 → 5 | 324 → 322 | 12.4% |
| indicators/full | 0.25 → 0.26 ~ | 2.76 → 2.81 ~ | 2.90 → 2.98 | 5.65 → 5.15 | 0.0% → 0.0% | 13.22 → 13.30 | 318 → 315 | -1 → -1 | 366 → 366 | 21.9% |
| memory/full | 5.20 → 4.57 | 3.20 → 3.48 | 3.49 → 3.68 | 6.52 → 5.33 | 0.0% → 0.0% | - | 326 → 323 | 8 → 8 | 318 → 321 | 5.6% |
| draw/base | 4.00 → 3.01 | 2.72 → 3.31 | 3.20 → 3.68 | 4.78 → 3.92 | 0.0% → 0.0% | - | 328 → 319 | -1 → -4 | 332 → 327 | 2.6% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
# L3 device summary

- device: ANP-AN00 (Android_14), impeller, 60Hz, budget 16.67ms
- target: `2.9.0` (`c53638a25b`), 2 runs
- baseline: `2.8.5` (`494b73b29e`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 3.79 → 4.21 ~ | 3.89 → 4.33 ~ | 4.85 → 5.45 | 8.00 → 6.87 | 0.0% → 0.0% | - | 163 → 164 | 19 → 18 | 336 → 333 | 56.9% |
| pan/full | 8.75 → 8.82 ~ | 5.22 → 5.69 ~ | 6.01 → 6.56 | 12.63 → 12.12 | 0.0% → 0.0% | - | 172 → 173 | 9 → 8 | 318 → 320 | 12.9% |
| fling/full | 8.87 → 8.71 ~ | 5.18 → 5.58 | 6.63 → 6.67 | 12.43 → 11.45 | 0.0% → 0.0% | - | 177 → 179 | 4 → 5 | 388 → 388 | 5.1% |
| scale/full | 6.36 → 6.32 ~ | 5.73 → 5.79 ~ | 7.58 → 7.56 | 10.25 → 10.16 | 0.0% → 0.0% | - | 182 → 184 | 5 → 4 | 366 → 366 | 3.1% |
| zoom/full | 5.81 → 5.71 ~ | 5.08 → 5.08 ~ | 5.83 → 5.90 | 9.16 → 7.93 | 0.0% → 0.0% | - | 185 → 188 | 1 → 3 | 366 → 366 | 5.4% |
| cross/full | 8.94 → 8.06 | 5.33 → 6.54 | 6.60 → 7.13 | 11.31 → 10.49 | 0.0% → 0.0% | - | 188 → 191 | 2 → 2 | 448 → 448 | 3.5% |
| resize/full | 6.69 → 6.21 | 5.24 → 5.54 | 6.50 → 6.28 | 20.70 → 18.60 | 0.6% → 0.4% | - | 191 → 191 | 3 → 0 | 469 → 469 | 4.2% |
| realtime/full | 15.00 → 14.57 ~ | 5.35 → 5.45 ~ | 6.38 → 6.54 | 22.66 → 20.52 | 4.0% → 1.8% | - | 192 → 192 | 1 → 1 | 326 → 331 | 24.8% |
| startup/full | 1.09 → 0.99 ~ | 5.09 → 5.26 ~ | 6.02 → 5.99 | 23.79 → 23.57 | 2.2% → 1.4% | 54.65 → 53.46 | 197 → 198 | 6 → 6 | 355 → 353 | 13.8% |
| switch/full | 0.98 → 0.97 ~ | 5.50 → 5.62 ~ | 6.18 → 6.63 | 12.70 → 10.63 | 0.0% → 0.0% | 25.47 → 27.24 | 202 → 203 | 4 → 6 | 369 → 368 | 5.4% |
| history/full | 8.43 → 7.83 | 5.27 → 5.80 | 6.78 → 6.99 | 17.01 → 18.62 | 0.3% → 0.3% | 13.79 → 13.96 | 203 → 203 | 3 → 0 | 315 → 318 | 6.0% |
| indicators/full | 0.98 → 1.03 | 5.34 → 5.49 ~ | 6.25 → 6.33 | 16.88 → 18.70 | 0.3% → 0.3% | 28.94 → 29.33 | 203 → 203 | -1 → -0 | 368 → 370 | 4.1% |
| memory/full | 8.86 → 7.86 | 5.35 → 5.84 | 6.02 → 6.49 | 18.13 → 12.35 | 0.3% → 0.0% | - | 211 → 211 | 8 → 11 | 315 → 317 | 5.4% |
| draw/base | 7.50 → 5.92 | 4.44 → 6.01 | 5.19 → 6.91 | 45.81 → 8.81 | 0.6% → 0.0% | - | 214 → 207 | 3 → -5 | 314 → 324 | 4.9% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
# L3 device summary

- device: ANP-AN00 (Android_14), impeller, 120Hz, budget 8.33ms
- target: `2.9.0` (`c53638a25b`), 2 runs
- baseline: `2.8.5` (`494b73b29e`), 2 runs
- Flutter 3.50.0, profile build; values are medians over windows, in ms
- percentiles use nearest rank, medians over an even count take the upper one; `op p50` is accurate to about one frame; `noise` is the relative spread of p90 between runs of the same version, `~` marks a difference within it; `RSS MB` is the process RSS at the end of each window and includes heap left by earlier scenarios, `ΔRSS MB` subtracts the RSS measured before the scenario mounted (no forced GC, approximate)

| scenario | build p90 | raster p90 | raster p99 | worst | over budget | op p50 | RSS MB | ΔRSS MB | frames | noise |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| pan/base | 2.37 → 1.65 | 3.11 → 3.37 | 3.83 → 4.21 | 8.79 → 5.39 | 0.3% → 0.0% | - | 166 → 163 | 20 → 18 | 627 → 634 | 7.6% |
| pan/full | 7.36 → 6.08 | 4.01 → 4.41 | 5.08 → 5.40 | 10.90 → 11.27 | 4.9% → 0.8% | - | 174 → 183 | 8 → 20 | 560 → 600 | 4.0% |
| fling/full | 5.29 → 5.38 ~ | 3.65 → 4.21 | 4.45 → 4.86 | 9.07 → 9.51 | 0.1% → 0.1% | - | 181 → 188 | 5 → 4 | 768 → 768 | 5.6% |
| scale/full | 4.64 → 4.23 | 4.16 → 4.38 | 5.28 → 5.41 | 14.63 → 8.73 | 0.6% → 0.1% | - | 200 → 195 | 18 → 7 | 726 → 726 | 4.5% |
| zoom/full | 4.39 → 4.16 | 4.21 → 4.30 ~ | 4.98 → 5.14 | 11.61 → 7.86 | 0.6% → 0.0% | - | 201 → 200 | 1 → 3 | 726 → 726 | 3.6% |
| cross/full | 6.31 → 4.96 | 4.37 → 5.11 | 5.13 → 5.87 | 17.90 → 9.01 | 3.5% → 0.2% | - | 205 → 201 | 4 → 1 | 678 → 904 ! | 5.4% |
| resize/full | 4.37 → 4.16 | 4.11 → 4.49 | 4.93 → 5.30 | 15.71 → 8.45 | 2.0% → 0.1% | - | 204 → 202 | 5 → 1 | 940 → 941 | 1.7% |
| realtime/full | 0.85 → 0.89 ~ | 4.24 → 4.32 ~ | 4.94 → 5.00 | 10.86 → 10.62 | 0.3% → 0.3% | - | 203 → 203 | -0 → 1 | 731 → 731 | 13.2% |
| startup/full | 0.59 → 0.62 ~ | 4.24 → 4.30 ~ | 4.78 → 4.91 | 8.46 → 10.64 | 0.1% → 0.1% | 28.64 → 29.68 | 204 → 203 | 4 → 1 | 763 → 764 | 4.4% |
| switch/full | 0.54 → 0.56 ~ | 4.25 → 4.42 ~ | 4.91 → 5.13 | 7.15 → 6.51 | 0.0% → 0.0% | 10.96 → 11.61 | 207 → 207 | 2 → 4 | 731 → 731 | 4.6% |
| history/full | 7.00 → 6.21 | 3.94 → 4.28 | 4.95 → 5.34 | 15.03 → 14.04 | 1.9% → 0.7% | 9.26 → 8.63 | 206 → 206 | -2 → -0 | 587 → 600 | 2.5% |
| indicators/full | 0.58 → 0.56 ~ | 4.20 → 4.28 ~ | 4.91 → 5.02 | 8.52 → 7.33 | 0.1% → 0.0% | 14.62 → 14.29 | 206 → 206 | -0 → -0 | 732 → 732 | 14.0% |
| memory/full | 7.23 → 5.96 | 4.11 → 4.38 | 5.00 → 5.43 | 15.60 → 10.68 | 2.4% → 0.8% | - | 213 → 213 | 7 → 7 | 582 → 601 | 2.8% |
| draw/base | 6.20 → 4.43 | 3.55 → 4.48 | 4.33 → 5.70 | 32.58 → 8.57 | 1.4% → 0.2% | - | 217 → 208 | 3 → -7 | 571 → 617 | 8.6% |

Each cell is `baseline → target`; `frames` is frames per window, `!` marks a difference above 10% (the two versions drew a different amount of work).
