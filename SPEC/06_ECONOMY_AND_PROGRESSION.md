# SPEC 06: Economy, Progression & Mastery

## 1. In-Match Economy (Kibble)

Kibble is the tactical, in-match currency used to purchase units, upgrade paths, pay trick activation fees, and afford round continues.

### Kibble Income Sources
1. **Damage / Popping Income**:
   - **Rounds 1–50**: **1.00 Kibble** per enemy HP removed.
   - **Rounds 51–80**: **0.85 Kibble** per enemy HP removed.
   - **Rounds 81–100**: **0.50 Kibble** per enemy HP removed.
   - **Rounds 101+ (Freeplay Decay)**:
     $$\text{multiplier} = \max\left(0.05,\; 0.50 \times 0.96^{(\text{round} - 100)}\right)$$
2. **Super Porcelain Shell Bounty (Round 81+)**:
   - Popping a Super Porcelain shell awards a flat **48 Kibble** bounty directly into the wallet instead of 1 kibble per shell HP. (Inner coats pay standard post-round-80 rates).
3. **End-of-Round Clear Bonus**:
   - Awards a flat:
     $$\text{Bonus} = 1 \times \text{round}$$
   - This bonus is intentionally modest. Dedicated income cats (Goldie) provide the real economic scaling.
4. **Starting Kibble by Mode**:
   - Sunny: **850** | Alley: **650** | Night: **550** | Last Whisker: **650** | Bare Paw: **650**

### Kibble Sinks & Costs
- Purchasing cats and the hero.
- Buying upgrade tiers across paths A, B, and C.
- Activating equipped Tricks (e.g., Tuna Strike: 50, Catnip Frenzy: 80).
- Purchasing a Continue on allowed modes:
  $$\text{Continue Cost} = 250 + (25 \times \text{round})$$
- Feat Card Reroll: **150 Kibble** (capped at 1 reroll per cat per match).
- Optional map clearance: **50 / 100 / 150 Kibble** for the small, medium, and
  large placement-only clutter piles on every map. Clearance is fixed-price:
  mode multipliers and discounts never apply. It is available only before or
  between rounds (also in Bare Paw), grants no reward or refund, and is never
  required to complete a map.

### Selling Rules
- **Refund Rate**: Exactly **70%** of total kibble invested into that cat instance (base placement plus all upgrades purchased), rounded down.
- **Feat Wipe**: Selling a cat permanently deletes all accumulated Feat XP and earned feat cards on that instance. Re-buying starts fresh at 0 Feat XP.
- **Hero Restriction**: Heroes **cannot** be sold.
- **Bare Paw**: Selling is strictly disabled in Bare Paw mode.

### Discount Stacking & The Hard Price Floor
Discounts from Miso, Goldie, or Insight passives follow strict non-stacking rules:

$$\text{Effective Price} = \text{base} \times \text{modeMultiplier} \times (1 - \text{highestDiscount})$$

- **Hard Floor**: Effective price **never drops below 60%** of the mode-adjusted base price (55% if the Den Insight *Single Discount* is unlocked).
- **No Stacking**: Multiple discount sources do not add together; only the single highest discount applies.
- **Self-Discount Ban**: Miso cannot discount Miso.

### Balance Verification: Sunny Start Script
*Harness Acceptance Test*: Placing a single Pip on Round 1 must leave enough accumulated kibble by the end of Round 10 to purchase **Mittens (Hero, 600)**, **Nibs (Cat, 280)**, and **Nibs B1 Hot Claws (Upgrade, 200)**, with surplus kibble remaining. (Verified: ~1404 kibble accumulated vs 918 cost on Sunny).

---

## 2. Meta Progression: Account XP & Levels

Account XP increases player account level, granting Insight points to spend on the passive skill tree and unlocking new cats, heroes, and maps.

### Account XP Grant Formula
Awarded upon clearing each round:

$$\text{Account XP} = (20 + 2 \times \text{round}) \times \text{modeMultiplier}$$

| Mode | Multiplier | Notes |
| :--- | :---: | :--- |
| **Sunny** | ×0.70 | **×1.00 on first clear** of that map. |
| **Alley** | ×1.00 | Standard baseline. |
| **Night** | ×1.30 | High progression. |
| **Last Whisker** | ×1.60 | Expert reward. |
| **Bare Paw** | ×2.00 | Pure mastery reward. |

*Freeplay*: Rounds completed after the mode's medal round award a flat **15 XP** each (discourages endless idle farming).

### Level Up Curve
Cost to advance from Account Level $L$ to $L + 1$:

