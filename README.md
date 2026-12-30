# Clowder: Alley Siege

[![Clowder CI & Release Export](https://github.com/murziksasha/TD_CAT_GAME_CLOWDER/actions/workflows/ci.yml/badge.svg?branch=feat/round3-audio-access)](https://github.com/murziksasha/TD_CAT_GAME_CLOWDER/actions/workflows/ci.yml)

**Clowder: Alley Siege** is a free, single-player path tower defense built in **Godot 4.3+** (GDScript, deterministic 30 Hz simulation). Cats defend the alley bowl against waves of mice and giant rats — with zero ads, zero loot boxes, and zero real-money purchases.

## Quick Start

- **Play:** `npm start` (or `npm run game`, `run_game.bat`, or open `project.godot` in Godot 4.4+)
- **Editor:** `npm run editor`

## Key Features (Round 3)

- **Audio:** 5 original procedurally synthesized loopable Ogg Vorbis music tracks (Menu, Market, Rooftops/Harbor, Night/Sewers, Boss Siege) with smooth dual-deck crossfading, richer SFX variants with pitch diversity, 10-voice polyphony limiting with priority stealing, and persisted Master / Music / SFX volume sliders & mute toggles.
- **Accessibility:** Deuteranopia, Protanopia, and Tritanopia colorblind coat palettes paired with non-color immunity patterns, 80–150% UI scaling, full InputMap hotkey rebinding with conflict swapping, high-contrast path outlines, and a Reduce Flashing toggle tied into VFX and hit flashes.
- **Big-Wave Performance:** Deterministic 2D spatial hash grid (`sim/spatial_grid.gd`), projectile and VFX dictionary object pooling, and floating text merging/capping with a headless performance gate.
- **Save Backup (Export / Import):** Export your profile from Settings and import with SHA-256 checksum validation, schema migration, confirmation dialog, and automatic backup preservation (invalid files never overwrite your save).
- **Endless Mode & Leaderboard:** Continue past the final round into deterministic, data-driven Endless waves (`content/rounds/endless.json`) with per-map Endless Records tabs in the Leaderboard (best round, hero, cats used, date) and capped milestone Fishcoin rewards (strictly 0 Golden Bones farming).

## Automated Tests

Run the full unified suite (14 suites: 19 balance & atlas gates, Sunny scripted match, Grand Expansion, Save Manager, Phases 1–4, Engagement, Asset Loading, Round 3 Audio/Accessibility/Save Transfer, Performance Gate, Endless Mode, and Godot headless parse/boot check):

```bash
npm run test:all
```

Other shortcuts:
- `npm test` — Python balance & atlas harness (20 gates + Bub + Modifiers)
- `npm run test:sunny` — Sunny scripted match acceptance
- `npm run test:expansion` — Testing Lab & Alley Crawl suites
- `npm run test:godot` — Headless GDScript suites & parse/boot check

## Exporting & Downloading Desktop Builds

Export presets for **Windows Desktop**, **Linux**, and **Android (arm64)** are configured in `export_presets.cfg` (output goes to `export/`, which is gitignored).

### Download a Windows Build from GitHub Actions
1. Open the repository's **Actions → Clowder CI & Release Export** tab.
2. Open the latest completed run triggered by a `v*` tag or manual **Run workflow** dispatch.
3. Under **Artifacts**, click **`clowder-windows-x64`** to download the ZIP containing `ClowderAlleySiege.exe` (and `.pck`).
4. Extract the ZIP to a folder and run `ClowderAlleySiege.exe`.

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

## Round 4 Features (Campaign, Roster, Replays, Stats, RU & Android)

- **Story Campaign:** 5 storybook chapters (15 dialogue scenes across Sunlit Alleys, Market Quarter, Harbor Docks, Rooftop Spires, and Shadow Sewers) with typewriter dialogue overlay, portraits, skip/fast-forward, save migration, and a **Story** archive modal to replay scenes.
- **Expanded Roster:** Two new data-driven cats — **Cinder** (Hunt / Blast ember alchemist) and **Vesper** (Myth / Void astral seer, first Void damage cat) — plus hero **Captain Clover** (Acid lantern scout with *Briar Tonic* and *Clover Volley*), each with custom portraits, 10-frame animated sprite sheets, campaign unlocks, and DPS-per-cost balance gates.
- **Deterministic Replays:** Matches are recorded as versioned seed + action logs in `user://replays/` (last 20 recent + unlimited favorites), verified with SHA-256 sim state hashes, and playable via the seekable **Replay Viewer** (`0.5x–4x`, pause, scrub) from the Results screen and Leaderboards.
- **Lifetime Stats:** Persistent stats screen accessible from the Title Menu tracking matches, wins by difficulty, mice popped by type, damage by cat, favorite cat, best endless round, total Kibble earned, and play streaks — rendered with custom `Control` bar charts.
- **Languages (EN / UK / RU):** Full Russian translation (`content/locales/ru.json`) with 100% key and placeholder parity across English, Ukrainian, and Russian (including all story dialogues).
- **Android (arm64) & Touch Input:** Landscape arm64 Android export preset, touch gesture support (tap to place, long-press for details, pinch-to-zoom, clamped pan, enlarged touch hit targets), and an automated CI debug APK export job (`clowder-android-arm64-debug` artifact with an ephemeral CI debug keystore).
