extends SceneTree

const SimCatYard = preload("res://sim/cat_yard.gd")

var _failed := false

func _fail(msg: String) -> void:
	_failed = true
	push_error("CAT YARD TEST FAILED: " + msg)
	printerr("FAIL: " + msg)
	quit(1)

func _init() -> void:
	print("Running Round 6 Cat Yard Hub headless tests...")
	var yard := SimCatYard.new()
	yard.load_catalog()
	if yard.catalog.size() < 5:
		_fail("Expected >=5 hub buildings, got %d" % yard.catalog.size())

	var state := SimCatYard.default_state()
	var profile := {"fishcoin": 1000, "golden_bones": 20}
	var t0: int = 1767225600 # 2026-01-01 00:00:00 UTC

	# 1. Place Fishcoin and Golden Bones buildings + reject occupied/OOB
	var r1 := yard.place_building(state, profile, "cafe", 0, 0, t0)
	if not bool(r1.get("ok", false)) or int(profile["fishcoin"]) != 880:
		_fail("Placing cafe failed: " + str(r1))
	var r_dup := yard.place_building(state, profile, "cushions", 0, 0, t0)
	if bool(r_dup.get("ok", false)):
		_fail("Should reject placing on occupied tile")
	var r_oob := yard.place_building(state, profile, "cushions", 99, 0, t0)
	if bool(r_oob.get("ok", false)):
		_fail("Should reject out-of-bounds tile")
	var r_bone := yard.place_building(state, profile, "lantern_tree", 1, 0, t0)
	if not bool(r_bone.get("ok", false)) or int(profile["golden_bones"]) != 14:
		_fail("Placing lantern_tree with Golden Bones failed: " + str(r_bone))

	# 2. Upgrade building
	var r_upg := yard.upgrade_building(state, profile, 0, 0)
	if not bool(r_upg.get("ok", false)) or int(r_upg.get("level", 0)) != 2:
		_fail("Upgrade cafe to Lv.2 failed: " + str(r_upg))
	# Rate should be cafe Lv.2 (6) + lantern_tree Lv.1 (4) = 10 FC/hr
	if absf(yard.compute_hourly_rate(state) - 10.0) > 0.01:
		_fail("Expected 10 FC/h, got %.2f" % yard.compute_hourly_rate(state))

	# 3. Offline production: 6 hours -> 60 FC
	var p6 := yard.compute_pending_fishcoin(state, t0 + 6 * 3600)
	if int(p6["pending"]) != 60 or bool(p6["capped"]):
		_fail("Expected 60 FC uncapped at 6h, got " + str(p6))

	# 4. Offline cap: 48 hours -> capped at 12h (120 FC)
	var p48 := yard.compute_pending_fishcoin(state, t0 + 48 * 3600)
	if int(p48["pending"]) != 120 or not bool(p48["capped"]):
		_fail("Expected 120 FC capped at 12h, got " + str(p48))

	# 5. Max accumulated cap (180 FC) even with many buildings
	yard.place_building(state, profile, "fish_pond", 2, 0, t0)
	yard.place_building(state, profile, "workshop", 3, 0, t0)
	# Rate = 6 + 4 + 6 + 5 = 21 FC/h -> 12h = 252, capped at 180 FC
	var p_cap := yard.compute_pending_fishcoin(state, t0 + 20 * 3600)
	if int(p_cap["pending"]) != 180 or not bool(p_cap["capped"]):
		_fail("Expected 180 FC max accumulated cap, got " + str(p_cap))

	# 6. Anti-clock-cheat: backward clock refused
	var p_back := yard.collect_fishcoin(state, profile, t0 - 3600)
	if bool(p_back.get("ok", false)) or str(p_back.get("reason", "")) != "clock_tampered":
		_fail("Expected clock_tampered refusal, got " + str(p_back))

	# 7. Normal collection works & updates timestamp
	var pre_fc := int(profile["fishcoin"])
	var col := yard.collect_fishcoin(state, profile, t0 + 5 * 3600)
	if not bool(col.get("ok", false)) or int(col["collected"]) != 105 or int(profile["fishcoin"]) != pre_fc + 105:
		_fail("Expected 105 FC collected at 5h, got " + str(col))

	# 8. Strictly stat-neutral (zero combat power)
	if not SimCatYard.get_combat_bonuses(state).is_empty():
		_fail("Cat Yard must grant zero combat bonuses")
	for bid in yard.catalog.keys():
		if int(yard.catalog[bid].get("combat_power", 0)) != 0:
			_fail("Building %s has non-zero combat_power" % bid)

	# 9. Deterministic wandering cats
	var w1 := yard.get_wandering_cats(["pip", "nibs", "honey"], 180)
	var w2 := yard.get_wandering_cats(["pip", "nibs", "honey"], 180)
	if JSON.stringify(w1) != JSON.stringify(w2) or w1.size() != 3:
		_fail("Wandering cats must be deterministic")

	print("[PASS] Cat Yard Hub tests passed (12h / 180 FC cap, anti-clock-cheat, stat-neutral)")
	if not _failed:
		quit(0)
