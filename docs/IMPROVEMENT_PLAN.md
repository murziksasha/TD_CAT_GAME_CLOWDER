# Clowder: Alley Siege — Gameplay Overhaul Improvement Plan

This document specifies the four-phase gameplay, retention, combat depth, and content overhaul for **Clowder: Alley Siege**, built on top of `feat/improve_gameplay` while preserving every core law in `AGENTS.md`:

- **Determinism**: `sim/` runs at 30 Hz with seeded RNG only. No wall-clock `Time` / `OS` calls inside `sim/` match simulation; UTC timestamps for daily rewards are injected from `presentation/`.
- **Economy boundary**: Kibble (in-match), Fishcoin (tricks & standard looks), and Golden Bones (mythic looks & daily super points). **No third meta currency**, no loot boxes, no real-money shop, cosmetics remain 100% stat-neutral.
- **Kibble integrity**: Pop Kibble remains tied to actual HP removed; leaked HP pays nothing.
- **Locale parity**: Every player-facing string is added to both `content/locales/en.json` and `content/locales/uk.json`.
- **Modularity**: New systems live in dedicated modules (`sim/daily_rewards.gd`, `sim/synergies.gd`, `sim/stars.gd`, `presentation/daily_rewards_modal.gd`, `presentation/cosmetic_overlay.gd`, etc.) rather than bloating `presentation/main.gd` or `sim/match.gd`.

---

## Audit of Existing Gaps

1. **Backup save never restored**: `sim/save_manager.gd` writes `user://save_profile.json.bak` on save, but `load_profile()` resets directly to default on corruption/tamper without attempting backup recovery.
2. **Cosmetics cannot be equipped or rendered**: `economy.owned_shop_ids` records purchases, but there is no `equipped_cosmetics` state, no Equip/Preview button in `shop_modal.gd`, and `actor_draw.gd` / `world_draw.gd` / `vfx.gd` never read cosmetic IDs.
3. **Daily Challenge hidden**: `get_daily_challenge()` and `claim_daily_challenge()` exist in `sim/save_manager.gd` but no UI surfaces them.
4. **Loadout Tricks hardcoded**: `presentation/loadout_modal.gd` only exposes 3 hardcoded tricks instead of all 8 from `content/tricks.json` gated by ownership/level.
5. **Map unlocks not enforced & dangling character unlocks**: `presentation/map_select_modal.gd` ignores `unlocked_maps`, and `content/levels.json` references `honey`, `obsidian`, and `velvet` which have no content files.

---

## Phase 1 — Connect Existing Systems, Daily Rewards & Combat Feel

### Goals & Design Numbers
1. **Backup Save Recovery & Atomic Migration** (`sim/save_manager.gd`)
   - On `load_profile()`: if primary `save_profile.json` is missing, unreadable, malformed JSON, or fails SHA-256 checksum, attempt to load and verify `save_profile.json.bak` before falling back to defaults.
   - Never overwrite a valid `.bak` when loading fails or when writing a corrupted primary.
   - Explicit recursive migration helper (`_migrate_profile_schema()`) merges missing nested keys (`economy`, `daily_rewards`, `equipped_cosmetics`, `map_stars`, `settings`, `mastery`) without clobbering existing player data.
2. **Wearable Cosmetics: Equip, Preview & Overlay Rendering** (`sim/save_manager.gd`, `presentation/cosmetic_overlay.gd`, `presentation/shop_modal.gd`, `presentation/actor_draw.gd`)
   - Store `equipped_cosmetics` in profile: `{ "cats": { "<cat_id>": { "hat": "", "collar": "", "skin": "", "base": "" } }, "global": { "trail": "", "frame": "", "map_theme": "", "flair": "", "title": "" } }`.
   - `equip_cosmetic(item_id, slot, target_cat)` validates ownership (or empty string to unequip) and persists atomically.
   - Render hats, collars, scarves, skins, and pedestals as crisp procedural vector overlays on top of the existing 10-frame cat sprite sheets in `actor_draw.gd` via `presentation/cosmetic_overlay.gd`.
   - Shop modal gains **Equip / Equipped / Unequip** controls and a live animated preview canvas.
3. **Daily Play Reward with Streak ("Super Points" = Golden Bones)** (`sim/daily_rewards.gd`, `content/daily_rewards.json`, `presentation/daily_rewards_modal.gd`)
   - 7-day cycle Golden Bone payouts: `[1, 1, 2, 1, 2, 2, 5]` (14 Golden Bones per week; first 25-bone mythic skin in ~2 weeks).
   - Eligibility: earned after completing **5 rounds** in any match today OR completing the **Daily Challenge** today (not just opening the app).
   - **28-day milestone**: every 28 cumulative daily claims grants a milestone cosmetic (`hat_crown_milestone`, `flair_solar_purr`, etc.) or +10 Golden Bones if already owned.
   - **Streak Freeze**: 1 streak freeze earned every 7 consecutive days (capped at 2 banked). Missing 1 day consumes a freeze and preserves the streak; missing beyond available freezes resets `streak` to 0 while keeping all earned Golden Bones.
   - **Anti-tamper UTC day boundary**: Presentation passes current UTC unix timestamp into `SimDailyRewards`. Store `last_claim_day` (integer UTC day index `floor(utc_ts / 86400)`), `streak`, `freezes`, `total_claims`, `latest_seen_utc`, `rounds_played_today`, `progress_day`.
   - If `utc_ts < latest_seen_utc - 60`, refuse claim (`reason: "clock_rollback"`). Never grant missed-day backlog.
   - Claim + Golden Bones credit + profile save execute atomically with in-memory rollback if `save_profile()` fails.
   - Daily Rewards modal is accessible from both `title_menu.gd` and `main.gd`, and also surfaces the **Daily Challenge** (map, modifier, reward, Launch & Claim buttons).
