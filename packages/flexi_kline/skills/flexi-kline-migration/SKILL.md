---
name: flexi-kline-migration
description: Use when upgrading flexi_kline, or when an upgrade brings compile errors, missing APIs, saved configuration that no longer loads, or changes in gestures or appearance. Gives old-to-new replacements, saved-data handling and behavior changes per version.
metadata:
  install-from: package
---

# flexi_kline migration

## Guidelines

- Read the current version from `pubspec.lock`, decide the target version, and migrate **one version at a time**; do not skip the files of intermediate versions.
- Upgrade the companion packages from the same repository together: the required `flexi_painting`, `flexi_kline_draw_tools` and `flexi_kline_indicators` versions are at the top of each version file.
- Each file covers one version. Search the project for every "old → new" entry and replace it; entries with no match are not used by the project, skip them.
- Entries marked "saved data" make configuration saved by the old version fail to load; convert the data, do not only change the code.
- Afterwards run `dart analyze` (or `flutter analyze`) and use the errors and warnings to find what is left; then go through the behavior changes of the version file, which produce no errors.

## Version files

| From → to | File |
| --------- | ---- |
| 2.6.x → 2.7.x | `references/2.7.md` |
| 2.7.x → 2.8.x | `references/2.8.md` |
| 2.8.x → 2.9.x | `references/2.9.md` |
