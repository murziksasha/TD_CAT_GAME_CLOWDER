# Headless Performance Gate, Spatial Grid & Pooling Test for Clowder: Alley Siege
extends SceneTree

const SimConstants = preload("res://sim/constants.gd")
const SimMatch = preload("res://sim/match.gd")
const CombatVfx = preload("res://presentation/vfx.gd")

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}

func _run_stress_sim(seed_val: int, mice: Dictionary, rats: Dictionary, cats: Dictionary, campaign: Dictionary, sunny_map: Dictionary) -> Dictionary:
	var sim := SimMatch.new()
	sim.setup(SimConstants.GameMode.NIGHT, seed_val, mice, rats, cats, {}, campaign, 50000, sunny_map)
	sim.round_in_progress = true
	sim.current_round = 95

	var placements := [
		["pip", Vector2(140, 150)], ["pip", Vector2(220, 150)], ["pip", Vector2(300, 150)], ["pip", Vector2(380, 150)],
		["nibs", Vector2(460, 150)], ["nibs", Vector2(540, 150)], ["biscuit", Vector2(200, 260)], ["biscuit", Vector2(320, 260)],
		["nim", Vector2(440, 260)], ["nim", Vector2(560, 260)], ["pudding", Vector2(260, 340)], ["pudding", Vector2(380, 340)],
		["bub", Vector2(500, 340)], ["pip", Vector2(600, 220)], ["pip", Vector2(180, 350)], ["biscuit", Vector2(600, 350)]
	]
	for pl in placements:
		sim.place_tower(pl[0], pl[1])

	var coats := ["rust", "slate", "moss", "grain", "sugar", "porcelain", "frost", "iron"]
	for i in range(550):
		sim.spawn_unit({"coat": coats[i % coats.size()], "path_index": 0}, fmod(float(i) * 1.45, 780.0))

	for _w in range(5):
		sim.tick()

	var ticks := 90
	var t0 := Time.get_ticks_usec()
	var max_tick_us := 0
	for _i in range(ticks):
		var ts := Time.get_ticks_usec()
		sim.tick()
		var dt_us := Time.get_ticks_usec() - ts
		if dt_us > max_tick_us:
			max_tick_us = dt_us
	var total_us := Time.get_ticks_usec() - t0
	return {
		"units_left": sim.units.size(),
		"total_hp_removed": sim.total_hp_removed,
		"kibble": sim.economy.kibble,
		"pool_reuses": sim.projectile_pool_reuses,
		"avg_ms": float(total_us) / float(ticks) / 1000.0,
		"max_ms": float(max_tick_us) / 1000.0,
		"total_ms": float(total_us) / 1000.0
	}

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: BIG-WAVE PERF GATE & POOLING TESTS    ")
	print("==================================================")

	var mice := _load_json("res://content/mice.json")
	var rats := _load_json("res://content/rats.json")
	var campaign := _load_json("res://content/rounds/campaign.json")
	var sunny_map := _load_json("res://content/maps/sunny_gutter.json")
	var cats := {
		"pip": _load_json("res://content/cats/pip.json"),
		"nibs": _load_json("res://content/cats/nibs.json"),
		"pudding": _load_json("res://content/cats/pudding.json"),
		"biscuit": _load_json("res://content/cats/biscuit.json"),
		"nim": _load_json("res://content/cats/nim.json"),
		"bub": _load_json("res://content/cats/bub.json")
	}

	var run_a := _run_stress_sim(777, mice, rats, cats, campaign, sunny_map)
	var run_b := _run_stress_sim(777, mice, rats, cats, campaign, sunny_map)

	print("[INFO] 550-mouse stress: avg=%.3f ms, max=%.3f ms, total=%.2f ms, pool_reuses=%d" % [
		run_a["avg_ms"], run_a["max_ms"], run_a["total_ms"], run_a["pool_reuses"]
	])

	# 1. Determinism check
	assert(run_a["units_left"] == run_b["units_left"], "Deterministic units_left")
	assert(run_a["total_hp_removed"] == run_b["total_hp_removed"], "Deterministic total_hp_removed")
	assert(run_a["kibble"] == run_b["kibble"], "Deterministic kibble")
	print("[PASS] Deterministic stress simulation verified (hp_removed=%d)" % run_a["total_hp_removed"])

	# 2. Performance budget gate (< 12 ms avg per 30 Hz tick even on busy CI runners; 33.3 ms frame budget)
	assert(float(run_a["avg_ms"]) < 12.0, "Average 30 Hz sim tick must stay well under budget (got %.3f ms)" % run_a["avg_ms"])
	assert(int(run_a["pool_reuses"]) > 0, "Projectile pool must reuse projectiles during combat")
	print("[PASS] Performance gate & projectile pooling verified")

	# 3. CombatVfx floating text merging, capping & dictionary pooling
	var vfx := CombatVfx.new()
	for i in range(60):
		vfx.note({"type": "kibble", "x": 100.0 + float(i % 3) * 4.0, "y": 200.0, "amount": 2})
	assert(vfx.floating_texts.size() <= CombatVfx.MAX_FLOATING_TEXTS, "Floating texts capped")
	assert(vfx.floating_texts.size() <= 4, "Nearby kibble floaters merged cleanly (got %d)" % vfx.floating_texts.size())
	var sum_kibble := 0
	for ft in vfx.floating_texts:
		sum_kibble += int(ft.get("amount", 0))
	assert(sum_kibble == 120, "Merged kibble sum preserved (expected 120, got %d)" % sum_kibble)

	# Flood 100 distinct locations to test hard cap
	for j in range(100):
		vfx.note({"type": "status", "x": float(j) * 50.0, "y": 300.0, "status": "frost"})
	assert(vfx.floating_texts.size() <= CombatVfx.MAX_FLOATING_TEXTS, "Hard cap enforced on distinct floaters")

	# Advance past lifetime and verify pool reuse
	vfx.advance(1.0)
	assert(vfx.floating_texts.is_empty(), "Expired floaters recycled")
	vfx.note({"type": "kibble", "x": 50.0, "y": 50.0, "amount": 5})
	assert(vfx.pool_reuses > 0, "VFX dictionary pool reused recycled entries")
	print("[PASS] CombatVfx floating text merge/cap & pooling verified")

	print("ALL PERFORMANCE GATE TESTS PASSED!")
	quit(0)
