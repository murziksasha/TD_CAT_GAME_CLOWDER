extends SceneTree

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimDailyRewards = preload("res://sim/daily_rewards.gd")

func _make_isolated_mgr(tag: String) -> SimSaveManager:
	var mgr := SimSaveManager.new()
	mgr.save_path_override = "user://test_%s.json" % tag
	mgr.backup_path_override = "user://test_%s.json.bak" % tag
	mgr.tmp_path_override = "user://test_%s.json.tmp" % tag
	for p in [mgr.save_path_override, mgr.backup_path_override, mgr.tmp_path_override]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	return mgr

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: PHASE 1 DAILY REWARDS & SAVE TESTS    ")
	print("==================================================")

	var cfg := SimDailyRewards.load_config()
	assert(cfg.get("cycle_golden_bones", []).size() == 7, "7-day cycle loaded")

	# 1. Backup recovery on primary corruption & never overwriting valid .bak
	var mgr := _make_isolated_mgr("phase1_bak")
	mgr.add_fishcoin(777)
	assert(mgr.save_profile(), "First save creates primary")
	mgr.add_fishcoin(100) # 877
	assert(mgr.save_profile(), "Second save backs up 777 into .bak and writes 877 to primary")

	# Corrupt primary
	var f := FileAccess.open(mgr.save_path_override, FileAccess.WRITE)
	f.store_string("{CORRUPTED JSON!!!")
	f.close()

	var rec := _make_isolated_mgr("phase1_bak")
	# Point to same files without deleting
	rec.save_path_override = mgr.save_path_override
	rec.backup_path_override = mgr.backup_path_override
	rec.tmp_path_override = mgr.tmp_path_override
	# Actually test directly on a fresh instance with same paths
	var rec2 := SimSaveManager.new()
	rec2.save_path_override = "user://test_phase1_bak.json"
	rec2.backup_path_override = "user://test_phase1_bak.json.bak"
	rec2.tmp_path_override = "user://test_phase1_bak.json.tmp"
	# Recreate files since _make_isolated_mgr deleted them
	mgr.data = mgr.get_default_profile()
	mgr.add_fishcoin(777)
	assert(mgr.save_profile())
	mgr.add_fishcoin(100)
	assert(mgr.save_profile())
	var f2 := FileAccess.open(mgr.save_path_override, FileAccess.WRITE)
	f2.store_string("{CORRUPTED JSON!!!")
	f2.close()

	assert(rec2.load_profile(), "Backup recovery must succeed when primary is corrupt")
	assert(rec2.last_load_source == "backup", "Must restore from backup")
	assert(int(rec2.data["economy"]["fishcoin"]) == 777, "Restored fishcoin from valid .bak")
	print("[PASS] Backup .bak recovery on primary corruption verified")

	# 2. Nested schema migration preserves existing player data
	var old_payload := {"account": {"level": 7}, "economy": {"fishcoin": 321}}
	var migrated := rec2._migrate_profile_schema(old_payload)
	assert(int(migrated["account"]["level"]) == 7, "Existing nested field preserved")
	assert(int(migrated["economy"]["fishcoin"]) == 321, "Existing fishcoin preserved")
	assert(migrated.has("daily_rewards") and migrated["daily_rewards"].has("freezes"), "Missing nested daily_rewards added")
	assert(migrated.has("equipped_cosmetics") and migrated["equipped_cosmetics"].has("global"), "Missing equipped_cosmetics added")
	print("[PASS] Explicit nested schema migration verified")

	# 3. Cosmetic equip / unequip ownership check & persistence
	var cmgr := _make_isolated_mgr("phase1_cos")
	var fail_eq := cmgr.equip_cosmetic("pip_red_collar", "collar", "pip")
	assert(not bool(fail_eq["success"]), "Cannot equip unowned cosmetic")
	cmgr.add_fishcoin(100)
	assert(cmgr.buy_shop_item("pip_red_collar", 80, false))
	var ok_eq := cmgr.equip_cosmetic("pip_red_collar", "collar", "pip")
	assert(bool(ok_eq["success"]), "Can equip owned cosmetic")
	assert(cmgr.is_cosmetic_equipped("pip_red_collar", "collar", "pip"))
	var un_eq := cmgr.equip_cosmetic("", "collar", "pip")
	assert(bool(un_eq["success"]) and not cmgr.is_cosmetic_equipped("pip_red_collar", "collar", "pip"))
	print("[PASS] Cosmetic equip/unequip and ownership validation verified")

	# 4. Map unlock enforcement preserves already-cleared maps
	assert(cmgr.is_map_playable("sunny_gutter"), "Starter map always playable")
	assert(not cmgr.is_map_playable("canal_night"), "Locked map is not playable")
	cmgr.data["medals"]["canal_night"] = {"sunny": true}
	assert(cmgr.is_map_playable("canal_night"), "Already-cleared map remains playable even if not in unlocked_maps")
	print("[PASS] Map unlock enforcement & cleared-map preservation verified")

	# 5. Daily Play Rewards: 7-day cycle [1,1,2,1,2,2,5], 5-round eligibility, freeze, reset, clock rollback, atomic rollback, 28-day milestone
	var dmgr := _make_isolated_mgr("phase1_daily")
	var day0_ts := 20816 * 86400 + 3600 # UTC day 20816, 01:00 UTC

	# Not eligible before playing 5 rounds
	var early := SimDailyRewards.claim_daily_reward(dmgr, day0_ts, cfg)
	assert(not bool(early["success"]) and early["reason"] == "not_eligible", "Must complete 5 rounds or daily challenge first")

	# Play 4 rounds -> still not eligible; 5th round -> eligible
	SimDailyRewards.record_round_completed(dmgr, day0_ts, 4, cfg)
	assert(not bool(SimDailyRewards.get_status(dmgr, day0_ts, cfg)["eligible"]))
	SimDailyRewards.record_round_completed(dmgr, day0_ts, 1, cfg)
	assert(bool(SimDailyRewards.get_status(dmgr, day0_ts, cfg)["eligible"]))

	# Atomic rollback on save failure
	dmgr.simulate_save_failure = true
	var bones_before_fail := int(dmgr.data["economy"]["golden_bones"])
	var fail_claim := SimDailyRewards.claim_daily_reward(dmgr, day0_ts, cfg)
	assert(not bool(fail_claim["success"]) and fail_claim["reason"] == "save_failed")
	assert(int(dmgr.data["economy"]["golden_bones"]) == bones_before_fail, "Golden bones rolled back on save failure")
	assert(int(dmgr.data["daily_rewards"]["last_claim_day"]) == -1, "last_claim_day rolled back on save failure")
	dmgr.simulate_save_failure = false

	# Claim 7 consecutive days: payouts 1,1,2,1,2,2,5 (total = 14) + 1 streak freeze earned on day 7
	var expected := [1, 1, 2, 1, 2, 2, 5]
	var total_bones := 0
	for d in range(7):
		var ts := day0_ts + d * 86400
		if d > 0:
			SimDailyRewards.record_round_completed(dmgr, ts, 5, cfg)
		var c := SimDailyRewards.claim_daily_reward(dmgr, ts, cfg)
		assert(bool(c["success"]), "Day %d claim succeeds" % (d + 1))
		assert(int(c["golden_bones"]) == expected[d], "Day %d payout matches %d" % [d + 1, expected[d]])
		total_bones += int(c["golden_bones"])
	assert(total_bones == 14, "7-day cycle totals 14 Golden Bones")
	assert(int(dmgr.data["daily_rewards"]["freezes"]) == 1, "Earned 1 streak freeze after 7-day streak")

	# Clock rollback refused
	var back_ts := day0_ts + 5 * 86400
	var rb := SimDailyRewards.claim_daily_reward(dmgr, back_ts, cfg)
	assert(not bool(rb["success"]) and rb["reason"] == "clock_rollback", "Clock rollback must be refused")

	# Skip 1 day (day 7 missed, claim on day 8): freeze consumed, streak continues to 8, no backlog granted!
	var day8_ts := day0_ts + 8 * 86400
	SimDailyRewards.record_daily_challenge_completed(dmgr, day8_ts, cfg) # challenge eligibility!
	var freeze_claim := SimDailyRewards.claim_daily_reward(dmgr, day8_ts, cfg)
	assert(bool(freeze_claim["success"]) and int(freeze_claim["freezes_used"]) == 1, "1 missed day uses 1 freeze")
	assert(int(freeze_claim["streak"]) == 8, "Streak preserved at 8 via freeze")
	assert(int(freeze_claim["golden_bones"]) == 1, "No backlog granted for missed day")

	# Skip 3 days with 0 freezes left: streak resets to 1, Golden Bones kept!
	var bones_before_reset := int(dmgr.data["economy"]["golden_bones"])
	var day12_ts := day0_ts + 12 * 86400
	SimDailyRewards.record_round_completed(dmgr, day12_ts, 5, cfg)
	var reset_claim := SimDailyRewards.claim_daily_reward(dmgr, day12_ts, cfg)
	assert(bool(reset_claim["success"]) and bool(reset_claim["streak_reset"]), "Missing beyond freezes resets streak")
	assert(int(reset_claim["streak"]) == 1, "Reset streak restarts at 1")
	assert(int(dmgr.data["economy"]["golden_bones"]) == bones_before_reset + 1, "All previously earned Golden Bones kept")

	# 28-day milestone cosmetic
	dmgr.data["daily_rewards"]["total_claims"] = 27
	var day13_ts := day0_ts + 13 * 86400
	SimDailyRewards.record_round_completed(dmgr, day13_ts, 5, cfg)
	var m_claim := SimDailyRewards.claim_daily_reward(dmgr, day13_ts, cfg)
	assert(bool(m_claim["success"]) and str(m_claim["milestone_cosmetic"]) == "hat_crown_milestone", "28th claim grants milestone cosmetic")
	assert(dmgr.is_item_owned("hat_crown_milestone"), "Milestone cosmetic added to owned_shop_ids")
	print("[PASS] Daily Play Rewards (7-day cycle, freeze, reset, rollback, atomic save, 28-day milestone) verified")

	# Cleanup temp files
	for tag in ["phase1_bak", "phase1_cos", "phase1_daily"]:
		for ext in ["", ".bak", ".tmp"]:
			var p := "user://test_%s.json%s" % [tag, ext]
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)

	print("==================================================")
	print("   ALL PHASE 1 TESTS PASSED CLEANLY!              ")
	print("==================================================")
	quit(0)
