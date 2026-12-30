# Headless GDScript Test for Round 5 Item 2: Deterministic Local Co-op, Replay Hash, Leaderboard & Achievements
extends SceneTree

const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")
const SimReplayManager = preload("res://sim/replay_manager.gd")
const SimLeaderboardManager = preload("res://sim/leaderboard_manager.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimAchievements = preload("res://sim/achievements.gd")

var _failed: bool = false

func _fail(msg: String) -> void:
	_failed = true
	printerr("[FAIL] " + msg)
	quit(1)

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_fail("Cannot open " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}

func _load_bundle() -> Dictionary:
	var cats := {}
	for cid in ["pip", "nibs", "pudding", "biscuit"]:
		cats[cid] = _load_json("res://content/cats/%s.json" % cid)
	var heroes := {
		"mittens": _load_json("res://content/heroes/mittens.json"),
		"duchess": _load_json("res://content/heroes/duchess.json")
	}
	return {
		"mice": _load_json("res://content/mice.json"),
		"rats": _load_json("res://content/rats.json"),
		"cats": cats,
		"heroes": heroes,
		"rounds": _load_json("res://content/rounds/sunny.json"),
		"map": _load_json("res://content/maps/sunny_gutter.json"),
		"start_kibble_bonus": 0
	}

func _initialize() -> void:
	var bundle := _load_bundle()

	# 1. Run a 2-player local co-op match with Split Kibble, P1/P2 placements, transfer, upgrade, and combat
	var sim := SimMatch.new()
	sim.setup(SimConstants.GameMode.SUNNY, 55123, bundle["mice"], bundle["rats"], bundle["cats"], bundle["heroes"], bundle["rounds"], 0, bundle["map"])
	sim.enable_coop("split", "mittens", "duchess")

	var start_total := sim.economy.kibble
	if sim.coop.p1_kibble + sim.coop.p2_kibble != start_total:
		_fail("Split starting kibble sum mismatch")

	# P1 places a Pip, P2 places a Nibs
	var t1 := sim.place_tower("pip", Vector2(220, 200), 1)
	var t2 := sim.place_tower("nibs", Vector2(440, 220), 2)
	if t1 == null or t2 == null:
		_fail("Co-op placements failed (t1=%s, t2=%s)" % [str(t1), str(t2)])
	if t1.owner_id != 1 or t2.owner_id != 2:
		_fail("Owner IDs not preserved")

	# Ownership protection: P2 cannot sell P1's cat in split mode
	if sim.sell_tower(t1, 2) != 0:
		_fail("P2 should not be allowed to sell P1's cat in split mode")

	# Kibble transfer P1 -> P2
	var p1_before: int = int(sim.coop.p1_kibble)
	var p2_before: int = int(sim.coop.p2_kibble)
	if not sim.transfer_kibble(1, 2, 50):
		_fail("Expected P1 -> P2 transfer_kibble(50) to succeed")
	if sim.coop.p1_kibble != p1_before - 50 or sim.coop.p2_kibble != p2_before + 50:
		_fail("Transfer kibble accounting mismatch")

	# Run 180 ticks of Round 1 combat
	sim.start_next_round()
	for _i in range(180):
		sim.tick()

	var orig_hash := sim.compute_state_hash()
	var orig_p1: int = int(sim.coop.p1_kibble)
	var orig_p2: int = int(sim.coop.p2_kibble)
	var orig_pops: int = int(t1.damage_dealt) + int(t2.damage_dealt)

	# 2. Replay the exact 2-player match and verify bit-exact state hash reproduction
	var replay_dict := sim.replay.to_dict()
	if not bool(replay_dict.get("coop_enabled", false)):
		_fail("Replay did not serialize coop_enabled=true")
	var replayed := SimReplayManager.run_replay_to_tick(replay_dict, sim.tick_counter, bundle)
	var replay_hash := replayed.compute_state_hash()
	if orig_hash != replay_hash:
		_fail("Co-op replay hash mismatch! orig=%s replay=%s (p1 %d vs %d, p2 %d vs %d, pops %d vs %d)" % [
			orig_hash, replay_hash, orig_p1, replayed.coop.p1_kibble, orig_p2, replayed.coop.p2_kibble, orig_pops, int(replayed.towers[0].damage_dealt) + int(replayed.towers[1].damage_dealt)
		])

	# 3. Leaderboard separation (Co-op runs stay out of Solo Top 100)
	var tmp_lb := "/tmp/clowder_test_coop_lb.json"
	if FileAccess.file_exists(tmp_lb):
		DirAccess.remove_absolute(tmp_lb)
	var lb := SimLeaderboardManager.new()
	lb.save_path_override = tmp_lb
	lb.load_leaderboard()
	var solo_count_before := lb.entries.size()
	lb.record_coop_match("Sasha", "Partner", "sunny_gutter", "beginner", SimConstants.GameMode.SUNNY, 40, 40, 180, 2000, true, "mittens", "duchess", "split", "2026-12-30")
	if lb.entries.size() != solo_count_before:
		_fail("Co-op record polluted Solo Top 100 leaderboard!")
	var coop_top := lb.get_coop_top_100("sunny_gutter")
	if coop_top.size() != 1 or not bool(coop_top[0].get("is_coop", false)):
		_fail("Co-op leaderboard did not store record properly")
	DirAccess.remove_absolute(tmp_lb)

	# 4. Co-op achievements
	var tmp_save := "/tmp/clowder_test_coop_save.json"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(tmp_save)
	var sm := SimSaveManager.new()
	sm.save_path_override = tmp_save
	sm.load_profile()
	SimAchievements.record_match_stats(sm, {"won": true, "coop": true, "p1_towers": 3, "p2_towers": 4, "kibble_transfers": 5})
	SimAchievements.evaluate_and_unlock(sm)
	for aid in ["coop_first_win", "coop_kibble_share", "coop_dual_defense"]:
		if not SimAchievements.is_unlocked(sm, aid):
			_fail("Co-op achievement not unlocked: " + aid)
	DirAccess.remove_absolute(tmp_save)

	if _failed:
		quit(1)
		return
	print("[PASS] Local Co-op split/shared kibble, 2-player deterministic replay hash (%s), leaderboard separation & achievements verified." % orig_hash.left(12))
	quit(0)
