# SPEC 08: Fishcoin, Tricks & The Shop

## 1. Fishcoin Economy & Monetization Philosophy

Fishcoin is the sole meta-currency in Clowder. It is earned exclusively through gameplay and is spent on active tactical Tricks and cosmetic enhancements.

### Zero-Monetization Canon
- **No Real-Money Purchases**: There are no in-app purchases, microtransactions, or premium currencies.
- **No Loot Boxes**: All items are purchased directly from a static catalog with clear prices.
- **No Pay-to-Win**: Fishcoin cannot purchase cats, heroes, insight passives, lives, or continues.
- **Cosmetics Are Stat-Neutral**: Skins, banners, and trails do not alter range, hitboxes, audio pitch cues, or projectile collision radiuses.
- **Resell Controls**: Cosmetic items can be sold back for 50% of their Fishcoin cost; Tricks can be sold back for 40%.
- **Accessibility Guarantee**: Colorblind mode, audio sliders, screen shake settings, and subtitle options are permanent game settings, never shop purchases.

### Earning Fishcoin

| Source | Fishcoin Awarded | Notes |
| :--- | :---: | :--- |
| **First Map Clear** (Sunny / Alley / Night / Last Whisker / Bare Paw) | 50 / 80 / 110 / 150 / 200 | One-time medal reward per map per mode. |
| **Repeat Map Clear** | 10 / 15 / 20 / 25 / 40 | Standard completion payout. |
| **Daily Alley Clear** | +30 bonus | First clear of the daily seeded challenge. |
| **Weekly Puzzle Clear** | +80 bonus | Clear of the weekly fixed-loadout puzzle. |
| **Account Level Up** | +15 per level | Awarded on every level advance (1–40). |
| **Achievements** | 20 to 100 | One-time milestone awards. |

*First Session Milestone*: Clearing Sunny rounds 1–40 plus reaching Account Level 10 yields approximately **185 Fishcoin**. The player can afford their first cosmetic (80–100), while their first Trick (250–300) requires a subsequent run.

---

## 2. Tricks (Pre-Equipped Match Actives)

Tricks are equippable tactical abilities unlocked permanently with Fishcoin. Players equip up to **2 Tricks** prior to entering a match (expandable to **3** via the Clowder Insight tree).