4. **Wave Preview Immunity/Counter Warnings** (`presentation/main.gd`)
   - Upgrade `_update_wave_strip()` to inspect upcoming round coats (Iron, Soot, Ink, Frost, Shadow) and display concise localized counter warnings (e.g. `"Iron incoming: Claw won't work"`, `"Soot incoming: Blast won't work"`, `"Ink incoming: Magic won't work"`, `"Shadow incoming: bring Reveal"`).
5. **Sell Refund Preview & Post-Round Kibble Breakdown** (`presentation/main.gd`, `sim/match.gd`, `sim/economy.gd`)
   - Show exact Kibble refund on the Sell button (`Sell (+N Kibble)`, using `economy.get_sell_refund(total_spent)`).
   - Track per-round Kibble sources in `SimMatch` (`pops`, `round_bonus`, `no_leak_bonus`, `interest`, `bounty`, `income_cats`) and display a compact post-round Kibble breakdown toast.
6. **Wire All 8 Tricks into Loadout** (`presentation/loadout_modal.gd`)
   - Dynamically read all 8 tricks from `content/tricks.json`, gated by ownership in `owned_shop_ids` and account `min_level`.
7. **Fix Dangling Character Unlocks & Enforce Map Unlocks** (`content/levels.json`, `sim/save_manager.gd`, `presentation/map_select_modal.gd`)
   - Add playable cat `honey` in Phase 4 (and wire `marlow` / `bub` unlocks cleanly in `content/levels.json`); remove dangling non-existent hero references (`obsidian`, `velvet`) from `levels.json` so every unlock resolves to real content.
   - Enforce `unlocked_maps` in `map_select_modal.gd` while **always keeping already-cleared maps unlocked** (any map with at least one earned medal or star remains playable).
8. **5x Speed Option & Combat Feel VFX** (`presentation/main.gd`, `presentation/vfx.gd`, `presentation/actor_draw.gd`)
   - Speed cycle: `1x -> 2x -> 3x -> 5x -> 1x`.
   - Hit flash on enemies with per-unit cooldown (0.12s) so rapid fire doesn't strobe.
   - Squash-and-stretch spring animation on cat placement and upgrade.
   - Kibble coins flying from pops/bonuses to the HUD Kibble counter, merged/batched during heavy waves (cap active flight icons to 24).
   - Respect `settings.screen_shake` (`off`/`low`/`normal`) and `settings.vfx_reduced`.

### Files Touched (Phase 1)
- `sim/save_manager.gd`, `sim/daily_rewards.gd` (new), `sim/economy.gd`, `sim/match.gd`
- `content/daily_rewards.json` (new), `content/levels.json`, `content/locales/en.json`, `content/locales/uk.json`
- `presentation/cosmetic_overlay.gd` (new), `presentation/daily_rewards_modal.gd` (new), `presentation/shop_modal.gd`, `presentation/loadout_modal.gd`, `presentation/map_select_modal.gd`, `presentation/title_menu.gd`, `presentation/actor_draw.gd`, `presentation/vfx.gd`, `presentation/main.gd`

### Acceptance Criteria & Tests (Phase 1)
- `tools/test_daily_rewards.gd`: 7-day cycle payouts, 5-round & daily-challenge eligibility, clock rollback refusal, no backlog grant, streak freeze consumption & reset keeping Golden Bones, 28-day milestone, atomic rollback on save failure.
- `tools/test_save_manager.gd`: backup `.bak` recovery on primary corruption/tamper, nested schema migration, cosmetic equip/unequip persistence, map unlock enforcement preserving cleared maps.

---

## Phase 2 — Retention: Sprint Mode, 3-Star Maps, Economy Depth & Royal Boutique

### Goals & Design Numbers
1. **Sprint Mode (15–20 Rounds)** (`sim/constants.gd`, `sim/economy.gd`, `sim/match.gd`, `content/rounds/sprint.json`)
   - New `GameMode.SPRINT` (18 rounds, fast pacing for daily play, 750 starting Kibble, 1.0x prices, accelerated threat curve with a mini-boss on Round 12 and a Burrow Rat boss on Round 18).
   - Counts toward Daily Play progress and grants Fishcoin (35 first clear / 12 repeat) + 1 Golden Bone on first clear per map.
