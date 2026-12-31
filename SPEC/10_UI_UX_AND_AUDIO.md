# SPEC 10: UI, HUD, Audio & Accessibility

## 1. Screen Architecture

The UI is built as modular Godot Control hierarchies adhering to a unified wood-and-brass theme (`WoodTheme` in `presentation/wood_theme.gd`, applied via `_apply_wood_theme()`):

- **Title Screen (`presentation/title_menu.gd`)**: Illustrated alley backdrop using the Stage 2 prop set (`stoop`, `awning`, `lantern`, `hanging_wash`, `crate_stack`, `mouse_hole`, `fish_basket`), profile card (Account Level, XP bar, Fishcoin, Golden Bones), and wood buttons for *Play*, *Almanac*, *Insights*, *Alley Shop*, *Collector's Vault*, *Leaderboards*, *Co-op*, and *Settings*.
- **Map Selection Screen (`presentation/map_select_modal.gd`)**: Map card grid displaying map name, difficulty band, and medal pips for Sunny, Alley, Night, Last Whisker, and Bare Paw (filled pip when earned in `save_mgr.data["medals"]`, empty pip when unearned), plus mode selection before starting a match.
- **Match Loadout Screen (`presentation/loadout_modal.gd`)**: Pre-match loadout configuration: hero portraits, equipped trick slots (1–3), and an Insights summary. In Bare Paw mode, Insights and Tricks are visibly struck through and disabled from mode/sim rules.
- **Match Viewport & HUD (`presentation/main.tscn`, `presentation/main.gd`)**: Tiled grass and cobble alley (`WorldDraw`), wordless entrance (`mouse_hole`) and exit (`fish_basket`), placement decals (teal when legal, terracotta when blocked), streamlined TopBar, WaveStrip, BottomDock, and Inspector sidebar.
- **Pause Sheet (`presentation/pause_modal.gd`)**: Opened via `Esc` or Pause/Den. Freezes the 30 Hz sim tick (`match_paused = true`) and provides *Resume*, *Settings*, *Return to Title*, Den shortcuts (*Almanac*, *Insights*, *Alley Shop*, *Collector's Vault*, *Leaderboards*, *Co-op*), and the match keybind summary.
- **Results Screen**: Performance metrics: win/loss, remaining lives, leaks count, peak kibble, feats taken, Account XP gained, and Fishcoin awarded. The unlock line renders only when the save has queued unlocks (or Testing Lab / Alley Crawl status).
- **Shop & Collector's Vault (`presentation/shop_modal.gd`)**: Tabbed views for *Looks & Tricks* (Fishcoin) and *Collector's Vault* (Golden Bones), with wallet display and resell buttons. Prices stay in `content/`.
- **Insights (`presentation/insights_modal.gd`)**: Passive trees rendered as wood medallions with clear highlighting for the next purchasable node in each path. Costs stay in `content/insights.json`.
- **The Almanac (`presentation/almanac_modal.gd`)**: In-game encyclopedia rendering portraits, permanent coat/cat shape notes, upgrade paths, and immunity lines directly from `content/`.
  > [!IMPORTANT]
  > The Almanac reads directly from the canonical JSON files in `content/` to guarantee stats never drift out of sync.

---

## 2. Match HUD Layout

- **Top Bar (`TopBar`)**:
  - Code-drawn Lives heart icon + number.
  - Code-drawn Kibble bowl icon + number.
  - `Round n / target` and active Mode badge.
  - Pause toggle, Speed toggles (`1×`, `2×`, `3×`), `Start` round button (`Space`), and `Den` / Pause sheet button. Map and mode selectors live on the Map Card flow rather than the match bar.
- **Incoming Wave Strip (`WaveStrip`)**:
  - Compact strip directly beneath `TopBar` (ending above `y = 80` so it never overlaps the Sunny Gutter ribbon at 100%–150% text scale) showing sprite chips + counts for the upcoming wave, with full threat details in its tooltip and localized screen-reader string.
- **Bottom Cat Dock (`BottomDock`)**:
  - Roster cells in `content/cats/index.json` order (including Marlow and Bub) plus Heroes, showing frame 0 of the cat sheet, name, and placement cost. Unaffordable cats dim their portrait while keeping the cost readable.
- **Right Sidebar (`InspectorPanel` / `RightInfoPanel`)**:
  - **Empty Inspector**: Shows map/mode header and a single prompt line (`"Choose a cat, or tap a cat on the alley."`). On a profile's first match (`settings["coach_seen"] == false`), hosts the three sequential coach beats (place Pip, send round, buy highlighted path), plus one-time crosspath and sell hints.
  - **Selected Cat**: Frame 0 portrait, name, category/damage type, compact stats, segmented target control (*First*, *Last*, *Strong*, *Close*), three upgrade path cards (name, one-line description from content, cost, tier pips, and one-line crosspath lock reason), Sell button (70% refund), and Deselect.
  - **Selected Hero**: Portrait, code-drawn level badge (`LV 1–20`), and two ability buttons with cooldowns.
- **Feat Modal (`FeatModal`)**:
  - Appears between rounds only; subtitle notes between-round timing and keyboard shortcuts `1`, `2`, `3` for picking cards, with Reroll shown only where allowed and displaying its 150 Kibble cost.

---

## 3. Audio Direction & Sound Cues

Audio (`presentation/audio.gd`) provides glance-free tactical feedback respecting `audio_volume`:

- **Pop Pitch Escalation**: Enemy pop audio pitches ascend progressively with coat tier (`rust_pop` through `porcelain_pop`).
- **Rat Stings & Entrances**:
  - `rat_enter` triggers `rat_entrance` for Burrow, Bristle, and Dusk, `monarch_fanfare` for Monarch, and `matriarch_sting` for the Rat Matriarch.
  - Rat body destruction produces a heavy crunch distinct from mouse pops.
- **Leak Warning**: Escaping units trigger the low-frequency `leak` thud, border pulse, and exit fish-basket pulse.
- **Skin Sounds**: Cosmetic skins add a quiet secondary `skin_flourish` under the base cue without altering core pitch or timing.

---

## 4. Visual Polish & Silhouette Clarity

- **Alley Environment & Props (`presentation/world_draw.gd`)**:
  - Tiled grass (`grass.png`) and tiled cobbles (`cobble.png`) with a soft grass-to-cobble transition ribbon.
  - Map-keyed storybook prop layouts (`stoop`, `awning`, `crate_stack`, `hanging_wash`, `lantern`, `puddle`, `stall`) clear of every map's path ribbon, water, perches, and obstacles, plus wordless `mouse_hole` entrance and `fish_basket` exit marks.
  - Placement preview renders a teal ground decal on legal cells and a terracotta decal on blocked cells. Selected cats show a faint range fill (`0.08` alpha) that leaves mice readable.
- **Silhouette Identity**: Every cat is distinguishable by silhouette and attack animation (yarn, claw, frost bowl, mortar, rifle, spark, net, apron, bite, brew). Code-drawn tier ornaments use a brass, yarn, and frost vocabulary at tiers 1, 3, and 5.
- **Damage Family Streaks & Material Block Marks**: Linear projectiles draw distinct unnumbered streaks per damage family (Claw, Bite, Blast, Magic, Acid, Void, True). Blocked hits draw material marks in `presentation/vfx.gd`: iron clang sparks, soot ash puffs, ink splashes, and frost crystals. Hero abilities pulse a telegraph ring from exposed cooldown timing.
- **Rat Scale**: Rats render 3×–4× a Porcelain mouse (`32px` Porcelain vs `102px–128px` Burrow/Dusk/Bristle/Monarch), with Rat Matriarch largest (`156px`).
- **UI Skin Consistency**: All match HUD panels and Den modals share `WoodTheme` (`_apply_wood_theme()`).

---

## 5. Accessibility & Comfort Settings

- **Permanent Colorblind Shape Language**: All 12 coats feature permanent physical shapes (notched ear + chew marks, flat cap, leaf hat + leaf tail, satchel, lollipop, chimney brush, knit scarf, wizard hat, bucket helmet, stone slab, crystal prism, ceramic shell) active in every match and previewed in a 12-coat strip inside Settings. Shadow mice render at 50% alpha with a code-drawn star; Plated adds a code-drawn rim.
- **Screen Shake (`screen_shake`)**: *Off*, *Low* (default), and *Full*, applied to `world_camera.offset`.
- **VFX & Flash Limiter (`vfx_reduced`)**: Shortens effect lifetimes and drops full-screen/area fills while preserving pop bursts, material block marks, and leak border pulses.
- **Dynamic Text Scaling (`text_scale`)**: 100%, 125%, and 150% scaling applied across match HUD and Den modals, wrapping within fixed panel footprints so 150% never covers the Sunny Gutter ribbon.
- **Hard Pause**: Opening the Pause sheet freezes the 30 Hz simulation tick with zero background leakage.

---

## Round 2 Engagement & Onboarding UI

- **Achievements Screen (`presentation/achievements_modal.gd`):** Accessible from the Title Menu, displaying 20 achievements with completion badges, descriptions, and Fishcoin/cosmetic rewards; unlocks trigger in-match toast banners.
- **Weekly Challenge Modal (`presentation/weekly_challenge_modal.gd`):** Computes the ISO 8601 week key in presentation and queries `SimWeeklyChallenge` for the deterministic weekly map, mode, 2 modifiers, and once-per-week Golden Bones (+3) & Fishcoin (+80) reward.
- **First-Time Tutorial Banner (`presentation/tutorial_overlay.gd`):** Non-blocking 5-step HUD banner (Place Cat → Start Wave → Upgrade → Use Trick → Sell) with Skip button, persistent progress in `SimSaveManager`, and a **Replay Tutorial** control in Settings.


---

## Round 3 Audio, Accessibility & Save Transfer

- **Music & Crossfade (`presentation/music_player.gd`, `presentation/audio/music/*.ogg`):** Five original loopable Ogg Vorbis tracks (`menu_cozy`, `ward_market`, `ward_rooftops`, `ward_night`, `boss_siege`) generated via `tools/generate_music.py` with 1.2s dual-deck crossfading across menu, ward, and boss states.
- **SFX Mixer & Voice Limiting (`presentation/audio.gd`):** Separate persisted Master, Music, and SFX volume sliders + mute toggles; variant pools with pitch jitter for high-frequency attacks/pops; `MAX_CONCURRENT_VOICES = 10` with priority preemption and crowd attenuation so big waves never clip.
- **Accessibility (`presentation/accessibility.gd`):** Deuteranopia, Protanopia, and Tritanopia high-separation palettes for all 12 coats, code-drawn non-color immunity patterns (`iron`, `soot`, `frost`, `ink`, `prism`, `marble`), 80–150% UI scaling, InputMap key rebinding (12 match hotkeys with conflict swapping and reset), high-contrast path outline (`world_draw.gd`), and Reduce Flashing tied to `vfx_reduced` and hit flashes (`actor_draw.gd`).
- **Save Export / Import (`sim/save_transfer.gd`, `presentation/settings_modal.gd`):** Exports versioned SHA-256 checksummed JSON envelopes and imports via inspect-then-confirm with automatic schema migration and backup preservation; invalid or tampered files never overwrite active data.

---

## Round 6 Art Wiring: Expedition and Cat Yard Screens

- **Art registry (`presentation/round6_art.gd`)**: Maps card type (`cat`, `spell`, `building`) to `card_frame_<type>.png` (128×176), relic ID to `relic_<id>.png` (64×64, all 20 relics), and Cat Yard building ID to `yard_<id>.png` (96×96, all 7 buildings). Textures are cached. A missing file yields a code-drawn fallback (frame, relic medallion, building, cat face, or spell orb), and `building_resolution()` reports `painted` or `fallback`. Card art: cat cards use the portrait from `presentation/art/cats/`; spell cards reuse a matching relic icon (Catnip Surge → catnip pouch, Yarn Snare → yarn spool, Tin Can → tin kettle, Bell Toll → brass bell, Sunbeam → astral lens, Pepper Puff → ember charm); building cards reuse yard art where it fits (Fish Stall → fish pond, Lantern Post → lantern tree, Catnip Planter → cushions) and otherwise use a drawn icon.
- **Expedition screen (`presentation/expedition_modal.gd`)**: Hand, deck, shop, and card rewards are `ExpeditionCardView` buttons: the frame, art in the upper window, energy and Kibble cost badges, and the name plus a short effect text in the lower panel. Owned relics appear in a top icon bar with name/description tooltips. Relic reward choices are icon buttons with names and tooltips. Cards and relics are focusable for gamepad navigation and respond to touch; hover and focus scale them up slightly (1.07× cards, 1.1× relics) and focus draws a gold outline. The bottom strip reserves its horizontal scrollbar so card bottoms are never clipped, and the Steam Deck 1280×800 profile uses full-size strip cards.
- **Cat Yard screen (`presentation/cat_yard_modal.gd`, `presentation/cat_yard_board.gd`)**: The palette lists the 7 buildings with icons, names, and costs. The board is a 6×4 grid of code-drawn warm grass and cobble tiles with a fence; buildings are painted sprites placed in their cells and drawn back-to-front by row. Each cell is a focusable transparent button. While placing, the hovered or focused empty cell shows a ghost of the selected building, tinted green when affordable and red otherwise. Clicking a placed building opens its info (icon, description, level, production) with Upgrade and Remove. Level badges sit on each building, and pending offline Fishcoin appears as a small collectible pile at the bottom-right of the board (also via the Collect button). Logic and save format are unchanged from `sim/cat_yard.gd`.
- **Tests**: `tools/test_round6_art_ui.gd` checks that all 20 relic IDs load as 64×64 textures with alpha, that every card type maps to a frame, that every yard building resolves to painted art or an explicit fallback, and smoke-tests both modals for non-null textures.

## Expedition Polish: Route Map, Card Text & Cost Badges

- **Card text (`presentation/expedition_card_text.gd`)**: Each card's lower panel shows an effect sentence generated from the real data instead of template text. Cat cards read the cat's base stats from `content/cats/<id>.json` (damage type, damage, pierce, range, arcs, freeze, slow, aura). Spell cards read the card's `effect` block in `content/expedition/cards.json` (or the Yarn Snare trick data), scaled by `upgraded_effect_mult` when upgraded. Building cards read `aura_type`, `aura_value` / `upgraded_aura_value` and `aura_radius`. The text shrinks its font until it fits the lower panel, and the flavor line moves to the tooltip. All templates live in `content/locales/{en,uk,ru}.json` (`exp.desc.*`).
- **Cost badges**: Top-left badge = energy icon (`round6/icon_energy.png`) + plain energy number. Top-right badge = kibble bowl icon (`ui/icon_bowl.png`) + plain Kibble number, hidden when the card costs no Kibble. No "K" suffix. Both badges and icons carry localized tooltips (`exp.badge.energy`, `exp.badge.kibble`).
- **Route map (`presentation/expedition_route_map.gd`)**: The branching map is drawn as painted node medallions (`round6/node_<type>.png` for fight, elite, shop, campfire, event, boss) joined by curved paths, with act labels. States: current (pulsing gold glow), visited (check mark, dimmed), available (green ring, clickable and focusable), locked (dimmed, not focusable). Only nodes returned by `get_available_nodes()` can be travelled to, by mouse, gamepad focus + accept, or touch. Travelled paths are gold. The map sits in a vertical scroll container and scrolls to keep the current node in view. Each node has a tooltip with type, description, act, row, waves and state.
- **Fight view (`presentation/expedition_fight_view.gd`)**: Entering a fight, elite or boss node opens a playable fight on the node's map. Hand cards are played onto the alley (cats), dropped as aura buildings, or cast (spells, via `SimMatch.apply_expedition_spell`, which costs no match Kibble and is logged as the replay action `expedition_spell`). The alley is drawn on a `Node2D` child so the scaled map, props, cats and mice share one transform. Waves start one at a time; the result panel offers Continue.
- **Building art**: Scratching Post, Milk Bowl and Watchtower cards use new painted sprites (`round6/bld_*.png`); the other building cards reuse yard paintings. All 7 Cat Yard buildings use `round6/yard_*.png`.
- **Playtest**: `tools/playtest_expedition.gd` drives the real title menu through the route map, fights, rewards, relic choice, shop and Cat Yard, writing `01_title_menu_720.png` … `16_cat_yard_collected_720.png`. Run it with `npm run playtest`.
