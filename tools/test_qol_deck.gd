extends SceneTree

const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")
const SimReplayManager = preload("res://sim/replay_manager.gd")
const DeckLayoutProfile = preload("res://presentation/deck_layout.gd")
const PhotoModeController = preload("res://presentation/photo_mode.gd")

var _failed := false

func _fail(msg: String) -> void:
	_failed = true
	push_error("QOL & STEAM DECK TEST FAILED: " + msg)
	printerr("FAIL: " + msg)
	quit(1)

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}

func _make_bundle() -> Dictionary:
	var idx := _load_json("res://content/cats/index.json")
	var cats: Dictionary = {}
	for cid in idx.get("ids", []):
		cats[str(cid)] = _load_json("res://content/cats/%s.json" % str(cid))
	return {
		"mice": _load_json("res://content/mice.json"),
		"rats": _load_json("res://content/rats.json"),
		"cats": cats,
		"heroes": {"mittens": _load_json("res://content/heroes/mittens.json")},
		"rounds": _load_json("res://content/rounds/sunny.json"),
		"map": _load_json("res://content/maps/sunny_gutter.json"),
		"modifier_rules": _load_json("res://content/modifiers.json"),
		"tricks": _load_json("res://content/tricks.json"),
		"start_kibble_bonus": 0
	}

func _find_spot(m: SimMatch, cat_id: String, sx: int, sy: int) -> Vector2:
	for y in range(sy, 640, 28):
		for x in range(sx, 1100, 28):
			var p := Vector2(float(x), float(y))
			if m.can_place_tower_at(cat_id, p).get("valid", false):
				return p
	return Vector2(float(sx), float(sy))

func _initialize() -> void:
	print("Running Round 6 Steam Deck & QoL headless tests...")
	var bundle := _make_bundle()

	var live := SimMatch.new()
	live.setup(SimConstants.GameMode.SUNNY, 5150, bundle["mice"], bundle["rats"], bundle["cats"], bundle["heroes"], bundle["rounds"], 0, bundle["map"])
	live.load_tricks_data(bundle["tricks"])
	live.replay.map_id = "sunny_gutter"

	# 1. Build-phase Undo: place -> upgrade -> undo upgrade (100% refund) -> undo place (100% refund)
	var k0: int = live.economy.kibble
	var spot := _find_spot(live, "pip", 120, 120)
	var t := live.place_tower("pip", spot)
	if t == null:
		_fail("Could not place pip")
	var k_after_place: int = live.economy.kibble
	if not live.upgrade_tower(t, "path_a"):
		_fail("Could not upgrade pip path_a")
	var k_after_upg: int = live.economy.kibble
	if k_after_upg >= k_after_place:
		_fail("Upgrade should cost Kibble")

	var u1 := live.undo_last_build()
	if not bool(u1.get("ok", false)) or live.economy.kibble != k_after_place or int(t.tiers["path_a"]) != 0:
		_fail("Undo upgrade failed or did not refund 100%: " + str(u1))

	var u2 := live.undo_last_build()
	if not bool(u2.get("ok", false)) or live.economy.kibble != k0 or not live.towers.is_empty():
		_fail("Undo placement failed or did not refund 100%: " + str(u2))

	# 2. Place again, start round -> undo must be rejected during round
	var t2 := live.place_tower("pip", spot)
	live.queue_upgrade(t2.instance_id, "path_a")
	live.set_auto_upgrade_priority(t2.instance_id, "cheapest")
	live.start_next_round()
	var u_mid := live.undo_last_build()
	if bool(u_mid.get("ok", false)):
		_fail("Undo must be disallowed once round starts")

	# 3. Tick simulation so Upgrade Queue & Auto-Upgrade Priority purchase automatically
	for _i in range(60):
		live.tick()
	if int(t2.tiers["path_a"]) < 1:
		_fail("Upgrade queue did not auto-purchase path_a tier 1")

	# 4. Replay determinism for Undo, Upgrade Queue, and Auto-Upgrade
	var live_hash := SimReplayManager.compute_state_hash(live)
	var replay_dict := live.replay.to_dict()
	var replayed := SimReplayManager.run_replay_to_tick(replay_dict, live.tick_counter, bundle)
	var replay_hash := SimReplayManager.compute_state_hash(replayed)
	if live_hash != replay_hash:
		_fail("QoL replay hash mismatch! live=%s replay=%s" % [live_hash, replay_hash])

	# 5. Steam Deck 1280x800 & 16:10 layout profile auto-detection + override + battery saver
	if DeckLayoutProfile.detect_profile(Vector2i(1280, 800)) != DeckLayoutProfile.PROFILE_STEAM_DECK:
		_fail("1280x800 should auto-detect steam_deck")
	if DeckLayoutProfile.detect_profile(Vector2i(1440, 900)) != DeckLayoutProfile.PROFILE_STEAM_DECK:
		_fail("1440x900 (16:10) should auto-detect steam_deck")
	if DeckLayoutProfile.detect_profile(Vector2i(1920, 1080)) != DeckLayoutProfile.PROFILE_DESKTOP:
		_fail("1920x1080 should auto-detect desktop")
	if DeckLayoutProfile.detect_profile(Vector2i(1920, 1080), DeckLayoutProfile.PROFILE_STEAM_DECK) != DeckLayoutProfile.PROFILE_STEAM_DECK:
		_fail("Explicit override to steam_deck failed")
	var dm := DeckLayoutProfile.get_metrics(DeckLayoutProfile.PROFILE_STEAM_DECK)
	if float(dm["font_scale"]) < 1.2 or not bool(dm["steam_input_prompts"]):
		_fail("Steam Deck metrics missing big font scale or Steam Input prompts")
	if DeckLayoutProfile.compute_effective_fps_cap({"fps_cap": 60, "battery_saver": true}) != 30:
		_fail("Battery saver must force 30 FPS cap")
	if DeckLayoutProfile.compute_effective_fps_cap({"fps_cap": 60, "battery_saver": false}) != 60:
		_fail("Standard 60 FPS cap mismatch")

	# 6. Photo Mode state & filter cycling
	var pm := PhotoModeController.new()
	pm.set_active(true)
	pm.pan_camera(Vector2(50, -30))
	pm.adjust_zoom(0.5)
	var f1 := pm.cycle_filter()
	if not pm.active or f1 != "warm_storybook" or absf(pm.camera_zoom - 1.5) > 0.01:
		_fail("Photo mode state/filter mismatch")
	pm.set_active(false)
	if pm.active or pm.camera_offset != Vector2.ZERO:
		_fail("Exiting photo mode should reset camera")
	pm.free()

	print("[PASS] Steam Deck & QoL tests passed (undo 100%% refund, queue, auto-upgrade, replay hash=%s)" % live_hash.substr(0, 12))
	if not _failed:
		quit(0)