2. **3-Star Map Rating System** (`sim/stars.gd` [new], `sim/save_manager.gd`, `presentation/map_select_modal.gd`, `presentation/main.gd`)
   - Every map tracks 0–3 stars alongside existing medals (medals are untouched):
     - **Star 1**: Win the match.
     - **Star 2**: Finish with **>= 80%** of starting lives remaining.
     - **Star 3**: Complete the map-specific objective (e.g. `no_sell`, `max_cats:6`, `no_tricks`, `budget_under:8500`, `no_leak_streak:5`), read from map JSON `star_objective` with deterministic fallback by ward.
   - **Fishcoin for newly earned stars**: +25 Fishcoin per newly earned star (awarded once per star per map).
3. **In-Match Economy Bonuses & Defeat Consolation** (`sim/economy.gd`, `sim/match.gd`, `sim/save_manager.gd`)
   - **No-Leak Round Bonus**: `+ (10 + round_num)` Kibble when a round finishes with 0 lives lost (disabled in Bare Paw? Keeps standard rules fair; enabled in standard/Sprint, 0 in Bare Paw to preserve strict Bare Paw balance).
   - **Boss Bounty**: Bonus Kibble when a Rat boss is popped (`burrow: +60`, `bristle: +90`, `monarch: +150`, `dusk: +180`, `matriarch: +300`), tied to actual pop/kill.
   - **Optional Capped Interest**: 3% of unspent Kibble at round end, capped at `+75` Kibble/round (disabled in Bare Paw; toggleable or enabled via standard match ruleset).
   - **Rare Golden Courier Mouse**: Spawns deterministically on select rounds (e.g. every 9th round starting R9, seeded by match seed), moves briskly, deals 0 life loss if it escapes, and awards a Kibble burst (`+80 + 4 * round`) when popped.
   - **Consolation Fishcoin on Defeat**: Reaching at least Round 10 (or 50% of Sprint) on defeat grants `10 + floor(round / 5) * 3` Fishcoin (capped at 40) so failed runs still feel rewarding.
4. **Royal Boutique Luxury Shop** (`content/prestige_shop.json`, `presentation/shop_modal.gd`, `presentation/cosmetic_overlay.gd`, `presentation/world_draw.gd`, `presentation/vfx.gd`)
   - Extend `content/prestige_shop.json` (Golden Bones currency, direct purchase only, zero loot boxes) into the **Royal Boutique** with categories:
     - **Hats** (8–12 Golden Bones): Crown of Yarn (10), Captain's Tricorne (8), Royal Feathered Beret (12), Astral Wizard Hat (10).
     - **Mythic Skins** (25–40 Golden Bones): existing 4 + new skins (e.g., `sable_velvet_phantom` 30, `goldie_imperial_banker` 30, `bub_alchemist_monarch` 35).
     - **Map Themes** (40–50 Golden Bones): `theme_winter_rooftops` (40), `theme_night_lanterns` (45), `theme_royal_garden` (50) — visibly tint/overlay ground, lighting, and ambient particles in `world_draw.gd`.
     - **Bases / Pedestals** (12–18 Golden Bones): `base_velvet_cushion` (12), `base_marble_plinth` (15), `base_golden_lotus` (18).
     - **Projectile Trails** (15 Golden Bones), **UI Frames** (20 Golden Bones), **Victory Animations / Flairs** (10–15 Golden Bones).
   - Animated preview + Equip/Unequip in `shop_modal.gd`.

### Files Touched (Phase 2)
- `sim/constants.gd`, `sim/economy.gd`, `sim/stars.gd` (new), `sim/match.gd`, `sim/save_manager.gd`
- `content/rounds/sprint.json` (new), `content/prestige_shop.json`, `content/shop.json`, `content/mice.json`, `content/locales/en.json`, `content/locales/uk.json`
- `presentation/shop_modal.gd`, `presentation/cosmetic_overlay.gd`, `presentation/world_draw.gd`, `presentation/map_select_modal.gd`, `presentation/main.gd`

### Acceptance Criteria & Tests (Phase 2)
- `tools/test_phase2_retention.gd`: Sprint mode 18-round ruleset & completion, 3-star evaluation & first-time Fishcoin payouts, no-leak bonus, capped interest, boss bounty, Golden Courier mouse 0-life-loss & Kibble pop, defeat consolation Fishcoin, Royal Boutique purchase/equip/theme lookup.

---

## Phase 3 — Combat Depth: Synergies, Duo Feats, Boss Phases & Ward Chapters

### Goals & Design Numbers
1. **Elemental & Role Synergies** (`content/synergies.json` [new], `sim/synergies.gd` [new], `sim/match.gd`, `presentation/world_draw.gd`)
   - Data-driven synergy definitions in `content/synergies.json`:
     - **Thermal Shatter**: Blast hitting a `FREEZE` or `CHILL` target deals +45% bonus damage and shatters frost into a 48px AoE burst.
     - **Voltaic Corrosion**: Magic/Spark hitting an Acid/Corroded target chains to up to 3 nearby enemies within 85px for 40% damage.
     - **Marked Ambush**: Claw/Bite hitting a `MARK` or `HEX` target deals +35% bonus damage.
     - **Steam Scald**: Burn/Fire hitting a `CHILL` target deals +30% bonus damage and refreshes slow.
   - **Adjacency / Placement Neighbor Highlights**: When placing a cat, `world_draw.gd` draws glowing dashed synergy links to existing cats within 140px that form a synergy pair (e.g. Frost + Blast, Acid + Magic, Mark + Claw).
