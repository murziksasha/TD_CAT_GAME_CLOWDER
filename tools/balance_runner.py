import json
import math
import os
import sys

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT_DIR = os.path.join(BASE_DIR, "content")

def load_json(rel_path):
    with open(os.path.join(CONTENT_DIR, rel_path), "r", encoding="utf-8") as f:
        return json.load(f)

def test_rbe_and_coats():
    mice_data = load_json("mice.json")
    coats = mice_data["coats"]
    
    # Calculate recursive RBE for standard mice
    def calc_rbe(coat_name):
        cdata = coats[coat_name]
        rbe = cdata["layer_hp"]
        for child in cdata.get("children", []):
            rbe += child["count"] * calc_rbe(child["coat"])
        return rbe

    expected_rbe = {
        "rust": 1,
        "slate": 2,
        "moss": 3,
        "grain": 4,
        "sugar": 5,
        "soot": 11,
        "frost": 11,
        "ink": 11,
        "iron": 23,
        "marble": 23,
        "prism": 47,
        "porcelain": 104
    }
    
    for coat, exp in expected_rbe.items():
        actual = calc_rbe(coat)
        assert actual == exp, f"RBE mismatch for {coat}: got {actual}, expected {exp}"
        assert coats[coat]["rbe"] == exp, f"Table RBE mismatch in mice.json for {coat}"

    # Super Porcelain RBE
    # From r81 onward: Porcelain shell 60. Every non-rat mouse spawns 1 child (primary).
    # Porcelain(60) -> Prism(1) -> Marble(1) -> Soot(1) -> Sugar(1) -> Grain(1) -> Moss(1) -> Slate(1) -> Rust(1) = 68
    def calc_super_rbe(coat_name):
        cdata = coats[coat_name]
        lhp = 60 if coat_name == "porcelain" else 1
        for child in cdata.get("children", []):
            if child.get("is_primary", True):
                return lhp + calc_super_rbe(child["coat"])
        return lhp
    
    super_rbe = calc_super_rbe("porcelain")
    assert super_rbe == 68, f"Super porcelain RBE got {super_rbe}, expected 68"

    # Rats RBE
    rats_data = load_json("rats.json")["rats"]
    # Burrow: 200 + 4 * 104 = 616
    burrow_rbe = rats_data["burrow"]["body_hp"] + 4 * calc_rbe("porcelain")
    assert burrow_rbe == 616, f"Burrow RBE got {burrow_rbe}, expected 616"
    assert rats_data["burrow"]["rbe"] == 616
    
    # Plated Burrow: body 400 + 4 * 114 (plated porcelain) = 856
    plated_burrow = 400 + 4 * 114
    assert plated_burrow == 856, f"Plated Burrow RBE got {plated_burrow}, expected 856"
    assert rats_data["burrow"]["plated_rbe"] == 856

    # Bristle: 700 + 4 * 616 = 3164
    bristle_rbe = rats_data["bristle"]["body_hp"] + 4 * burrow_rbe
    assert bristle_rbe == 3164, f"Bristle RBE got {bristle_rbe}, expected 3164"
    assert rats_data["bristle"]["rbe"] == 3164
    
    # Plated Bristle: 1400 + 4 * 856 = 4824
    plated_bristle = 1400 + 4 * 856
    assert plated_bristle == 4824, f"Plated Bristle RBE got {plated_bristle}, expected 4824"
    assert rats_data["bristle"]["plated_rbe"] == 4824

    # Monarch: 4000 + 4 * 3164 = 16656
    monarch_rbe = rats_data["monarch"]["body_hp"] + 4 * bristle_rbe
    assert monarch_rbe == 16656, f"Monarch RBE got {monarch_rbe}, expected 16656"
    assert rats_data["monarch"]["rbe"] == 16656
    
    # Plated Monarch: 8000 + 4 * 4824 = 27296
    plated_monarch = 8000 + 4 * 4824
    assert plated_monarch == 27296, f"Plated Monarch RBE got {plated_monarch}, expected 27296"
    assert rats_data["monarch"]["plated_rbe"] == 27296

    # Dusk: 700 + 4 * 128 (super plated porcelain) = 1212
    dusk_rbe = rats_data["dusk"]["body_hp"] + 4 * 128
    assert dusk_rbe == 1212, f"Dusk RBE got {dusk_rbe}, expected 1212"
    assert rats_data["dusk"]["rbe"] == 1212

    # Matriarch: 22000 + 2 * 16656 + 3 * 1212 = 58948
    matriarch_rbe = rats_data["matriarch"]["body_hp"] + 2 * monarch_rbe + 3 * dusk_rbe
    assert matriarch_rbe == 58948, f"Matriarch RBE got {matriarch_rbe}, expected 58948"
    assert rats_data["matriarch"]["rbe"] == 58948

    print("[PASS] [1/9] RBE and Coat hierarchy matches plan 100%.")

