extends SceneTree

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimStatsTracker = preload("res://sim/stats_tracker.gd")
const SimConstants = preload("res://sim/constants.gd")
const StatsModal = preload("res://presentation/stats_modal.gd")

func _fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	var save_mgr := SimSaveManager.new()
	# Verify migration from legacy profile missing lifetime_stats
	var legacy := save_mgr.get_default_profile()
	legacy.erase("lifetime_stats")
	save_mgr.data = save_mgr._migrate_profile_schema(legacy)
	if not save_mgr.data.has("lifetime_stats"):
		_fail("lifetime_stats missing after save migration")

	save_mgr.data["daily_rewards"]["streak"] = 4
	SimStatsTracker.record_match(save_mgr, SimConstants.GameMode.SUNNY, true, {"pip": 1200, "cinder": 2400}, {"rust": 40, "slate": 15}, 3500, 0)
	SimStatsTracker.record_match(save_mgr, SimConstants.GameMode.NIGHT, true, {"vesper": 4100, "cinder": 900}, {"rust": 20, "iron": 35}, 6200, 52)
	SimStatsTracker.record_match(save_mgr, SimConstants.GameMode.ALLEY, false, {"pip": 500}, {"rust": 10}, 1200, 0)

	var st: Dictionary = save_mgr.data["lifetime_stats"]
	if int(st["matches_played"]) != 3:
		_fail("Expected 3 matches_played, got %d" % int(st["matches_played"]))
	if int(st["total_wins"]) != 2:
		_fail("Expected 2 total_wins, got %d" % int(st["total_wins"]))
	if int(st["wins_by_difficulty"]["sunny"]) != 1 or int(st["wins_by_difficulty"]["night"]) != 1:
		_fail("wins_by_difficulty mismatch: " + str(st["wins_by_difficulty"]))
	if int(st["mice_popped_by_type"]["rust"]) != 70 or int(st["mice_popped_by_type"]["iron"]) != 35:
		_fail("mice_popped_by_type mismatch: " + str(st["mice_popped_by_type"]))
	if SimStatsTracker.get_favorite_cat(save_mgr) != "vesper":
		_fail("Expected favorite cat vesper (4100 dmg), got " + SimStatsTracker.get_favorite_cat(save_mgr))
	if int(st["best_endless_round"]) != 52:
		_fail("Expected best_endless_round 52, got %d" % int(st["best_endless_round"]))
	if int(st["total_kibble_earned"]) != 10900:
		_fail("Expected total_kibble_earned 10900, got %d" % int(st["total_kibble_earned"]))
	if int(st["play_streak_current"]) != 4 or int(st["play_streak_best"]) != 4:
		_fail("Streak tracking mismatch")

	# UI smoke test
	var modal := StatsModal.new()
	root.add_child(modal)
	modal.setup(save_mgr, null)
	modal.refresh()

	print("[PASS] Lifetime stats tracking, migration, favorite cat, and bar-chart modal verified.")
	quit(0)