2. **Duo Feat Cards** (`sim/feats.gd`, `content/synergies.json`)
   - Deterministic between-round Duo Feat offers when two complementary cats are both on the board (seeded via `matchSeed + catInstanceId + featRank + pathBits + duoHash`, preserving reload determinism).
   - Examples: *Frostfire Pact* (Pudding + Biscuit), *Venom Spark* (Bub + Nim), *Guild Ambush* (Sable + Pip), *Harbor Cannonade* (Marlow + Nibs).
3. **Mini-Boss & Telegraphed Boss Phases** (`sim/unit.gd`, `sim/match.gd`, `content/rats.json`, `presentation/main.gd`, `presentation/vfx.gd`)
   - **Mini-boss** (`ironback_captain`) appears around Rounds 15–20 in campaign/Alley and Round 12 in Sprint.
   - **2–3 Telegraphed Boss Phases** for `burrow`, `monarch`, and `matriarch`:
     - At **66% HP** and **33% HP** thresholds, the boss enters a brief 1.2s telegraphed phase transition (visual pulse + banner callout + audio cue), gains a temporary armor/speed shift, and summons thematic adds (e.g. Iron/Moss mice for Burrow, Soot/Ink + Bristle escort for Monarch, Porcelain/Prism guards for Matriarch).
     - **Matriarch control immunity** (`sim/status.gd`) is strictly preserved across all phases.
   - **Boss Entrance Banner & Persistent Boss Health Bar**: Shown at top of HUD while any boss/mini-boss is alive, displaying boss name, HP bar, phase pips (66% / 33%), and active phase callout.
4. **30 Maps Grouped into Ward Chapters & Structured Wave Sets** (`presentation/map_select_modal.gd`, `content/rounds/ward_waves.json` [new], `sim/match.gd`)
   - Group all maps by their `ward` field into numbered Chapters (Chapter 1: Sunlit Alleys, Chapter 2: Market Quarter, Chapter 3: Harbor Docks, Chapter 4: Rooftop Spires, Chapter 5: Shadow Sewers, etc.), each culminating in a marked Boss Map.
   - Per-ward / per-map wave sets in `content/rounds/ward_waves.json` introduce each new enemy coat solo on an introduction wave before mixing it into combined waves, alternating high-pressure waves with breather/rest waves.

### Files Touched (Phase 3)
- `content/synergies.json` (new), `content/rounds/ward_waves.json` (new), `content/rats.json`, `content/locales/en.json`, `content/locales/uk.json`
- `sim/synergies.gd` (new), `sim/feats.gd`, `sim/unit.gd`, `sim/match.gd`
- `presentation/world_draw.gd`, `presentation/map_select_modal.gd`, `presentation/vfx.gd`, `presentation/main.gd`

### Acceptance Criteria & Tests (Phase 3)
- `tools/test_phase3_combat.gd`: Thermal Shatter & Voltaic Corrosion synergy triggers, deterministic Duo Feat generation & reload stability, Burrow/Monarch/Matriarch 66%/33% phase transitions & add spawns, Matriarch control immunity preserved, mini-boss stats, ward chapter grouping & wave intro/rest pacing.

---

## Phase 4 — New Content: Maps, Enemies, Honey Cat, Seasonal Sets & Ambient Polish

### Goals & Design Numbers
1. **3 New Maps** (`content/maps/`)
   - `winter_rooftops.json` (Frost/Rooftop ward, snow-dusted slate eaves, wind-chill ambiance, passes all Ward Atlas geometry & clearance gates).
   - `harbor_docks_tide.json` (Harbor ward, dynamic tidal water zones using existing water/tide mechanics, 100% tide lift refund).
   - `sewer_sluiceways.json` (Sewer ward, alternating multi-path lanes using existing `paths` / `path_schedule` multi-path scheduling).
   - All 3 maps satisfy `balance_runner.py` travel-floor, land-witness, pad-clearance, hint, and lesson gates.
2. **3 New Tactical Enemies** (`content/mice.json`, `sim/unit.gd`, `sim/match.gd`, `presentation/actor_draw.gd`)
   - `healer`: Periodically restores HP to nearby mice/rats within 75px (every 2.5s, capped so it never heals Matriarch above max HP; visual green mend ring).
   - `banner`: Grants a +25% speed aura to nearby mice within 80px (visual fluttering pennant & aura ring).
   - `shield`: Projects a directional rear-guard barrier that reduces damage taken by mice immediately behind it (within 55px behind on path) by 40% until the shield mouse is popped.