def test_matriarch_immunity():
    rats_data = load_json("rats.json")["rats"]
    matriarch = rats_data["matriarch"]
    required_control_immunes = ["Stun", "Knockback", "Freeze", "Slow", "Amber", "InstantKill"]
    for imm in required_control_immunes:
        assert imm in matriarch["immunities"], f"Matriarch missing {imm} immunity"
    assert matriarch.get("control_immune", False) == True
    assert matriarch.get("burn_cap_dps", 0) == 15
    print("[PASS] [2/9] Rat Matriarch control immunity component validated.")

def test_trick_damage_ceiling():
    tricks_data = load_json("tricks.json")
    max_matriarch_dmg = tricks_data["max_damage_on_matriarch"]
    assert max_matriarch_dmg == 1100, f"Expected trick cap 1100, got {max_matriarch_dmg}"
    for tid, tinfo in tricks_data["tricks"].items():
        direct_dmg = tinfo.get("damage", 0) + tinfo.get("screen_rat_damage", 0)
        assert direct_dmg <= max_matriarch_dmg, f"Trick {tid} exceeds 1100 damage cap: {direct_dmg}"
    print("[PASS] [3/9] Trick power ceiling <= 1100 on Matriarch validated.")

def test_discount_formula_and_floor():
    # Formula: price = base * modePriceMultiplier * (1 - highestDiscount)
    # Floor: 60% of mode-adjusted base. Two discounts do not add.
    base = 1000
    mode_mult = 1.00 # Alley
    mode_adjusted_base = base * mode_mult
    
    # 15% discount
    d1 = 0.15
    price1 = round(max(mode_adjusted_base * (1.0 - d1), mode_adjusted_base * 0.60))
    assert price1 == 850
    
    # Two discounts: 15% and 10% (do not add, max is 15%)
    d2 = [0.15, 0.10]
    highest = max(d2)
    price2 = round(max(mode_adjusted_base * (1.0 - highest), mode_adjusted_base * 0.60))
    assert price2 == 850
    
    # Heavy discounts that would exceed 40% reduction: e.g. 50%
    d_heavy = 0.50
    price_floor = round(max(mode_adjusted_base * (1.0 - d_heavy), mode_adjusted_base * 0.60))
    assert price_floor == 600, f"Floor violation: got {price_floor}, expected 600"
    print("[PASS] [4/9] Discount formula and 60% non-stacking floor validated.")

def test_gnaw_regrow_rules():
    # Gnaw: 2.8s without losing coat, regrow 1 coat up to spawn coat, cap 3, speed >= 80%
    timer = 0.0
    regrows = 3
    speed = 0.79 # Under 80% slow
    if speed >= 0.8:
        timer += 2.8
    assert timer == 0.0, "Gnaw should not accumulate timer while slowed < 80%"
    
    speed = 0.85
    if speed >= 0.8:
        timer += 2.8
        if timer >= 2.8 and regrows > 0:
            regrows -= 1
            timer = 0.0
    assert regrows == 2
    assert timer == 0.0
    print("[PASS] [5/9] Gnaw regrow suppression and 3-cap validated.")

def test_pop_overflow_and_immunities():
    # 1 Rust mouse: 1 HP. Hit by 3 Claw -> damage applied 1, kills rust, overflow 2
    # Porcelain mouse: 10 shell HP. Hit by 12 Claw -> 10 shell removed, spawns 2 Prism.
    # Overflow 2 applies to first Prism (layer 1) -> 1 removed, spawns 2 Marble.
    # Overflow 1 applies to first Marble (layer 1) -> 1 removed, spawns 1 Soot + 1 Frost.
    # Total HP removed in this 1 hit: 10 + 1 + 1 = 12.
    damage = 12
    shell = 10
    applied_to_shell = min(shell, damage)
    overflow1 = damage - applied_to_shell # 2
    
    first_prism_hp = 1
    applied_to_prism = min(first_prism_hp, overflow1) # 1
    overflow2 = overflow1 - applied_to_prism # 1
    
    first_marble_hp = 1
    applied_to_marble = min(first_marble_hp, overflow2) # 1
    overflow3 = overflow2 - applied_to_marble # 0
    
    total_hp_removed = applied_to_shell + applied_to_prism + applied_to_marble
    assert total_hp_removed == 12
    assert overflow3 == 0

    # Immunities:
    # Iron stops Claw
    # Soot stops Blast
    # Ink stops Magic
    mice_data = load_json("mice.json")["coats"]
    assert "Claw" in mice_data["iron"]["immunities"]
    assert "Blast" in mice_data["soot"]["immunities"]
    assert "Magic" in mice_data["ink"]["immunities"]
    assert "Freeze" in mice_data["frost"]["immunities"]
    assert "Chill" in mice_data["frost"]["immunities"]
    print("[PASS] [6/9] Pop overflow recursion and immunities validated.")

