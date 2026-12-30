extends SceneTree

const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")
const SimReplayManager = preload("res://sim/replay_manager.gd")

func _fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}

func _make_bundle(map_id: String) -> Dictionary:
	var idx := _load_json("res://content/cats/index.json")
	var cats: Dictionary = {}
	for cid in idx.get("ids", []):
		cats[str(cid)] = _load_json("res://content/cats/%s.json" % str(cid))
	return {
		"mice": _load_json("res://content/mice.json"),
		"rats": _load_json("res://content/rats.json"),
		"cats": cats,
		"heroes": {
			"mittens": _load_json("res://content/heroes/mittens.json"),
			"clover": _load_json("res://content/heroes/clover.json")
		},
		"rounds": _load_json("res://content/rounds/sunny.json"),
		"map": _load_json("res://content/maps/%s.json" % map_id),
		"modifier_rules": _load_json("res://content/modifiers.json"),
		"tricks": _load_json("res://content/tricks.json"),
		"start_kibble_bonus": 4000
	}

func _find_spot(m: SimMatch, cat_id: String, sx: int, sy: int) -> Vector2:
	for y in range(sy, 640, 28):
		for x in range(sx, 1100, 28):
			var p := Vector2(float(x), float(y))
			if m.can_place_tower_at(cat_id, p).get("valid", false):
				return p
	return Vector2(float(sx), float(sy))

func _initialize() -> void:
	var test_cases := [
		{"map": "sunny_gutter", "seed": 1001, "hero": "mittens"},
		{"map": "puddle_court", "seed": 2026, "hero": "clover"},
		{"map": "winter_rooftops", "seed": 9988, "hero": "mittens"}
	]

	var rmgr := SimReplayManager.new()
	rmgr.dir_override = "user://replays_test_tmp"

	for tc in test_cases:
		var map_id: String = tc["map"]
		var seed_val: int = tc["seed"]
		var hero_id: String = tc["hero"]
		var bundle := _make_bundle(map_id)

		# Record a live match
		var live := SimMatch.new()
		live.setup(SimConstants.GameMode.SUNNY, seed_val, bundle["mice"], bundle["rats"], bundle["cats"], bundle["heroes"], bundle["rounds"], 4000, bundle["map"])
		live.load_tricks_data(bundle["tricks"])
		live.replay.map_id = map_id

		var p1 := _find_spot(live, "pip", 120, 100)
		var t1 := live.place_tower("pip", p1)
		if t1 == null:
			_fail("Could not place pip on " + map_id)
		var p2 := _find_spot(live, "cinder", 260, 120)
		var t2 := live.place_tower("cinder", p2)
		var ph := _find_spot(live, "pip", 400, 140)
		live.place_hero(hero_id, ph)
		live.start_next_round()

		var mid_hash := ""
		for i in range(180):
			if i == 30 and t1 != null:
				live.upgrade_tower(t1, "path_a")
				live.set_tower_target(t1, SimConstants.TargetPriority.STRONG)
			if i == 90:
				mid_hash = SimReplayManager.compute_state_hash(live)
			if i == 120 and t2 != null:
				live.sell_tower(t2)
			live.tick()

		var live_final_hash := SimReplayManager.compute_state_hash(live)
		var rid := rmgr.finalize_and_save(live, false, "det_%s_%d" % [map_id, seed_val])
		if rid.is_empty():
			_fail("Failed to save replay for " + map_id)

		# Reload from disk and replay deterministically
		var loaded := rmgr.load_replay(rid)
		if int(loaded.get("version", 0)) != 3:
			_fail("Replay version stamp expected 3")

		# Verify seeking to mid-tick reproduces exact mid_hash
		var replayed_mid := SimReplayManager.run_replay_to_tick(loaded, 90, bundle)
		var replay_mid_hash := SimReplayManager.compute_state_hash(replayed_mid)
		if replay_mid_hash != mid_hash:
			_fail("Mid-tick seek hash mismatch on %s (seed %d): %s vs %s" % [map_id, seed_val, replay_mid_hash, mid_hash])

		# Verify full replay reproduces exact final_hash
		var replayed_end := SimReplayManager.run_replay_to_tick(loaded, int(loaded["final_tick"]), bundle)
		var replay_end_hash := SimReplayManager.compute_state_hash(replayed_end)
		if replay_end_hash != live_final_hash or replay_end_hash != str(loaded.get("final_hash", "")):
			_fail("Final hash mismatch on %s (seed %d): %s vs %s" % [map_id, seed_val, replay_end_hash, live_final_hash])

	# Test pruning & favorites: mark 1 favorite and save 24 more replays -> favorite must survive, non-favorites pruned to 20
	rmgr.toggle_favorite("det_sunny_gutter_1001")
	for k in range(24):
		rmgr.save_replay({"id": "prune_%d" % k, "version": 3, "map": "sunny_gutter", "mode": 0, "seed": k, "final_tick": 10, "favorite": false, "actions": []})
	var listed := rmgr.list_replays()
	var fav_found := false
	var non_fav_count := 0
	for item in listed:
		if str(item["id"]) == "det_sunny_gutter_1001":
			fav_found = true
		if not bool(item.get("favorite", false)):
			non_fav_count += 1
	if not fav_found:
		_fail("Favorite replay was erroneously pruned!")
	if non_fav_count > SimReplayManager.MAX_RECENT_REPLAYS:
		_fail("Non-favorite replays exceeded MAX_RECENT_REPLAYS: %d" % non_fav_count)

	# Cleanup temp replays
	for item in listed:
		rmgr.delete_replay(str(item["id"]))

	print("[PASS] Deterministic replay verified across 3 seeds & 3 maps (exact mid-seek & final state hashes + favorite-safe pruning).")
	quit(0)
