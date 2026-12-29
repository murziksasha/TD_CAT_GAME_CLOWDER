# Clowder: Alley Siege

[![Clowder CI & Release Export](https://github.com/murziksasha/TD_CAT_GAME_CLOWDER/actions/workflows/ci.yml/badge.svg?branch=feat/polish-and-release)](https://github.com/murziksasha/TD_CAT_GAME_CLOWDER/actions/workflows/ci.yml)

**Clowder: Alley Siege** is a free, single-player path tower defense built in **Godot 4.3+** (GDScript, deterministic 30 Hz simulation). Cats defend the alley bowl against waves of mice and giant rats — with zero ads, zero loot boxes, and zero real-money purchases.

## Quick Start

- **Play:** `npm start` (or `npm run game`, `run_game.bat`, or open `project.godot` in Godot 4.4+)
- **Editor:** `npm run editor`

## Automated Tests

Run the full unified suite (18 balance & atlas gates, Sunny scripted match, Grand Expansion, Save Manager, Phases 1–4, Engagement, Asset Loading, and Godot headless parse/boot check):

```bash
npm run test:all
```

Other shortcuts:
- `npm test` — Python balance & atlas harness (18 gates + Bub + Modifiers)
- `npm run test:sunny` — Sunny scripted match acceptance
- `npm run test:expansion` — Testing Lab & Alley Crawl suites
- `npm run test:godot` — Headless GDScript suites & parse/boot check

## Exporting Desktop Builds

Export presets for **Windows Desktop** and **Linux** are configured in `export_presets.cfg` (output goes to `export/`, which is gitignored).

### Local Export (Godot 4.4+ with export templates installed)
```bash
godot --headless --path . --import --quit
mkdir -p export/windows
godot --headless --path . --export-release "Windows Desktop" export/windows/ClowderAlleySiege.exe
```

For Linux:
```bash
mkdir -p export/linux
godot --headless --path . --export-release "Linux" export/linux/ClowderAlleySiege.x86_64
```

### CI Release Builds (GitHub Actions)
- Every push and pull request runs `npm run test:all` on Ubuntu with Godot 4.4.1 headless.
- Pushing a version tag (`v*`, e.g. `v1.0.0`) or running **Actions → Clowder CI & Release Export → Run workflow** builds the Windows Desktop release and uploads `clowder-windows-x64` as a workflow artifact.