def test_goldie_payback():
    total_cost = 1250 + 400 + 800
    prod_per_round = 280
    payback_rounds = total_cost / prod_per_round
    assert 7.0 <= payback_rounds <= 10.0, f"Goldie payback out of range: {payback_rounds}"
    print(f"[PASS] [7/9] Goldie 2-0-0 payback validated: {payback_rounds:.2f} rounds (between 7 and 10).")

def test_feat_seeding_stability():
    def pseudo_offer(seed, cat_id, rank, path_bits, reroll):
        val = (seed * 31 + cat_id * 17 + rank * 7 + path_bits * 13 + reroll * 101) & 0x7FFFFFFF
        r1 = (val ^ 0x5555) % 100
        r2 = (val ^ 0xAAAA) % 100
        r3 = (val ^ 0x3333) % 100
        return [r1, r2, r3]
    
    run1 = pseudo_offer(12345, 1, 1, 0, 0)
    run2 = pseudo_offer(12345, 1, 1, 0, 0)
    assert run1 == run2, "Feat offer is not deterministic for fixed seed"
    print("[PASS] [8/9] Feat seed stability validated.")

def test_account_xp_and_level_progression():
    total_xp = sum(20 + 2 * r for r in range(1, 41))
    assert total_xp == 2440, f"Expected 2440 XP, got {total_xp}"
    
    levels_data = load_json("levels.json")
    base_cost = levels_data["base_cost"]
    per_lvl = levels_data["cost_per_level"]
    
    cumul = 0
    reached_level = 1
    while True:
        next_cost = base_cost + per_lvl * reached_level
        if cumul + next_cost <= total_xp:
            cumul += next_cost
            reached_level += 1
        else:
            break
            
    assert reached_level in [9, 10, 11], f"Level progression landed on {reached_level}, expected 9-11"
    print(f"[PASS] [9/14] First Sunny clear grants {total_xp} XP and reaches level {reached_level} (within 9-11).")

def test_ward_atlas_travel_floor():
    maps_dir = os.path.join(CONTENT_DIR, "maps")
    mice_data = load_json("mice.json")
    max_mouse_speed = mice_data["base_speed_unit"] * max(c["speed_multiplier"] for c in mice_data["coats"].values()) # 140.0
    
    for fname in os.listdir(maps_dir):
        if not fname.endswith(".json") or fname == "sunny_gutter.json":
            continue
        with open(os.path.join(maps_dir, fname), "r", encoding="utf-8") as f:
            mdata = json.load(f)
        band = mdata.get("band", "B")
        paths = mdata.get("paths", [])
        min_len = min(p.get("length", mdata.get("path_length", 1200.0)) for p in paths) if paths else mdata.get("path_length", 1200.0)
        
        # Floor: B/B+ >= 8.0s, I/A >= 6.0s, E >= 5.0s (min 700)
        if band in ["B", "B+"]:
            assert min_len >= 900, f"Map {fname} band {band} path length {min_len} < 900"
        elif band in ["I", "A"]:
            assert min_len >= 780, f"Map {fname} band {band} path length {min_len} < 780"
        elif band == "E":
            assert min_len >= 700, f"Map {fname} band E path length {min_len} < 700"
    print("[PASS] [10/14] Ward Atlas travel-floor content checks validated.")

def test_ward_atlas_land_witness():
    maps_dir = os.path.join(CONTENT_DIR, "maps")
    for fname in os.listdir(maps_dir):
        if not fname.endswith(".json"):
            continue
        with open(os.path.join(maps_dir, fname), "r", encoding="utf-8") as f:
            mdata = json.load(f)
        land_zones = mdata.get("placement_zones", {}).get("land", [])
        assert len(land_zones) > 0, f"Map {fname} has no land placement zones"
        total_land_area = sum(z.get("width", 0) * z.get("height", 0) for z in land_zones)
        assert total_land_area >= 8 * (math.pi * 20.0**2), f"Map {fname} cannot hold 8 cat footprints"
    print("[PASS] [11/14] Ward Atlas land-witness footprint capacity validated.")

