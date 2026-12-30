# Headless GDScript Test for Round 5 Item 4: Boss Rush Mode, Sim-Tick Splits, Scoring, Caps & Leaderboard
extends SceneTree

const SimBossRush = preload("res://sim/boss_rush.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimLeaderboardManager = preload("res://sim/leaderboard_manager.gd")
const SimConstants = preload("res://sim/constants.gd")

var _failed: bool = false

func _fail(msg: String) -> void:
	_failed = true
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	var cfg := SimBossRush.load_config(true)
	if cfg.is_empty():
		_fail("Failed to load content/rounds/boss_rush.json")
		return
	var stages: Array = cfg.get("stages", [])
	if stages.size() != 6:
		_fail("Expected 6 Boss Rush stages (mini-boss + 5 rats), got %d" % stages.size())

	# Verify all 6 bosses are represented in order
	var expected_bosses := ["ironback_captain", "burrow", "bristle", "monarch", "dusk", "matriarch"]
	for i in range(expected_bosses.size()):
		if str(stages[i].get("boss_id", "")) != expected_bosses[i]:
			_fail("Stage %d boss mismatch: expected %s got %s" % [i + 1, expected_bosses[i], str(stages[i].get("boss_id", ""))])

	# 1. Build phase countdown & stage progression with sim-tick splits
	var br := SimBossRush.new()
	br.setup(cfg)
	if br.build_phase_ticks_remaining != 300:
		_fail("Expected 300 build phase ticks")
	var expired := false
	for _t in range(300):
		if br.tick_build_phase():
			expired = true
	if not expired or br.build_phase_ticks_remaining != 0:
		_fail("Build phase countdown did not reach 0 cleanly")

	var sim_tick := 300
	for s in range(1, 7):
		br.on_stage_started(s, sim_tick)
		sim_tick += 400 + s * 60
		var next_bonus := br.on_stage_cleared(s, sim_tick, cfg)
		if s < 6 and next_bonus <= 0:
			_fail("Expected positive stage Kibble bonus after stage %d" % s)
		if s == 6 and next_bonus != 0:
			_fail("Expected 0 bonus after final stage 6")

	if br.split_ticks.size() != 6:
		_fail("Expected 6 boss splits recorded, got %d" % br.split_ticks.size())

	# 2. Sim-tick score favors faster clears deterministically
	var fast_score := SimBossRush.calculate_score(6, 3000, 100, true)
	var slow_score := SimBossRush.calculate_score(6, 9000, 100, true)
	if fast_score <= slow_score:
		_fail("Expected faster sim-tick clear (%d) to outscore slower clear (%d)" % [fast_score, slow_score])

	# 3. Rewards: Fishcoin cap & once-per-map first-clear Golden Bones (no farming)
	var tmp_save := "/tmp/clowder_test_boss_rush_save.json"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(tmp_save)
	var sm := SimSaveManager.new()
	sm.save_path_override = tmp_save
	sm.load_profile()

	var rew1 := SimBossRush.compute_rewards(sm, "sunny_gutter", 6, true, cfg)
	if int(rew1.get("fishcoin", 0)) != 150 or int(rew1.get("golden_bones", 0)) != 3 or not bool(rew1.get("first_clear", false)):
		_fail("First clear reward mismatch: " + str(rew1))

	# Second clear on same map gives 0 Golden Bones (anti-farming) and still respects Fishcoin cap
	var rew2 := SimBossRush.compute_rewards(sm, "sunny_gutter", 6, true, cfg)
	if int(rew2.get("golden_bones", 0)) != 0 or bool(rew2.get("first_clear", true)):
		_fail("Second clear should grant 0 Golden Bones: " + str(rew2))
	if int(rew2.get("fishcoin", 0)) > 150:
		_fail("Fishcoin exceeded cap of 150")

	# 4. Per-boss split leaderboard recording & sorting
	var tmp_lb := "/tmp/clowder_test_boss_rush_lb.json"
	if FileAccess.file_exists(tmp_lb):
		DirAccess.remove_absolute(tmp_lb)
	var lb := SimLeaderboardManager.new()
	lb.save_path_override = tmp_lb
	lb.load_leaderboard()
	lb.record_boss_rush_run("SlowCat", "sunny_gutter", 6, 8000, 90, true, br.split_ticks, "mittens", "2026-12-30")
	lb.record_boss_rush_run("SpeedCat", "sunny_gutter", 6, 3600, 100, true, br.split_ticks, "clover", "2026-12-30")
	var top := lb.get_boss_rush_top("sunny_gutter")
	if top.size() != 2 or str(top[0].get("name", "")) != "SpeedCat":
		_fail("Boss Rush leaderboard did not rank faster clear #1: " + str(top))
	if (top[0].get("splits", []) as Array).size() != 6:
		_fail("Boss Rush leaderboard entry missing 6 per-boss splits")

	DirAccess.remove_absolute(tmp_save)
	DirAccess.remove_absolute(tmp_lb)
	if _failed:
		quit(1)
		return
	print("[PASS] Boss Rush Mode (6 bosses, sim-tick splits, scoring, Fishcoin/GB caps & split leaderboard) verified.")
	quit(0)