$$\text{XP Required} = 120 + (30 \times L)$$

A fresh player clearing Sunny rounds 1–40 on their first attempt accumulates:
$$\sum_{r=1}^{40} (20 + 2r) = 2,440\text{ XP}$$
This precisely lands the player at **Account Level 10**.

### Account Unlock Milestones

| Level | Cumulative XP | Unlocks & Milestones |
| :---: | :---: | :--- |
| **1** | 0 | Pip, Nibs, Mittens, Sunny Gutter map. |
| **2** | 150 | **Pudding** (Frostpaw). |
| **3** | 330 | **Biscuit** (Fishbone Lobber). |
| **4** | 540 | **Trick Slot 1**. |
| **5** | 780 | **Sable** (Rooftop Sniper). |
| **6** | 1,050 | **Goldie** (Fishercat). |
| **7** | 1,380 | **Duchess** (Hero), **Miso** (Cafe Cat). |
| **8** | 1,740 | **Honey** (Yarn Weaver). |
| **9** | 2,130 | **Nim** (Spark Apprentice). |
| **10** | 2,550 | **Baron Salt** (Hero), **Trick Slot 2**, **Market Lane** map. |
| **12** | 3,510 | Nine-Life Pulse trick permitted. |
| **14** | 4,630 | **Sister Pebble** (Hero). |
| **16** | 5,910 | **Fishmarket Maze** map. |
| **18** | 7,350 | **Obsidian** (Hero). |
| **22** | 10,710 | **Velvet** (Hero). |

### The Unlock Queue Ceremony Rule
If a single match triggers multiple level-ups, the post-match victory screen paces rewards:
- **Maximum reveals per match end**: At most **2 cats**, **1 hero**, and **1 map**.
- Any excess unlocks wait safely in the **Unlock Queue** and reveal following subsequent match completions.
- Insight points and Fishcoin are credited immediately without queueing.

---

## 3. Cat Mastery XP (Permanent Tower Ranks)

Mastery XP measures long-term player expertise with each individual cat type across all matches.

### Mastery XP Formula
Accumulated during gameplay:

$$\text{Mastery XP} = \text{damageDealtByThisCatType} \times 0.15 \times \text{modeMultiplier}$$

- Minimum grant of **20 Mastery XP** if at least one cat of that type was fielded during the match.

### Mastery Ranks & Unlocks

| Rank | Cumulative XP | Unlocked Features |
| :---: | :---: | :--- |
| **1** | 0 | The cat, Tiers 1 and 2 upgrades. |
| **2** | 400 | **Tier 3 upgrades**. |
| **3** | 900 | Dedicated Path Feat cards enter the draft pool. |
| **4** | 1,600 | Minor visual flourish. |
| **5** | 2,800 | **Tier 4 upgrades**. |
| **6** | 4,500 | Stat tracking badge. |
| **7** | 7,000 | Mastery title. |
| **8** | 11,000 | **Tier 5 upgrades**. |
| **9** | 16,000 | Complete feat card pool unlocked. |
| **10** | 23,000 | Non-stat Gold Mastery Frame cosmetic; enables Alpha Cat synthesis (post-v1). |

---

## Gameplay Overhaul Additions (Daily Golden Bones, Bonuses & 3-Star Maps)

- **Daily Play Rewards (`sim/daily_rewards.gd`, `content/daily_rewards.json`)**:
  - Uses existing **Golden Bones** (no third currency). Earned after completing 5 rounds today or the Daily Challenge today.
  - 7-day streak payouts: `[1, 1, 2, 1, 2, 2, 5]` Golden Bones (14/week). 1 Streak Freeze earned per 7 consecutive days (capped at 2). Missing beyond freezes resets streak to 0 while preserving all earned Golden Bones.
  - 28-day cumulative milestone awards an exclusive milestone cosmetic (or +10 Golden Bones if already owned).
  - Anti-tamper UTC day boundary (`utc_ts` injected from presentation): refuses clock rollback (`utc_ts < latest_seen_utc - 60`) and grants no missed-day backlog. Claim + save execute atomically with rollback on write failure.
- **In-Match Economy Bonuses (`sim/economy.gd`, `sim/match.gd`)**:
  - **No-Leak Round Bonus**: `+(10 + round)` Kibble on leak-free rounds (0 in Bare Paw).
  - **Capped Saved-Kibble Interest**: 3% of unspent Kibble at round end, capped at `+75` Kibble/round (disabled in Bare Paw).
  - **Boss Bounty**: Bonus Kibble when popping a Rat boss (`ironback_captain: 45`, `burrow: 60`, `bristle: 90`, `monarch: 150`, `dusk: 180`, `matriarch: 300`).
  - **Golden Courier Mouse**: Spawns deterministically every 9th round; causes 0 life loss on escape and bursts into `80 + 4 * round` Kibble when popped.
  - **Post-Round Kibble Breakdown**: Per-round Kibble sources (`pops`, `round_bonus`, `no_leak_bonus`, `interest`, `bounty`, `income_cats`) are tracked and surfaced as a compact HUD toast.