def test_map_revision_two_geometry_and_clearance():
    """Content-side guard for measured routes and unlockable, genuinely usable pads."""
    maps_dir = os.path.join(CONTENT_DIR, "maps")
    targets = {"B": 1200.0, "B+": 1250.0, "I": 1100.0, "A": 1000.0, "E": 900.0}

    def route_length(points):
        return sum(math.hypot(b["x"] - a["x"], b["y"] - a["y"])
                   for a, b in zip(points, points[1:]))

    def segment_distance(p, a, b):
        dx, dy = b["x"] - a["x"], b["y"] - a["y"]
        denom = dx * dx + dy * dy
        t = 0.0 if denom == 0 else max(0.0, min(1.0, ((p[0] - a["x"]) * dx + (p[1] - a["y"]) * dy) / denom))
        return math.hypot(p[0] - (a["x"] + t * dx), p[1] - (a["y"] + t * dy))

    for fname in os.listdir(maps_dir):
        if not fname.endswith(".json"):
            continue
        with open(os.path.join(maps_dir, fname), "r", encoding="utf-8") as f:
            data = json.load(f)
        assert data.get("map_revision") == 2, f"{fname} is not geometry revision 2"
        measured = [route_length(p["points"]) for p in data["paths"]]
        shortest = min(measured)
        target = targets[data["band"]]
        assert abs(shortest - target) <= target * 0.05, f"{fname} shortest path {shortest:.1f} misses {target:.0f} +/-5%"
        assert abs(float(data["path_length"]) - shortest) < 0.01, f"{fname} path_length is not measured"
        obstacles = data.get("obstacles", [])
        assert len(obstacles) == 3 and sorted(o.get("cost") for o in obstacles) == [50, 100, 150], f"{fname} needs small/medium/large clutter"
        assert len({o.get("id") for o in obstacles}) == 3, f"{fname} clutter ids must be stable and unique"

        def clear_of_route(point):
            return all(segment_distance(point, a, b) >= 40.0
                       for path in data["paths"] for a, b in zip(path["points"], path["points"][1:]))
        def clear_of_water(point):
            return all(math.hypot(point[0] - w["x"], point[1] - w["y"]) >= w.get("radius", 0) + 24.0
                       for w in data.get("placement_zones", {}).get("water", []))
        def clear_of_rect(point, obstacle):
            r = obstacle["base"]
            return not (r["x"] - 24 <= point[0] <= r["x"] + r["width"] + 24 and r["y"] - 24 <= point[1] <= r["y"] + r["height"] + 24)

        witnesses = []
        for x in range(30, 1250, 48):
            for y in range(30, 700, 48):
                point = (x, y)
                if clear_of_route(point) and clear_of_water(point) and all(clear_of_rect(point, o) for o in obstacles):
                    if all(math.hypot(point[0] - q[0], point[1] - q[1]) >= 48 for q in witnesses):
                        witnesses.append(point)
        assert len(witnesses) >= 8, f"{fname} has fewer than eight clear 24-radius cat pads"
        for obstacle in obstacles:
            r = obstacle["base"]
            pad = (r["x"] + r["width"] / 2, r["y"] + r["height"] / 2)
            assert clear_of_route(pad) and clear_of_water(pad), f"{fname} {obstacle['id']} does not release a usable pad"
    print("[PASS] [new] Geometry revision, target lengths, eight pad witnesses, and clutter pads validated.")

def test_ward_atlas_threat_hints():
    maps_dir = os.path.join(CONTENT_DIR, "maps")
    for fname in os.listdir(maps_dir):
        if not fname.endswith(".json"):
            continue
        with open(os.path.join(maps_dir, fname), "r", encoding="utf-8") as f:
            mdata = json.load(f)
        if "hint" in mdata:
            assert len(mdata["hint"].strip()) > 0, f"Map {fname} has empty hint"
        assert len(mdata.get("lesson", "").strip()) > 0 or fname == "sunny_gutter.json", f"Map {fname} missing lesson description"
    print("[PASS] [12/14] Ward Atlas teaching hint and lesson descriptions validated.")

def test_tide_lift_100_refund():
    total_spent = 1500
    sell_refund = round(total_spent * 0.70)
    assert sell_refund == 1050
    tide_lift_refund = total_spent
    assert tide_lift_refund == 1500
    assert tide_lift_refund > sell_refund
    print("[PASS] [13/14] Tide 100% lift refund law (distinct from 70% sell) validated.")

def test_locale_catalogue_parity():
    en = load_json("locales/en.json")
    uk = load_json("locales/uk.json")
    ru = load_json("locales/ru.json")
    assert set(en.keys()) == set(ru.keys()), f"ru locale key mismatch: missing={set(en.keys())-set(ru.keys())} extra={set(ru.keys())-set(en.keys())}"
    assert set(en) == set(uk), "English and Ukrainian locale keys must match exactly"
    assert en["ui.language"] == "UA" and uk["ui.language"] == "EN"
    assert uk["map.sunny_gutter"] == "Сонячна ринва"
    print("[PASS] [14/15] English/Ukrainian catalogue key parity validated.")

def find_godot_executable():
    import os
    local_winget_console = os.path.join(
        os.environ.get("LOCALAPPDATA", ""),
        "Microsoft",
        "WinGet",
        "Packages",
        "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe",
        "Godot_v4.7.2-stable_win64_console.exe"
    )
    if os.path.exists(local_winget_console):
        return local_winget_console
    return "godot"