3. **New Data-Driven Cat: Honey (Yarn Weaver)** (`content/cats/honey.json` [new], `content/cats/index.json`, `content/levels.json`, `sim/save_manager.gd`)
   - Resolves the existing Level 8 `honey` unlock in `content/levels.json`.
   - Role: Support/Control Alley-Den cat that throws sticky honey-yarn bolas applying group Chill/Slow zones and amplifying synergies.
   - Full 3-path upgrade tree (5 tiers per path, respecting Crosspath law), localized strings, and procedural storybook sprite sheet/fallback.
4. **Seasonal Cosmetic Sets & Ambient/End-State Polish** (`content/prestige_shop.json`, `presentation/world_draw.gd`, `presentation/actor_draw.gd`, `presentation/vfx.gd`)
   - Seasonal sets in Royal Boutique (Winter Solstice, Lantern Festival, Royal Bloom).
   - Ambient lantern glow halos & flickering warm fireflies, animated water ripples/sparkles on water maps, and snow/petal particles for map themes (respecting `vfx_reduced`).
   - Victory celebration bounce/purr animation and defeat droop/sigh animation for cats on the board at match end.

### Files Touched (Phase 4)
- `content/maps/winter_rooftops.json`, `content/maps/harbor_docks_tide.json`, `content/maps/sewer_sluiceways.json`
- `content/cats/honey.json`, `content/cats/index.json`, `content/mice.json`, `content/prestige_shop.json`, `content/locales/en.json`, `content/locales/uk.json`
- `sim/unit.gd`, `sim/match.gd`, `sim/save_manager.gd`
- `presentation/world_draw.gd`, `presentation/actor_draw.gd`, `presentation/vfx.gd`, `presentation/main.gd`

### Acceptance Criteria & Tests (Phase 4)
- `tools/test_phase4_content.gd`: Healer/Banner/Shield enemy behaviors in deterministic sim, Honey cat placement/upgrades/slow-zone behavior, 3 new maps load & path-simulate cleanly, seasonal cosmetic equip, ambient/victory animation state hooks.
- Full `npm test`, `npm run test:sunny`, `npm run test:expansion`, and new `npm run test:all` (running Python + all headless GDScript suites + boot/parse check) pass with 0 errors.

---

## Documentation & Verification Checklist

- [x] `docs/IMPROVEMENT_PLAN.md` committed
- [x] Phase 1 implemented + tests passing + committed
- [x] Phase 2 implemented + tests passing + committed
- [x] Phase 3 implemented + tests passing + committed
- [x] Phase 4 implemented + tests passing + committed
- [x] `package.json` updated with `test:godot` and `test:all` scripts
- [x] `AGENTS.md` (where rules/roster/tests changed), `SPEC/06_ECONOMY_AND_PROGRESSION.md`, `SPEC/08_SHOP_TRICKS_AND_COSMETICS.md`, `SPEC/09_MAPS_AND_ROUNDS.md` updated
- [x] Full test suite + Godot headless parse/boot check passing
- [ ] Single PR opened into `feat/improve_gameplay`

---

## Round 2 — Art, Balance, Release & Engagement

- [x] **Art:** Painterly Honey cat portrait (`presentation/art/cats/honey.png`, 168×245) and 10-frame animated sprite sheet (`honey_sheet.png`, 1280×128), plus 22 raster cosmetic overlays (hats, collars, pedestals, mythic/hero skin crests) and 4 tactical mouse role badges (`healer`, `banner`, `shield`, `golden_courier`) wired into `cosmetic_overlay.gd` and `actor_draw.gd` with code-drawn fallbacks preserved and Godot `.import` files committed.
- [x] **Balance:** Tuned saved Kibble interest cap (`75 -> 60`), no-leak bonus (`10+r -> 8+r`), boss bounties (`ironback_captain 45 -> 50`, `burrow 60 -> 75`), Honey cost/cooldown (`380/1.15s -> 420/1.20s`), synergy ratios (`thermal_shatter 45% -> 35%`, `voltaic_corrosion 40% -> 35%`, `marked_ambush 35% -> 30%`), Banner mouse aura (`+25% -> +20%`), and top map themes (`45/50 -> 44/48` Golden Bones). Added Gates 15–18 to `tools/balance_runner.py` and documented numbers in `SPEC/06` & `SPEC/08`.
- [x] **Release:** Added `export_presets.cfg` (Windows Desktop & Linux) and `.github/workflows/ci.yml` (headless import + `npm run test:all` on PR/push, Windows release export + artifact upload on tags/manual dispatch).
- [x] **Engagement:** Implemented deterministic Achievements (`sim/achievements.gd`, `content/achievements.json`, 20 achievements, toast notifications, `presentation/achievements_modal.gd`), deterministic ISO-week Weekly Challenge (`sim/weekly_challenge.gd`, `presentation/weekly_challenge_modal.gd`, Golden Bones + Fishcoin reward, anti-clock-cheat), and a 5-step skippable/replayable first-time Tutorial (`sim/tutorial.gd`, `presentation/tutorial_overlay.gd`, Settings replay button), with EN/UK localization parity.
- [x] **Tests & Docs:** Added `tools/test_assets.gd` and `tools/test_engagement.gd` to `tools/run_all_tests.js` (11/11 suites passing), created `README.md` with CI badge & export guide, and updated `SPEC/`.


