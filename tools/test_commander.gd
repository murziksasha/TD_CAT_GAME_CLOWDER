extends SceneTree

const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")
const SimReplayManager = preload("res://sim/replay_manager.gd")
const SimCommander = preload("res://sim/commander.gd")

var _failed := false

func _fail(msg: String) -> void:
	_failed = true
	push_error("COMMANDER TEST FAILED: " + msg)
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
		"start_kibble_bonus": 2000
	}

func _initialize() -> void:
	print("Running Round 6 Commander Mode (Action TD) determinism & balance tests...")
	var bundle := _make_bundle()

	var live := SimMatch.new()
	live.setup(SimConstants.GameMode.SUNNY, 7777, bundle["mice"], bundle["rats"], bundle["cats"], bundle["heroes"], bundle["rounds"], 2000, bundle["map"])
	live.load_tricks_data(bundle["tricks"])
	live.replay.map_id = "sunny_gutter"

	var start_pos := Vector2(240.0, 240.0)
	live.place_hero("mittens", start_pos)
	live.set_commander_mode(true)
	live.start_next_round()

	# 1. Movement + Dash + Basic Attack + Ability
	live.commander_input(100, 0, false, true, 0) # Dash right
	if live.hero.position.x <= start_pos.x + 100.0:
		_fail("Dash did not move hero right: " + str(live.hero.position))
	if live.commander.dash_cd_ticks != SimCommander.DASH_COOLDOWN_TICKS:
		_fail("Dash cooldown not set")

	var moved_pos := live.hero.position
	for i in range(45):
		if i == 10:
			live.commander_input(0, 100, true, false, 1)
		elif i == 25:
			live.commander_input(0, 0, true, false, 0)
		live.tick()

	if live.hero.position.y <= moved_pos.y + 10.0:
		_fail("Hero did not move downward under commander input")

	# 2. AI takeover after 90 idle ticks
	live.commander_input(0, 0, false, false, 0)
	for _i in range(SimCommander.AI_TAKEOVER_TICKS + 5):
		live.tick()
	if not live.commander.ai_control_active:
		_fail("Expected Hero AI takeover after idle period")

	# 3. Balance gate: manual basic attack DPS <= 1.25x AI DPS
	var ai_dps := float(live.hero.get_effective_damage()) / maxf(0.15, float(live.hero.get_effective_cooldown()))
	var manual_dmg := live.commander.get_balanced_attack_damage(live.hero)
	var manual_dps := float(manual_dmg) / (float(live.commander.get_balanced_attack_cooldown_ticks(live.hero)) / 30.0)
	if manual_dps > ai_dps * SimCommander.MAX_DPS_RATIO + 0.01:
		_fail("Commander manual DPS %.2f exceeds %.2fx AI DPS %.2f" % [manual_dps, SimCommander.MAX_DPS_RATIO, ai_dps])

	# 4. Determinism through replay state hash
	var live_hash := SimReplayManager.compute_state_hash(live)
	var replay_dict := live.replay.to_dict()
	var replayed := SimReplayManager.run_replay_to_tick(replay_dict, live.tick_counter, bundle)
	var replay_hash := SimReplayManager.compute_state_hash(replayed)
	if live_hash != replay_hash:
		_fail("Commander replay state hash mismatch! live=%s replay=%s" % [live_hash, replay_hash])

	print("[PASS] Commander Mode tests passed (replay hash verified: %s)" % live_hash.substr(0, 12))
	if not _failed:
		quit(0)