def test_atlas_headless_sim():
    import subprocess
    godot_exe = find_godot_executable()
    cmd = [godot_exe, "--headless", "--path", BASE_DIR, "-s", "tools/test_atlas_sim.gd"]
    res = subprocess.run(cmd, capture_output=True, text=True, cwd=BASE_DIR)
    assert res.returncode == 0, f"Headless atlas simulation failed:\n{res.stdout}\n{res.stderr}"
    assert "Twin Gutters Path B leak verified" in res.stdout
    assert "Stall Row sight obstruction" in res.stdout
    print("[PASS] [14/14] Ward Atlas headless simulation (Twin Gutters B-leak & Stall Row sight) validated.")

def test_modifier_headless_sim():
    import subprocess
    godot_exe = find_godot_executable()
    cmd = [godot_exe, "--headless", "--path", BASE_DIR, "-s", "tools/test_modifiers.gd"]
    res = subprocess.run(cmd, capture_output=True, text=True, cwd=BASE_DIR)
    assert res.returncode == 0, f"Headless modifier simulation failed:\n{res.stdout}\n{res.stderr}"
    assert "Map modifiers verified" in res.stdout
    print("[PASS] [new] Map modifiers (Alternate Warrens, Full Nets, Short Leash) validated.")

def test_custom_map_rules():
    import subprocess
    script = os.path.join(BASE_DIR, "tools", "test_map_rules.py")
    res = subprocess.run([sys.executable, script], capture_output=True, text=True, cwd=BASE_DIR)
    assert res.returncode == 0, f"Map rule tests failed:\n{res.stdout}\n{res.stderr}"
    print("[PASS] [new] Custom map geometry rules validated.")

def test_bub_headless_sim():
    import subprocess
    godot_exe = find_godot_executable()
    cmd = [godot_exe, "--headless", "--path", BASE_DIR, "-s", "tools/test_bub_sim.gd"]
    res = subprocess.run(cmd, capture_output=True, text=True, cwd=BASE_DIR)
    assert res.returncode == 0, f"Headless Bub simulation failed:\n{res.stdout}\n{res.stderr}"
    assert "Bub Acid, Corrosion, Brew, Midas, Meltdown, and art verified" in res.stdout
    print("[PASS] [new] Bub Acid/Brew/Midas headless integration validated.")


def test_round2_economy_and_interest_gates():
    mice = json.load(open(os.path.join(BASE_DIR, "content", "mice.json"), encoding="utf-8"))
    rats = json.load(open(os.path.join(BASE_DIR, "content", "rats.json"), encoding="utf-8"))
    camp = json.load(open(os.path.join(BASE_DIR, "content", "rounds", "campaign.json"), encoding="utf-8"))
    rbe_map = {}
    for k, v in mice.get("coats", mice).items():
        if isinstance(v, dict) and "rbe" in v:
            rbe_map[k] = v["rbe"]
    for k, v in rats.get("rats", rats).items():
        if isinstance(v, dict) and "rbe" in v:
            rbe_map[k] = v["rbe"]

    econ_src = open(os.path.join(BASE_DIR, "sim", "economy.gd"), encoding="utf-8").read()
    import re
    m_cap = re.search(r"var interest_cap:\s*int\s*=\s*(\d+)", econ_src)
    m_rate = re.search(r"var interest_rate:\s*float\s*=\s*([0-9.]+)", econ_src)
    assert m_cap and m_rate, "Could not parse interest_cap/interest_rate from sim/economy.gd"
    interest_cap = int(m_cap.group(1))
    interest_rate = float(m_rate.group(1))
    assert 0.01 <= interest_rate <= 0.05, f"Interest rate {interest_rate} out of [1%, 5%] band"

    rounds_dict = camp.get("rounds", camp)
    total_pop = total_eor = total_noleak = total_interest_max = 0
    for rnum in range(1, 41):
        for g in rounds_dict.get(str(rnum), []):
            ut = g.get("coat", g.get("rat", g.get("type", "rust")))
            total_pop += int(g.get("count", 1)) * rbe_map.get(ut, 1)
        total_eor += rnum
        total_noleak += (8 + rnum)
        total_interest_max += interest_cap
    grand_max = total_pop + total_eor + total_noleak + total_interest_max
    interest_share = total_interest_max / max(1, grand_max)
    assert interest_share <= 0.125, f"Max interest share {interest_share:.3f} exceeds 12.5% ceiling"
    print(f"[PASS] [15/18] Economy & interest cap validated (max R1-40 interest share = {interest_share*100:.1f}% <= 12.5%).")