---

## Round 3: Audio, Accessibility, Big-Wave Performance, Save Transfer & Endless Mode

- [x] **Audio:** Generated 5 original loopable storybook Ogg Vorbis tracks (`tools/generate_music.py` → `presentation/audio/music/*.ogg`) for menu, market, rooftops/harbor, night/sewers, and boss siege; added dual-deck crossfading (`presentation/music_player.gd`), richer SFX variants (Honey, Marlow, boss phase, achievement, daily reward, UI clicks, victory/defeat, pop/attack variant pools with pitch variation), 10-voice polyphony limiting with priority stealing, and persisted Master/Music/SFX sliders & mute toggles with legacy `audio_volume` migration.
- [x] **Accessibility:** Added `presentation/accessibility.gd` with Deuteranopia/Protanopia/Tritanopia coat palettes, non-color immunity patterns drawn on mice, 80–150% UI scaling (migrated from `text_scale`), InputMap hotkey rebinding for 12 match actions with conflict swapping, high-contrast path outline (`world_draw.gd`), and Reduce Flashing tied to `vfx_reduced` and hit flashes (`actor_draw.gd`), all persisted in `SimSaveManager`.
- [x] **Big-Wave Performance:** Profiled a 550-mouse / 16-cat / 90-tick headless stress benchmark before optimization (`avg = 4.025 ms`, `max = 12.754 ms`), then added a deterministic 2D spatial hash grid (`sim/spatial_grid.gd`), projectile object pooling (`sim/projectile.gd`, `sim/match.gd`), fast status/tactical caching (`sim/status.gd`), and VFX/floating-text pooling + merging/capping (`presentation/vfx.gd`) — bringing the benchmark to `avg = 2.684 ms` (-33.3%), `max = 4.558 ms` (-64.3%) with bit-for-bit identical determinism. Added `tools/test_perf_gate.gd`.
- [x] **Save Export / Import:** Added `sim/save_transfer.gd` and Settings UI dialogs for exporting profiles and importing with SHA-256 checksum validation, schema migration, two-step confirmation, and backup preservation (never overwriting on invalid input).
- [x] **Endless Mode & Leaderboard:** Added `content/rounds/endless.json` and `sim/endless.gd` for deterministic post-victory endless scaling, extended `SimLeaderboardManager` and `LeaderboardModal` with per-map Endless Records tabs, capped milestone Fishcoin rewards (0 Golden Bones), added Balance Gate 19 in `tools/balance_runner.py`, and added `tools/test_endless.gd`.
- [x] **Tests & Docs:** Registered 3 new headless GDScript suites (`test_round3_settings_save.gd`, `test_perf_gate.gd`, `test_endless.gd`) in `tools/run_all_tests.js` (14/14 suites passing), updated EN/UK locales, `README.md`, `SPEC/06`, `SPEC/10`, and `docs/IMPROVEMENT_PLAN.md`.

## Round 4: Campaign, Roster, Replays, Stats, Russian Locale & Android

- [x] **Story Campaign:** Added 5-chapter storybook narrative in `content/story/chapters.json` (15 scenes: pre-chapter, pre-boss, post-chapter), `sim/story_campaign.gd` with `story_progress` save migration and chapter unlocks, `presentation/dialogue_overlay.gd` (typewriter, portraits, skip, fast-forward), `presentation/story_modal.gd` archive/replay screen, and `tools/test_story_campaign.gd`.
- [x] **New Cats & Hero:** Added **Cinder** (`content/cats/cinder.json`, Hunt / Blast), **Vesper** (`content/cats/vesper.json`, Myth / Void), and hero **Captain Clover** (`content/heroes/clover.json`, Acid / Lantern Scout with *Briar Tonic* & *Clover Volley*), custom `168x245` portraits and `1280x128` 10-frame animated sprite sheets with transparent backgrounds and code-drawn fallbacks, Balance Gate 20 in `tools/balance_runner.py`, and `tools/test_round4_roster.gd`.
- [x] **Deterministic Replays:** Upgraded `sim/replay.gd` to v3, added `sim/replay_manager.gd` (SHA-256 state hashing, `user://replays/` storage with 20-recent + favorite-safe pruning, deterministic seek/playback), `presentation/replay_viewer.gd` (`0.5x–4x`, pause, scrub slider, favorite toggle), Results & Leaderboard "Watch Replay" hooks, and `tools/test_replays.gd` verifying bit-for-bit identical hashes across 3 seeds & 3 maps.
- [x] **Lifetime Stats Screen:** Added `sim/stats_tracker.gd` with save migration for `lifetime_stats` (matches, wins by difficulty, mice popped by type, damage by cat, favorite cat, best endless round, total Kibble earned, play streak), `presentation/stats_modal.gd` with custom `Control` bar charts, and `tools/test_stats.gd`.
- [x] **Russian Locale & 3-Locale Parity:** Added `content/locales/ru.json` with 100% key and placeholder parity across EN / UK / RU (290 flattened keys including all story dialogues), registered RU in `presentation/localization.gd` and `presentation/settings_modal.gd`, updated `tools/balance_runner.py`, and added `tools/test_locale_parity.gd`.
- [x] **Android Export & Touch Support:** Added `presentation/touch_input.gd` (tap, long-press, pinch-zoom, clamped pan, enlarged hit targets), arm64 landscape Android export preset in `export_presets.cfg`, `export-android` debug APK job in `.github/workflows/ci.yml` with ephemeral CI debug keystore, and `tools/test_touch_input.gd`.
- [x] **Tests & Docs:** Registered 6 new headless GDScript suites in `tools/run_all_tests.js` (20/20 suites passing) and updated `README.md`, `SPEC/README.md`, and `docs/IMPROVEMENT_PLAN.md`.