### Core Trick Rules & Power Ceiling
- **Power Ceiling Law**: A single trick activation **cannot deal more than 1,100 damage** (5% of the Rat Matriarch's maximum HP) and **cannot skip a wave or round**.
- **No Consumable Ammo**: Tricks are reusable assets governed by round-based cooldowns and in-match kibble activation fees.
- **Bare Paw Mode**: Tricks are completely disabled in Bare Paw mode.

### Trick Roster

| Trick | Fishcoin Cost | Account Level Gate | Round Cooldown | In-Match Kibble Cost | Ability Effect |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Tuna Strike** | 250 | Slot only | 15 rounds | 50 | Deals 12 Bite damage in a 60 radius. |
| **Night Lantern** | 280 | Slot only | 10 rounds | 40 | Reveals all Shadow enemies on the map for 12s. |
| **Yarn Snare** | 300 | Slot only | 12 rounds | 40 | Holds non-rat mice at target point for 6s. Slows rats to 80% speed for 3s. Matriarch is immune. |
| **Hairball Volley** | 350 | Slot only | 16 rounds | 60 | Commands the hero to fire their specialized personal volley immediately. |
| **Catnip Frenzy** | 400 | Slot only | 18 rounds | 80 | Increases attack speed of all fielded cats by +50% for 8s. |
| **Fish Rain** | 450 | Level 8 | 20 rounds | 0 | Instantly grants `400 + (10 × round)` kibble into the wallet. |
| **Ratwhistle** | 600 | Level 10 | 16 rounds | 100 | Deals 100 flat Bite damage to all active rats on screen. |
| **Nine-Life Pulse** | 900 | Level 12 | Once per match | 0 | Restores 25 lives, up to mode starting lives. *(Refused on Last Whisker & Bare Paw)*. |

### Hero Volley Formats (for Hairball Volley)
- **Mittens**: Fires 8 seeking needles dealing 2 damage each with 3 pierce.
- **Duchess**: Drops a 4-second scorched fire zone dealing 4 dps.
- **Baron Salt**: Drops a heavy artillery shell dealing 10 Blast damage in a 70 radius.
- **Sister Pebble**: Grants 300 instant kibble.

---

## 3. Cosmetics Catalog

| Cosmetic Item | Fishcoin Cost | Classification |
| :--- | :---: | :--- |
| **Red Collar (Pip)** | 80 | Cat Accessory |
| **Striped Scarf (Nibs)** | 80 | Cat Accessory |
| **Plain Dye Recolor (Any Cat)** | 100 | Colorway |
| **Mittens Winter Coat** | 600 | Hero Skin |
| **Duchess Ember Eyes** | 700 | Hero Skin |
| **Yarn Projectile Trail** | 150 | Attack VFX |
| **Fishbone Projectile Trail** | 150 | Attack VFX |
| **Confetti Pop Flourish** | 200 | Elimination VFX |
| **Alley Banners (6 variants)** | 120 each | UI / Map Accent |
| **Victory Poses (4 variants)** | 250 each | Post-Match Pose |
| **UI Themes (Brass, Wood, Night)** | 180 each | HUD Skin |
| **Mastery Golden Frames** | *Not Sold* | Unlocked strictly at Mastery Rank 10 |

---

## 4. Daily & Weekly Challenge Systems

- **Daily Alley**: A daily seeded combination of map, mode, and modifier. First clear of the day awards +30 bonus Fishcoin on top of repeat clear earnings.
- **Weekly Puzzle**: A handcrafted tactical puzzle with fixed loadout (restricted cat roster, locked hero, tricks disabled). First clear awards +80 Fishcoin and that week's featured shop cosmetic for free.
- **Zero FOMO**: All weekly puzzle cosmetics enter the normal shop catalog at standard prices four weeks later.

---

## Royal Boutique & Wearable Cosmetics Overhaul

- **Wearable Cosmetics (`presentation/cosmetic_overlay.gd`, `sim/save_manager.gd`)**:
  - Profile stores `equipped_cosmetics` per-cat (`hat`, `collar`, `skin`, `base`) and globally (`trail`, `frame`, `map_theme`, `flair`, `title`).
  - `shop_modal.gd` provides live animated preview and Equip / Equipped / Unequip buttons; `actor_draw.gd` and `world_draw.gd` render equipped overlays in-match.
- **Royal Boutique (`content/prestige_shop.json`)**:
  - Direct Golden Bones purchases only (zero loot boxes, 100% stat-neutral): Hats (8–12), Mythic Skins (25–40), Map Themes (40–50: Winter Rooftops, Night Lanterns, Royal Garden), Bases/Pedestals (12–18), Projectile Trails (15), UI Frames (20), Victory Flairs (10–12), and Seasonal Sets (Winter Solstice, Lantern Festival, Royal Bloom).
- **Loadout Tricks**: All 8 Tricks from `content/tricks.json` are dynamically wired into `presentation/loadout_modal.gd`, gated by ownership and account level.

---

## Round 2 Royal Boutique Pacing & Pricing

- **Golden Bones Weekly Streak:** `[1, 1, 2, 1, 2, 2, 5]` = **14 Golden Bones / week** (28 in 14 days).
- **2-Week First Mythic Skin Target (Gate 16):** With 14 days of daily streaks (28) plus casual normal clears (~4) = **32 Golden Bones**, a player unlocks their first mythic skin (25–30 Golden Bones) in **~11–14 days**. Active players adding daily and weekly challenges (+10–13 bones) reach 35-bone mythic skins in ~12 days.
- **Hats (8–12 Golden Bones):** Affordable within Week 1 (days 5–6).
- **Map Themes:** Tuned to **40 / 44 / 48 Golden Bones** (Winter Rooftops 40, Night Lanterns 45 → 44, Royal Garden 50 → 48) for ~3-week prestige goals.
- **All items remain 100% stat-neutral cosmetics** with zero loot boxes or real-money purchases.