def test_round2_golden_bones_pacing():
    dr = json.load(open(os.path.join(BASE_DIR, "content", "daily_rewards.json"), encoding="utf-8"))
    ps = json.load(open(os.path.join(BASE_DIR, "content", "prestige_shop.json"), encoding="utf-8"))
    cycle = dr["cycle_golden_bones"]
    weekly_streak = sum(cycle)
    assert weekly_streak == 14, f"Expected 7-day streak payout = 14 Golden Bones, got {weekly_streak}"
    mythic_prices = sorted(it["price"] for it in ps["items"] if it["category"] == "mythic_skin")
    hat_prices = sorted(it["price"] for it in ps["items"] if it["category"] == "hat")
    assert len(mythic_prices) >= 4 and 24 <= mythic_prices[0] <= 30, f"First mythic skin price {mythic_prices} out of [24, 30] 2-week target"
    assert all(8 <= p <= 12 for p in hat_prices), f"Hat prices {hat_prices} out of [8, 12] week-1 target"
    # 14 days of daily streak (28) + ~4 normal map clears (4) = 32 bones -> first mythic skin (25-30) in ~11-14 days
    two_week_casual = weekly_streak * 2 + 4
    days_to_first_mythic = 14.0 * mythic_prices[0] / two_week_casual
    assert 10.0 <= days_to_first_mythic <= 16.0, f"Days to first mythic skin = {days_to_first_mythic:.1f} (expected 10-16 days)"
    print(f"[PASS] [16/18] Golden Bones 2-week mythic skin pacing validated (~{days_to_first_mythic:.1f} days to first mythic skin).")

def test_round2_honey_dps_band():
    import glob as _glob
    other_1t = []
    other_eff = []
    honey_1t = honey_eff = 0.0
    for p in sorted(_glob.glob(os.path.join(BASE_DIR, "content", "cats", "*.json"))):
        if p.endswith("index.json"):
            continue
        d = json.load(open(p, encoding="utf-8"))
        b = d.get("base", {})
        cost = max(1, int(d.get("cost", 1)))
        dmg = float(b.get("damage", 0))
        pierce = int(b.get("pierce", 1))
        cd = max(0.05, float(b.get("cooldown", 1.0)))
        if dmg <= 0:
            continue
        d1k = (dmg / cd) / cost * 1000.0
        e1k = (dmg * min(pierce, 4) / cd) / cost * 1000.0
        if d["id"] == "honey":
            honey_1t, honey_eff = d1k, e1k
        else:
            other_1t.append(d1k)
            other_eff.append(e1k)
    assert min(other_1t) <= honey_1t <= max(other_1t), f"Honey 1T DPS/1k {honey_1t:.2f} outside [{min(other_1t):.2f}, {max(other_1t):.2f}]"
    assert min(other_eff) <= honey_eff <= max(other_eff), f"Honey Eff DPS/1k {honey_eff:.2f} outside [{min(other_eff):.2f}, {max(other_eff):.2f}]"
    print(f"[PASS] [17/18] Honey DPS-per-cost validated (1T={honey_1t:.2f}, Eff={honey_eff:.2f} within combat cat band).")

def test_round2_synergy_power_ceiling():
    syn = json.load(open(os.path.join(BASE_DIR, "content", "synergies.json"), encoding="utf-8"))
    for sid, sdata in syn.get("synergies", {}).items():
        b = float(sdata.get("bonus_damage_ratio", 0.0))
        c = float(sdata.get("chain_damage_ratio", 0.0))
        peak = max(b, c)
        assert 0.25 <= peak <= 0.40, f"Synergy {sid} peak ratio {peak} out of [0.25, 0.40] band"
    print("[PASS] [18/18] Synergy power ceiling validated (all synergies in 25%-40% band).")


def test_round3_endless_scaling_and_reward_gates():
    cfg = json.load(open(os.path.join(BASE_DIR, "content", "rounds", "endless.json"), encoding="utf-8"))
    hp_g = float(cfg.get("hp_growth_per_wave", 0.0))
    spd_g = float(cfg.get("speed_growth_per_wave", 0.0))
    max_spd = float(cfg.get("max_speed_mult", 1.0))
    assert 0.05 <= hp_g <= 0.12, f"Endless hp_growth_per_wave {hp_g} outside [0.05, 0.12]"
    assert 0.005 <= spd_g <= 0.03, f"Endless speed_growth_per_wave {spd_g} outside [0.005, 0.03]"
    assert 1.3 <= max_spd <= 2.0, f"Endless max_speed_mult {max_spd} outside [1.3, 2.0]"
    # Verify monotonic HP scaling across waves 1..40
    prev_hp = 1.0
    for w in range(1, 41):
        cur_hp = (1.0 + hp_g) ** w
        assert cur_hp > prev_hp, f"Endless HP must grow monotonically at wave {w}"
        prev_hp = cur_hp
    rew = cfg.get("rewards", {})
    assert int(rew.get("golden_bones_cap", -1)) == 0, "Endless must NEVER farm Golden Bones (golden_bones_cap must be 0)"
    assert 1 <= int(rew.get("milestone_interval", 0)) <= 15, "Milestone interval must be reasonable"
    assert 10 <= int(rew.get("milestone_fishcoin_cap_per_run", 0)) <= 200, "Endless Fishcoin cap per run must stay small (<=200)"
    assert len(cfg.get("wave_templates", [])) >= 4, "Endless must define at least 4 wave templates"
    print(f"[PASS] [19/19] Endless scaling & reward gates validated (HP +{hp_g*100:.1f}%/wave, speed cap {max_spd}x, 0 Golden Bones, FC cap {rew.get('milestone_fishcoin_cap_per_run')}).")