---

## Round 5: Gamepad, Local Co-op, Seasonal Events, Boss Rush, Daily Quests & Custom Map Sharing

- [x] **Gamepad Support:** Added `presentation/gamepad_input.gd` with Xbox & PlayStation layouts, auto-detection, dynamic keyboard/gamepad button prompt badges, grid-snapping virtual placement cursor, radial cat selector, full modal focus navigation (`setup_modal_focus`), and gamepad button rebinding persisted in `SimSaveManager` & `SettingsModal`, verified by `tools/test_gamepad.gd`.
- [x] **Local 2-Player Co-op:** Added `sim/coop.gd` implementing shared-screen 2-player co-op with Split Kibble (deterministic 50/50 income split with alternating remainder bit + `transfer_kibble`) and Shared Purse modes, colored ownership (P1 Teal, P2 Orange), Map Select 2P entry, 3 Co-op achievements (`coop_first_win`, `coop_kibble_share`, `coop_dual_defense`), dedicated Co-op leaderboard tab, and deterministic 2P replay hash reproduction verified by `tools/test_coop.gd`.
- [x] **Seasonal Event System:** Added data-driven `content/events/new_year_lantern_festival.json` & `sim/seasonal_events.gd` (Dec 20 – Jan 10 year-wrap window, non-currency Lantern Token reward track, Settings preview override, clock-rollback anti-cheat), `presentation/event_modal.gd`, snowy lantern/garland map overlay, stat-neutral festive mouse hats, and 2 original festive cosmetic PNGs (`hat_festive_santa_cap.png`, `collar_winter_lantern_scarf.png`), verified by `tools/test_seasonal_events.gd`.
- [x] **Boss Rush Mode:** Added `content/rounds/boss_rush.json`, `sim/boss_rush.gd`, and `GameMode.BOSS_RUSH = 8` fighting all 6 bosses back-to-back with scaled stage Kibble, 300-tick build phases, sim-tick split timing & scoring, capped Fishcoin + once-per-map first-clear Golden Bones, Boss Rush leaderboard tab, balance gate in `tools/balance_runner.py`, and `tools/test_boss_rush.gd`.
- [x] **Daily Quests:** Added `content/daily_quests.json`, `sim/daily_quests.gd`, and `presentation/daily_quests_modal.gd` with deterministic UTC-date seeding (3 quests/day), 1 reroll/day, match-event progress tracking, Fishcoin rewards, +1 Golden Bone for 3/3 completion, save migration, combined Golden Bones pacing balance gate in `tools/balance_runner.py`, and `tools/test_daily_quests.gd`.
- [x] **Custom Map Sharing:** Added `sim/custom_map_io.gd` (`.clowdermap` versioned JSON + SHA-256 checksum & `CLOWDERMAP1:` base64-deflate share codes with strict bounds, connectivity, placement, and size validation), editor export helpers in `presentation/map_constructor_modal.gd`, `presentation/custom_maps_modal.gd` browser with leaderboard support, and `tools/test_custom_map_sharing.gd`.
- [x] **Tests & Docs:** Registered 6 new headless GDScript suites in `tools/run_all_tests.js` (26/26 suites passing), kept 3-locale parity (EN/UK/RU, 327 keys), and updated `README.md`, `SPEC/README.md`, and `docs/IMPROVEMENT_PLAN.md`.


---

## Round 6: 2027 trends

