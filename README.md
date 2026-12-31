# Clowder: Alley Siege

[![Clowder CI & Release Export](https://github.com/murziksasha/TD_CAT_GAME_CLOWDER/actions/workflows/ci.yml/badge.svg?branch=feat/round3-audio-access)](https://github.com/murziksasha/TD_CAT_GAME_CLOWDER/actions/workflows/ci.yml)

**Clowder: Alley Siege** is a free, single-player path tower defense built in **Godot 4.3+** (GDScript, deterministic 30 Hz simulation). Cats defend the alley bowl against waves of mice and giant rats — with zero ads, zero loot boxes, and zero real-money purchases.

## Quick Start

- **Play:** `npm start` (or `npm run game`, `run_game.bat`, or open `project.godot` in Godot 4.4+)
- **Editor:** `npm run editor`

## Key Features (Round 5)

- **Gamepad Support:** Full Xbox & PlayStation controller play (`presentation/gamepad_input.gd`) with auto-detected button prompts switching dynamically between keyboard and controller glyphs, grid-snapping virtual map cursor, radial cat selector, full modal focus navigation, and gamepad button rebinding persisted in Settings.
- **Local 2-Player Co-op:** Shared-screen 2-player co-op (`sim/coop.gd`) supporting Split Kibble (deterministic 50/50 income split + Kibble Transfer `[T]`) or Shared Purse, colored ownership (P1 Teal, P2 Orange), dual cursors, bit-exact 2P replay determinism, Map Select 2P entry, Co-op achievements, and a dedicated Co-op Leaderboard tab.
- **Seasonal Event System:** Data-driven events (`content/events/new_year_lantern_festival.json`, `sim/seasonal_events.gd`) kicking off with the **New Year Lantern Festival** (Dec 20 – Jan 10, year-wrap safe): snowy lantern & pine garland map overlay, stat-neutral festive mouse hats, 2 original festive cosmetics (`hat_festive_santa_cap.png`, `collar_winter_lantern_scarf.png`), non-currency Lantern Token reward track, event challenge, Settings preview override, and clock-rollback anti-cheat.
- **Boss Rush Mode:** Fight all 6 bosses back-to-back (`content/rounds/boss_rush.json`, `sim/boss_rush.gd`) with scaled per-stage Kibble, 300-tick build phases, deterministic sim-tick split timing & scoring, capped Fishcoin + once-per-map first-clear Golden Bones, a balance gate, and a Boss Rush split leaderboard tab.
- **Daily Quests:** 3 deterministic UTC-date-seeded quests per day (`content/daily_quests.json`, `sim/daily_quests.gd`, `presentation/daily_quests_modal.gd`) with 1 reroll/day, match-event progress tracking, Fishcoin rewards, and +1 Golden Bone for 3/3 completion balanced within the ~2-week first-mythic target.
- **Custom Map Sharing:** Export/import custom alleys as `.clowdermap` JSON files (versioned + SHA-256 checksum) or compact `CLOWDERMAP1:` base64-deflate share codes (`sim/custom_map_io.gd`) with strict bounds, path-length, placement-area, and size validation, plus a Custom Maps browser (`presentation/custom_maps_modal.gd`) with leaderboard support.

## Key Features (Round 3)

- **Audio:** 5 original procedurally synthesized loopable Ogg Vorbis music tracks (Menu, Market, Rooftops/Harbor, Night/Sewers, Boss Siege) with smooth dual-deck crossfading, richer SFX variants with pitch diversity, 10-voice polyphony limiting with priority stealing, and persisted Master / Music / SFX volume sliders & mute toggles.
- **Accessibility:** Deuteranopia, Protanopia, and Tritanopia colorblind coat palettes paired with non-color immunity patterns, 80–150% UI scaling, full InputMap hotkey rebinding with conflict swapping, high-contrast path outlines, and a Reduce Flashing toggle tied into VFX and hit flashes.
- **Big-Wave Performance:** Deterministic 2D spatial hash grid (`sim/spatial_grid.gd`), projectile and VFX dictionary object pooling, and floating text merging/capping with a headless performance gate.
- **Save Backup (Export / Import):** Export your profile from Settings and import with SHA-256 checksum validation, schema migration, confirmation dialog, and automatic backup preservation (invalid files never overwrite your save).
- **Endless Mode & Leaderboard:** Continue past the final round into deterministic, data-driven Endless waves (`content/rounds/endless.json`) with per-map Endless Records tabs in the Leaderboard (best round, hero, cats used, date) and capped milestone Fishcoin rewards (strictly 0 Golden Bones farming).

## Automated Tests

Run the full unified suite (26 suites: 19 balance & atlas gates, Sunny scripted match, Grand Expansion, Save Manager, Phases 1–4, Engagement, Asset Loading, Round 3 Audio/Accessibility/Save Transfer, Performance Gate, Endless Mode, and Godot headless parse/boot check):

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


## Round 6: 2027 Trends Update

- **Expeditions (Roguelite Deckbuilder):** 3-act / 15-row branching map (fight, elite, shop, campfire, event, boss), 23 cards (cat, spell, and aura/economy building cards), 20 balanced relics, deterministic run seeding, mid-run save/resume, and capped meta-progression unlocks (`sim/expedition.gd`, `content/expedition/*.json`).
- **Cat Yard (Cozy Hub):** Decoratable 6×4 home yard with 7 buildings (cafe, cushions, workshop, fish pond, yarn fountain, lantern tree, royal gazebo), wandering unlocked cats, capped offline Fishcoin production (12h / 180 FC cap) with backward-clock anti-cheat, strictly stat-neutral (`sim/cat_yard.gd`, `content/cat_yard.json`).
- **Commander Mode (Action TD):** Optional per-match direct hero control (WASD, gamepad left stick, Android touch stick) with basic attack, dash, 2 abilities, 3-second idle AI takeover, DPS balance gate, and full deterministic replay hash support (`sim/commander.gd`, `presentation/commander_hud.gd`).
- **Daily Seeded Run:** Shared UTC-day seed (map, modifiers, fixed 5-cat pool), one scored attempt per day + unlimited practice, Wordle-style emoji grid share text copied to clipboard, streak tracking, and local history calendar (`sim/daily_seeded_run.gd`).
- **Steam Deck & QoL:** Auto-detected or selectable 1280×800 / 16:10 Steam Deck layout profile with big readable fonts and Steam Input prompts, pause on focus loss, 30/60 FPS cap & battery saver, deterministic build-phase Undo (100% refund), Upgrade Queue, per-cat Auto-Upgrade priority, and Photo Mode with filters & PNG screenshots (`sim/match_qol.gd`, `presentation/deck_layout.gd`, `presentation/photo_mode.gd`).
- **Round 6 Art Repaint:** The 14 Round 6 PNGs in `presentation/art/round6/` (3 expedition card frames 128x176, 4 relic icons 64x64, 7 Cat Yard buildings 96x96) were repainted as warm painterly storybook art matching the cat portraits, with clean transparent backgrounds. `tools/generate_round6_art.py` now only writes flat placeholder fallbacks for missing files and never overwrites the painted art unless `--force` is passed. `tools/test_assets.gd` checks that all 14 load with alpha, clear corners, the expected size, and painted detail.
- **Round 6 Art Wiring:** The Round 6 art is now shown in game. `presentation/round6_art.gd` loads the painted frames, relic icons, and yard buildings (cached, with code-drawn fallbacks if a file is missing). The Expedition screen draws the hand, deck, shop, and card rewards as framed cards (cat portraits, spell and building icons, energy/Kibble badges), shows owned relics as icons with tooltips, and shows relic reward choices with icons. The Cat Yard is a visual 6×4 grass-and-cobble board with painted building sprites, a placement ghost tinted green or red, level badges, a click-to-inspect panel (upgrade/remove), and a collectible offline-production pile. The 16 missing relic icons were painted in the same storybook style, so all 20 relics have 64×64 art. Covered by `tools/test_round6_art_ui.gd`; screenshots via `tools/screenshot_round6_screens.gd`.
- **Expedition & Cat Yard Polish:** Expedition cards show real effect text built from game data (cat role, damage type and key trait; spell and building effects with numbers) in EN/UK/RU, and cost badges show an energy icon and a kibble icon with plain numbers. The Expedition route is a visual branching map (`presentation/expedition_route_map.gd`) with painted node icons, and fight nodes open a playable fight view (`presentation/expedition_fight_view.gd`). `npm run playtest` runs a scripted rendered playthrough under xvfb and saves screenshots to `/workspace/playtest/` (skipped when xvfb is absent); a headless logic variant runs in `npm run test:all`.


## Expedition Building Auras

In Expedition fights, Scratching Post, Watchtower Perch and Lantern Post buff cats inside their radius. Buildings of the same type don't stack (the strongest applies), but different types stack. Buffed cats show a colored ring. Hover or tap a building to see its radius, and tap a cat to see its active bonuses.