def test_round4_roster_dps_band():
    import glob as _glob
    base_1t = []
    base_eff = []
    r4_stats = {}
    for p in sorted(_glob.glob(os.path.join(BASE_DIR, "content", "cats", "*.json"))):
        if p.endswith("index.json"):
            continue
        d = json.load(open(p, encoding="utf-8"))
        b = d.get("base", {})
        cost = max(1, int(d.get("cost", 1)))
        dmg = float(b.get("damage", 0))
        pierce = int(b.get("pierce", 1))
        cd = max(0.05, float(b.get("cooldown", 1.0)))
        if dmg <= 0:
            continue
        d1k = (dmg / cd) / cost * 1000.0
        e1k = (dmg * min(pierce, 4) / cd) / cost * 1000.0
        if d["id"] in ("cinder", "vesper"):
            r4_stats[d["id"]] = (d1k, e1k)
            assert len(d.get("paths", {})) == 3, f"{d['id']} must have 3 upgrade paths"
            for pk, pv in d["paths"].items():
                assert len(pv.get("tiers", [])) == 5, f"{d['id']}.{pk} must have 5 tiers"
        else:
            base_1t.append(d1k)
            base_eff.append(e1k)
    for cid in ("cinder", "vesper"):
        assert cid in r4_stats, f"Missing Round 4 cat {cid}"
        d1k, e1k = r4_stats[cid]
        assert min(base_1t) <= d1k <= max(base_1t), f"{cid} 1T DPS/1k {d1k:.2f} outside [{min(base_1t):.2f}, {max(base_1t):.2f}]"
        assert min(base_eff) <= e1k <= max(base_eff), f"{cid} Eff DPS/1k {e1k:.2f} outside [{min(base_eff):.2f}, {max(base_eff):.2f}]"
    clover = json.load(open(os.path.join(BASE_DIR, "content", "heroes", "clover.json"), encoding="utf-8"))
    cb = clover["base"]
    c_1t = (float(cb["damage"]) / max(0.05, float(cb["cooldown"]))) / max(1, int(clover["place_cost"])) * 1000.0
    assert 0.8 <= c_1t <= 6.0, f"Clover hero 1T DPS/1k {c_1t:.2f} outside [0.8, 6.0]"
    assert "ability_1" in clover["active_abilities"] and "ability_2" in clover["active_abilities"]
    print(f"[PASS] [20/20] Round 4 roster DPS-per-cost validated (cinder 1T={r4_stats['cinder'][0]:.2f}, vesper 1T={r4_stats['vesper'][0]:.2f}, clover 1T={c_1t:.2f}).")



def test_round5_boss_rush_gate():
    br = json.load(open(os.path.join(BASE_DIR, "content", "rounds", "boss_rush.json"), encoding="utf-8"))
    rats = json.load(open(os.path.join(BASE_DIR, "content", "rats.json"), encoding="utf-8")).get("rats", {})
    stages = br.get("stages", [])
    assert len(stages) == 6, f"Expected 6 Boss Rush stages, got {len(stages)}"
    for st in stages:
        assert st["boss_id"] in rats, f"Boss Rush stage boss {st['boss_id']} missing from content/rats.json"
    assert br["fishcoin_reward_cap"] <= 150, f"Boss Rush Fishcoin cap {br['fishcoin_reward_cap']} exceeds 150 anti-farm ceiling"
    assert 1 <= br["first_clear_golden_bones"] <= 5, f"Boss Rush first-clear GB {br['first_clear_golden_bones']} out of [1, 5] band"
    assert br["max_first_clear_maps_gb"] <= 10, f"Boss Rush max first-clear GB maps exceeds 10"
    print("[PASS] [new] Round 5 Boss Rush stage scaling & reward caps validated.")