- [x] **Expeditions (Roguelite Deckbuilder):** Added `content/expedition/cards.json` (23 cat/spell/building cards), `content/expedition/relics.json` (20 relics with dominance ceiling), `content/expedition/events.json` (6 alley events), `sim/expedition.gd` (deterministic 3-act / 15-row branching map, wave hand draw/energy/Kibble, building auras, shop/campfire/event resolution, mid-run save/resume, capped meta-unlock progression, and 40-seed multi-strategy balance simulator), `presentation/expedition_modal.gd`, and `tools/test_expedition.gd`.
- [x] **Cat Yard Hub (Cozy Base Building):** Added `content/cat_yard.json`, `sim/cat_yard.gd`, and `presentation/cat_yard_modal.gd` with 6×4 decoratable yard, 7 stat-neutral buildings (Fishcoin & Golden Bones), wandering unlocked cats, 12h / 180 Fishcoin offline production cap, backward-clock anti-cheat, balance gate in `tools/balance_runner.py`, and `tools/test_cat_yard.gd`.
- [x] **Commander Mode (Action TD):** Added `sim/commander.gd`, `presentation/commander_hud.gd` (WASD, gamepad left stick, Android touch stick), replay command logging & state-hash verification in `sim/match.gd` and `sim/replay_manager.gd`, 3-second idle Hero AI takeover, <=1.25× AI DPS balance gate, and `tools/test_commander.gd`.
- [x] **Daily Seeded Run:** Added `sim/daily_seeded_run.gd` and `presentation/daily_seeded_run_modal.gd` with shared UTC-day seed (map, modifiers, fixed 5-cat pool), one scored attempt per day + unlimited practice, backward-date anti-cheat, streak & local history calendar, Wordle-style emoji grid share text copied to clipboard, and `tools/test_daily_seeded_run.gd`.
- [x] **Steam Deck & QoL:** Added `presentation/deck_layout.gd` (1280×800 & 16:10 auto-detection/override, 1.25× readable font scale, Steam Input prompts, 30/60 FPS cap & battery saver), pause on window focus loss in `presentation/main.gd`, `sim/match_qol.gd` (deterministic build-phase Undo with 100% refund, Upgrade Queue, per-cat Auto-Upgrade priority with full replay determinism), `presentation/photo_mode.gd` (pause, free camera pan/zoom, 5 filters, PNG screenshot to `user://screenshots/`), and `tools/test_qol_deck.gd`.
- [x] **Art, Localization, Tests & Docs:** Generated 14 transparent-background storybook PNGs in `presentation/art/round6/` via `tools/generate_round6_art.py`, maintained 100% 3-locale parity (EN/UK/RU), registered all 5 new headless suites in `tools/run_all_tests.js` (31/31 suites), added Round 6 balance gates to `tools/balance_runner.py`, and updated `README.md`, `SPEC/06_ECONOMY_AND_PROGRESSION.md`, `SPEC/README.md`, and `docs/IMPROVEMENT_PLAN.md`.
- [x] Round 6 Art Repaint:** The 14 Round 6 PNGs in `presentation/art/round6/` (3 expedition card frames 128x176, 4 relic icons 64x64, 7 Cat Yard buildings 96x96) were repainted as warm painterly storybook art matching the cat portraits, with clean transparent backgrounds. `tools/generate_round6_art.py` now only writes flat placeholder fallbacks for missing files and never overwrites the painted art unless `--force` is passed. `tools/test_assets.gd` checks that all 14 load with alpha, clear corners, the expected size, and painted detail.
- [x] **Round 6 Art Wiring:** Painted the 16 missing expedition relic icons (`presentation/art/round6/relic_<id>.png`, 64×64, transparent), so all 20 relics have storybook art. Added `presentation/round6_art.gd` (cached texture registry for card frames, relics, yard buildings, and card art, with code-drawn fallbacks), `presentation/expedition_card_view.gd` and `presentation/expedition_relic_view.gd` (focusable, hover/focus scale-up, gamepad and touch). The Expedition screen now shows framed hand/deck/shop/reward cards, a relic icon bar with tooltips, and relic reward choices with icons. The Cat Yard now shows a visual 6×4 board (`presentation/cat_yard_board.gd`) with painted buildings sorted by row, a valid/invalid placement ghost, level badges, an inspect panel with upgrade/remove, and the offline pile indicator. Existing sim logic and save format are unchanged. Added `tools/test_round6_art_ui.gd` (32/32 suites) and localized the new strings in EN/UK/RU.
- [x] **Expedition & Cat Yard Polish:** Real data-driven card descriptions for all 23 expedition cards in EN/UK/RU (no template text), a visual branching route map with painted node icons, paths, current/visited/available/locked states, tooltips, valid-only travel and scroll-to-current, painted art for every expedition building card and yard building (`bld_scratching_post`, `bld_milk_bowl`, `bld_watchtower`), and cost badges with energy/kibble icons plus plain numbers and tooltips. Expedition spell cards now apply their real effects through `SimMatch.apply_expedition_spell` (replayable as `expedition_spell`), and the fight view draws the alley on a `Node2D` so the scaled map, props and cats line up. Added `tools/test_expedition_polish.gd`, the rendered playtest `tools/playtest_expedition.gd` (`npm run playtest`) and its headless variant in `test:all`.

- [x] **Expedition Building Aura Fix:** Aura buildings in Expedition fights did nothing because `SimExpedition.get_building_auras_at()` was never called. Played buildings are now mirrored into the fight sim (`SimMatch.place_expedition_building`, replay action `expedition_building`), and cats inside the radius get the Scratching Post attack speed, Watchtower damage and Lantern Post range bonuses. Same-type auras don't stack (the strongest applies), different types stack. Cats under an aura show a colored ring, hovering or tapping a building shows its radius, and tapping a cat lists its bonuses (EN/UK/RU). Added `tools/test_expedition_auras.gd` (35/35 suites) and an aura screenshot in `npm run playtest`. Documented in `SPEC/02_COMBAT_AND_SIMULATION.md`.
