# Headless Engagement Verification Suite: Achievements, Weekly Challenge & Tutorial
extends SceneTree

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimAchievements = preload("res://sim/achievements.gd")
const SimWeeklyChallenge = preload("res://sim/weekly_challenge.gd")
const SimTutorial = preload("res://sim/tutorial.gd")

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: ENGAGEMENT & ONBOARDING TESTS         ")
	print("==================================================")

	var save_path := "user://test_engagement_profile.json"
	var bak_path := "user://test_engagement_profile.json.bak"
	var tmp_path := "user://test_engagement_profile.json.tmp"
	for p in [save_path, bak_path, tmp_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var mgr := SimSaveManager.new()
	mgr.save_path_override = save_path
	mgr.backup_path_override = bak_path
	mgr.tmp_path_override = tmp_path

	# 1. Achievements definitions & unlock + idempotency + rewards
	var defs := SimAchievements.load_definitions()
	assert(defs.size() >= 20, "At least 20 achievements defined (got %d)" % defs.size())
	var fc_before := int(mgr.data["economy"]["fishcoin"])
	var unlocked1 := SimAchievements.evaluate_and_unlock(mgr, {
		"won": true,
		"mode": "sprint",
		"synergies_triggered": 1,
		"best_no_leak_streak": 10,
		"honey_placed": 1,
		"bosses_defeated": ["ironback_captain", "matriarch"]
	})
	assert(unlocked1.size() >= 6, "Expected >=6 achievements unlocked from match summary (got %d)" % unlocked1.size())
	assert(SimAchievements.is_unlocked(mgr, "first_win"), "first_win unlocked")
	assert(SimAchievements.is_unlocked(mgr, "sprint_victor"), "sprint_victor unlocked")
	assert(SimAchievements.is_unlocked(mgr, "boss_matriarch"), "boss_matriarch unlocked")
	assert(mgr.is_item_owned("title_matriarch_scourge"), "Matriarch achievement granted cosmetic reward")
	assert(int(mgr.data["economy"]["fishcoin"]) > fc_before, "Achievements awarded Fishcoin")

	# Idempotency: re-evaluating same stats unlocks 0 duplicates
	var unlocked_dup := SimAchievements.evaluate_and_unlock(mgr, {})
	assert(unlocked_dup.is_empty(), "Achievements are idempotent (0 duplicate unlocks)")
	print("[PASS] Achievements (20 defs, rewards, cosmetic grant & idempotency) verified")

	# 2. Save migration adds achievements, weekly_challenge, tutorial cleanly
	var legacy_payload := {"account": {"level": 5, "xp": 300}, "economy": {"fishcoin": 120, "golden_bones": 4, "owned_shop_ids": []}}
	var migrated := mgr._migrate_profile_schema(legacy_payload)
	assert(migrated.has("achievements") and migrated.has("weekly_challenge") and migrated.has("tutorial"), "Legacy save migrated with engagement keys")
	assert(int(migrated["economy"]["fishcoin"]) == 120, "Legacy Fishcoin preserved during migration")
	print("[PASS] Save migration for engagement schemas verified")

	# 3. Weekly Challenge determinism, claim once per week, clock rollback rejection
	var wk_a := SimWeeklyChallenge.compute_iso_week_key(2026, 12, 29)
	var wk_b := SimWeeklyChallenge.compute_iso_week_key(2026, 12, 30)
	var wk_next := SimWeeklyChallenge.compute_iso_week_key(2027, 1, 5)
	assert(wk_a == wk_b, "Same ISO week produces identical week key (%s == %s)" % [wk_a, wk_b])
	assert(wk_a != wk_next, "Next week produces different ISO week key (%s != %s)" % [wk_a, wk_next])

	var c1 := SimWeeklyChallenge.get_weekly_challenge(wk_a)
	var c2 := SimWeeklyChallenge.get_weekly_challenge(wk_a)
	assert(int(c1["seed"]) == int(c2["seed"]) and str(c1["map_id"]) == str(c2["map_id"]), "Weekly challenge seed & map are deterministic")
	assert((c1["modifiers"] as Array).size() == 2, "Weekly challenge includes 2 distinct modifiers")

	var gb_before := int(mgr.data["economy"]["golden_bones"])
	var claim1 := SimWeeklyChallenge.claim_weekly_clear(mgr, wk_a, 1798500000)
	assert(bool(claim1["success"]), "First weekly claim succeeds")
	assert(int(mgr.data["economy"]["golden_bones"]) == gb_before + SimWeeklyChallenge.REWARD_GOLDEN_BONES, "Weekly clear credited Golden Bones")

	var claim_dup := SimWeeklyChallenge.claim_weekly_clear(mgr, wk_a, 1798500100)
	assert(not bool(claim_dup["success"]) and str(claim_dup["reason"]) == "already_claimed", "Second claim in same week rejected")

	var claim_back := SimWeeklyChallenge.claim_weekly_clear(mgr, wk_next, 1798400000)
	assert(not bool(claim_back["success"]) and str(claim_back["reason"]) == "clock_rollback", "Clock rollback rejected")

	var claim_week_back := SimWeeklyChallenge.claim_weekly_clear(mgr, "2026-W01", 1798600000)
	assert(not bool(claim_week_back["success"]) and str(claim_week_back["reason"]) == "clock_rollback", "Earlier ISO week rejected")
	print("[PASS] Weekly Challenge (ISO week determinism, once-per-week claim & clock rollback) verified")

	# 4. Tutorial state machine: 5 steps, skip, persistence, replay reset
	assert(SimTutorial.is_active(mgr), "Tutorial active by default on fresh profile")
	assert(str(SimTutorial.get_current_step(mgr)["id"]) == "place_cat", "Step 0 is place_cat")
	var wrong := SimTutorial.advance_if_matches(mgr, "sell_cat")
	assert(not bool(wrong["advanced"]), "Out-of-order action does not advance tutorial")

	for step_id in ["place_cat", "start_wave", "upgrade_cat", "use_trick", "sell_cat"]:
		var adv := SimTutorial.advance_if_matches(mgr, step_id)
		assert(bool(adv["advanced"]), "Tutorial advanced on %s" % step_id)
	assert(not SimTutorial.is_active(mgr), "Tutorial inactive after all 5 steps completed")
	assert(bool(mgr.data["tutorial"]["completed"]), "Tutorial completion persisted")

	# Completing tutorial unlocks tutorial_grad achievement
	var tut_ach := SimAchievements.evaluate_and_unlock(mgr, {})
	assert(SimAchievements.is_unlocked(mgr, "tutorial_grad"), "tutorial_grad achievement unlocked")

	# Replay reset & skip
	SimTutorial.reset(mgr)
	assert(SimTutorial.is_active(mgr) and int(mgr.data["tutorial"]["step"]) == 0, "Replay tutorial resets to step 0")
	SimTutorial.skip(mgr)
	assert(not SimTutorial.is_active(mgr) and bool(mgr.data["tutorial"]["skipped"]), "Skip tutorial deactivates and persists")
	print("[PASS] Tutorial (5-step flow, skip, replay reset & achievement link) verified")

	for p in [save_path, bak_path, tmp_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	print("==================================================")
	print("   ALL ENGAGEMENT TESTS PASSED CLEANLY!           ")
	print("==================================================")
	quit(0)