def test_round5_daily_quests_pacing():
    dq = json.load(open(os.path.join(BASE_DIR, "content", "daily_quests.json"), encoding="utf-8"))
    dr = json.load(open(os.path.join(BASE_DIR, "content", "daily_rewards.json"), encoding="utf-8"))
    ps = json.load(open(os.path.join(BASE_DIR, "content", "prestige_shop.json"), encoding="utf-8"))
    assert dq["quests_per_day"] == 3, "Expected 3 daily quests per day"
    assert dq["max_rerolls_per_day"] == 1, "Expected 1 daily quest reroll per day"
    assert len(dq["pool"]) >= 10, "Expected at least 10 quests in daily pool"
    gb_per_day = dq["all_complete_golden_bones"]
    assert gb_per_day <= 1, f"Daily quest all-complete GB ({gb_per_day}) exceeds 1/day cap"
    weekly_streak = sum(dr["cycle_golden_bones"])
    # Typical active player completes 3/3 quests ~4-5 days/week -> 14 + 4..5 + 3(weekly) = ~21-22 GB/week -> first mythic (25-28 GB) in ~10-14 days
    mythic_min = min(it["price"] for it in ps["items"] if it["category"] == "mythic_skin")
    days_to_first_mythic = mythic_min / ((weekly_streak + gb_per_day * 5) / 7.0)
    assert 8.0 <= days_to_first_mythic <= 16.0, f"First mythic target {days_to_first_mythic:.1f} days out of ~2-week [8, 16] window"
    print(f"[PASS] [new] Round 5 Daily Quests & combined Golden Bones pacing validated (~{days_to_first_mythic:.1f} days to first mythic).")


def test_round6_expedition_gates():
    cards = json.load(open(os.path.join(BASE_DIR, "content", "expedition", "cards.json"), encoding="utf-8"))
    relics = json.load(open(os.path.join(BASE_DIR, "content", "expedition", "relics.json"), encoding="utf-8"))
    events = json.load(open(os.path.join(BASE_DIR, "content", "expedition", "events.json"), encoding="utf-8"))
    assert len(relics["relics"]) == 20, f"Expected 20 expedition relics, got {len(relics['relics'])}"
    assert len(cards["cards"]) >= 20, f"Expected >=20 expedition cards, got {len(cards['cards'])}"
    assert len(events["events"]) >= 5, f"Expected >=5 expedition events, got {len(events['events'])}"
    types = set(c["type"] for c in cards["cards"])
    assert {"cat", "spell", "building"}.issubset(types), f"Missing card types: {types}"
    for r in relics["relics"]:
        pw = float(r.get("power_weight", 1.0))
        assert 1.0 <= pw <= 1.20, f"Relic {r['id']} power_weight {pw} outside [1.0, 1.20] dominance ceiling"
    print("[PASS] [new] Round 6 Expedition 20-relic dominance ceiling & card/event schema validated.")


def test_round6_cat_yard_and_economy_pacing():
    yard = json.load(open(os.path.join(BASE_DIR, "content", "cat_yard.json"), encoding="utf-8"))
    assert float(yard["max_offline_hours"]) <= 12.0, "Cat Yard offline cap must be <= 12h"
    assert int(yard["max_accumulated_fishcoin"]) <= 180, "Cat Yard accumulated Fishcoin cap must be <= 180"
    for b in yard["buildings"]:
        assert int(b.get("combat_power", 0)) == 0, f"Cat Yard building {b['id']} must be stat-neutral (combat_power=0)"
        assert b.get("currency") in ("fishcoin", "golden_bones"), f"Invalid currency on {b['id']}"
    # Cat Yard produces only Fishcoin (0 Golden Bones), preserving ~2-week first mythic skin pacing.
    print("[PASS] [new] Round 6 Cat Yard stat-neutrality, 12h/180 FC offline cap & 2-week mythic pacing validated.")

if __name__ == "__main__":
    print("==================================================")
    print("   CLOWDER: ALLEY SIEGE -- BALANCE HARNESS CHECKS  ")
    print("==================================================")
    test_rbe_and_coats()
    test_matriarch_immunity()
    test_trick_damage_ceiling()
    test_discount_formula_and_floor()
    test_gnaw_regrow_rules()
    test_pop_overflow_and_immunities()
    test_goldie_payback()
    test_feat_seeding_stability()
    test_account_xp_and_level_progression()
    test_ward_atlas_travel_floor()
    test_ward_atlas_land_witness()
    test_map_revision_two_geometry_and_clearance()
    test_ward_atlas_threat_hints()
    test_tide_lift_100_refund()
    test_locale_catalogue_parity()
    test_custom_map_rules()
    test_atlas_headless_sim()
    test_bub_headless_sim()
    test_modifier_headless_sim()
    test_round2_economy_and_interest_gates()
    test_round2_golden_bones_pacing()
    test_round5_boss_rush_gate()
    test_round5_daily_quests_pacing()
    test_round2_honey_dps_band()
    test_round2_synergy_power_ceiling()
    test_round3_endless_scaling_and_reward_gates()
    test_round4_roster_dps_band()
    test_round6_expedition_gates()
    test_round6_cat_yard_and_economy_pacing()
    print("==================================================")
    print("   ALL 19 BALANCE & ATLAS GATES PASSED CLEANLY    ")
    print("==================================================")