- **Defeat Consolation & 3-Star Map Ratings (`sim/stars.gd`, `sim/save_manager.gd`)**:
  - Reaching Round 10+ (or Round 9+ in Sprint) on defeat grants `min(40, 10 + floor(round / 5) * 3)` consolation Fishcoin.
  - Every map tracks 0–3 stars alongside medals (Star 1: Win; Star 2: `>= 80%` starting lives left; Star 3: Map-specific objective). Each newly earned star grants `+25` Fishcoin once.
  - Backup `.bak` recovery automatically restores verified saves if the primary file is missing, corrupt, or fails SHA-256 verification.

---

## Round 2 Balance Tuning & Quantitative Gates

To keep the in-match Kibble curve tight and prevent passive hoarding or a single dominant synergy, Round 2 establishes four automated balance gates in `tools/balance_runner.py` (Gates 15–18):

| System | Before | After | Rationale |
| :--- | :--- | :--- | :--- |
| Saved Kibble Interest Cap | 3% / cap 75 | 3% / cap 60 | Keeps maximum R1–40 interest <= 12.5% of total Kibble income (11.9%), preventing passive hoarding from eclipsing pop income. |
| No-Leak Round Bonus | `10 + round` | `8 + round` | Rewards clean play (~6% of R1–40 income) without trivializing early-game tower costs. |
| Boss Bounties (Ironback / Burrow) | 45 / 60 | 50 / 75 | Makes R15–20 mini-boss and R40 Burrow takedowns feel punchy while staying ~3% of R1–60 income. |
| Honey Cat Base Cost / Cooldown | 380 / 1.15s | 420 / 1.20s | Places Honey's base DPS-per-1k (1T: 1.98, Eff: 7.94) cleanly inside the combat cat band (1.31–5.71 / 1.85–18.71) while accounting for sticky slow utility. |
| Synergies (Thermal / Voltaic / Ambush) | 45% / 40% / 35% | 35% / 35% / 30% | Keeps every synergy in a 25%–40% effective power band so no single duo dominates. |
| Banner Mouse Speed Aura | +25% | +20% | Prevents stacked Banner mice from causing unfair sudden leaks on fast coats. |
| Fishcoin Star Payout | 25 / new star | 25 / new star | 33 maps × 3 stars = 2,475 Fishcoin lifetime, matching the Fishcoin shop catalogue. |


---

## Round 3 Endless Mode & Rewards

- **Data-Driven Scaling (`content/rounds/endless.json`, `sim/endless.gd`):** Continues past any mode's final round with deterministic wave selection, +7.5% compound HP growth per endless wave, +1.5%/wave speed growth capped at `1.75x`, count growth capped at `2.2x`, tactical squads every 3 waves, and rotating bosses every 5 waves (plated from wave +15).
- **Anti-Farming Reward Policy:** Awards small Fishcoin only at every 10th endless round cleared (`15, 20, 25...` capped at `120 Fishcoin` per run) and strictly **0 Golden Bones** (`golden_bones_cap: 0`). Enforced by Balance Gate 19 in `tools/balance_runner.py`.
- **Per-Map Endless Leaderboard (`sim/leaderboard_manager.gd`, `presentation/leaderboard_modal.gd`):** Persists top-10 per-map endless records (`best_round`, `endless_cleared`, `cats_used`, `hero`, `date`) and exposes a dedicated **Endless Records** tab alongside Top 100.


## Round 6 Economy & Progression Notes (2027 Trends)

- **No Third Currency:** Expeditions use in-run **Kibble** for card plays and shops, plus an XP progress meter for meta-unlock tiers (not a spendable currency).
- **Cat Yard Offline Cap:** Produces only **Fishcoin** (never Golden Bones), capped at **12 hours** offline and **180 Fishcoin** accumulated, with backward-clock anti-cheat refusal. Buildings are 100% stat-neutral.
- **2-Week Mythic Skin Pacing Preserved:** Daily Seeded Run and Cat Yard award only Fishcoin, keeping Golden Bones pacing (~10–14 days to first mythic skin) validated by `tools/balance_runner.py`.
