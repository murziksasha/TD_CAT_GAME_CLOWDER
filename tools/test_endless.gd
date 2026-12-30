# Headless GDScript Test for Endless Mode Scaling, Rewards & Per-Map Leaderboard Records
extends SceneTree

const SimConstants = preload("res://sim/constants.gd")
const SimMatch = preload("res://sim/match.gd")
const SimEndless = preload("res://sim/endless.gd")
const SimLeaderboardManager = preload("res://sim/leaderboard_manager.gd")

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: ENDLESS MODE & LEADERBOARD TESTS      ")
	print("==================================================")

	var cfg := SimEndless.load_config()
	assert(not cfg.is_empty(), "endless.json loaded")

	# 1. Deterministic wave generation & monotonic scaling
	var w1_a := SimEndless.generate_wave(41, 40, 1234, cfg)
	var w1_b := SimEndless.generate_wave(41, 40, 1234, cfg)
	assert(JSON.stringify(w1_a) == JSON.stringify(w1_b), "Endless wave generation is deterministic")
	assert(SimEndless.hp_multiplier(20, cfg) > SimEndless.hp_multiplier(10, cfg), "HP multiplier grows monotonically")
	assert(SimEndless.speed_multiplier(100, cfg) <= float(cfg.get("max_speed_mult", 1.75)) + 0.001, "Speed multiplier respects cap")

	# Boss appears on wave +5 (round 45 on a 40-round base)
	var w5 := SimEndless.generate_wave(45, 40, 1234, cfg)
	var has_boss := false
	for g in w5:
		if g.has("rat"):
			has_boss = true
			break
	assert(has_boss, "Boss spawns every 5th endless wave")
	print("[PASS] Deterministic endless wave scaling & boss cadence verified")

	# 2. Milestone Fishcoin rewards & strictly 0 Golden Bones
	var r0 := SimEndless.calculate_milestone_rewards(9, cfg)
	assert(int(r0["fishcoin"]) == 0 and int(r0["golden_bones"]) == 0, "No reward before first 10-round milestone")
	var r10 := SimEndless.calculate_milestone_rewards(10, cfg)
	assert(int(r10["fishcoin"]) == 15 and int(r10["golden_bones"]) == 0, "10 endless rounds awards 15 Fishcoin and 0 Golden Bones")
	var r200 := SimEndless.calculate_milestone_rewards(200, cfg)
	assert(int(r200["fishcoin"]) == int(cfg["rewards"]["milestone_fishcoin_cap_per_run"]), "Fishcoin milestone reward capped per run")
	assert(int(r200["golden_bones"]) == 0, "Golden Bones strictly 0 even at wave +200")
	print("[PASS] Endless milestone Fishcoin cap & zero Golden Bones farming verified")

	# 3. SimMatch integration: entering endless after winning final round
	var mice := _load_json("res://content/mice.json")
	var rats := _load_json("res://content/rats.json")
	var campaign := _load_json("res://content/rounds/campaign.json")
	var sunny_map := _load_json("res://content/maps/sunny_gutter.json")
	var pip := _load_json("res://content/cats/pip.json")

	var sim := SimMatch.new()
	sim.setup(SimConstants.GameMode.SUNNY, 42, mice, rats, {"pip": pip}, {}, campaign, 5000, sunny_map)
	sim.current_round = sim.max_rounds
	sim.match_won = true
	assert(sim.enter_endless_mode(cfg), "Entered endless mode after final round win")
	assert(sim.endless_mode and not sim.match_won, "Endless mode active and match_won cleared")
	assert(sim.start_next_round(), "Started endless round 41")
	assert(sim.current_round == 41 and not sim.pending_spawns.is_empty(), "Endless round 41 queued scaled spawns")
	var first_cfg: Dictionary = sim.pending_spawns[0]["config"]
	assert(float(first_cfg.get("hp_mult", 1.0)) > 1.0, "Endless spawn carries scaled hp_mult")
	print("[PASS] SimMatch endless continuation & scaled spawns verified")

	# 4. Per-map endless leaderboard records persistence & sorting
	var tmp_lb := "user://test_r3_leaderboards.json"
	if FileAccess.file_exists(tmp_lb):
		DirAccess.remove_absolute(tmp_lb)
	var lb := SimLeaderboardManager.new()
	lb.save_path_override = tmp_lb
	lb.load_leaderboard()

	var rec1 := lb.record_endless_run("Sasha", "sunny_gutter", 54, 40, ["pip", "honey", "biscuit"], "mittens", 0, "2026-12-29")
	assert(bool(rec1["is_new_record"]) and int(rec1["rank"]) == 1, "First endless record is #1")
	var rec2 := lb.record_endless_run("Sasha", "sunny_gutter", 68, 40, ["pip", "nim", "biscuit"], "duchess", 0, "2026-12-29")
	assert(bool(rec2["is_new_record"]) and int(rec2["rank"]) == 1, "Higher round takes #1")
	lb.record_endless_run("Sasha", "winter_rooftops", 61, 40, ["pudding", "honey"], "baron", 1, "2026-12-29")

	# Reload from disk to verify persistence
	var lb2 := SimLeaderboardManager.new()
	lb2.save_path_override = tmp_lb
	lb2.load_leaderboard()
	var sunny_recs := lb2.get_endless_records("sunny_gutter")
	assert(sunny_recs.size() == 2 and int(sunny_recs[0]["best_round"]) == 68, "Per-map endless records persisted & sorted")
	assert(sunny_recs[0]["cats_used"] == ["biscuit", "nim", "pip"], "Cats used sorted and persisted")
	var all_best := lb2.get_endless_records("")
	assert(all_best.size() == 2 and str(all_best[0]["map"]) == "sunny_gutter", "Cross-map best endless records sorted")

	if FileAccess.file_exists(tmp_lb):
		DirAccess.remove_absolute(tmp_lb)
	print("[PASS] Per-map endless leaderboard records & persistence verified")

	print("ALL ENDLESS MODE & LEADERBOARD TESTS PASSED!")
	quit(0)
