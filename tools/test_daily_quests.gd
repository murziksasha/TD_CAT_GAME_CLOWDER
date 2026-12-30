# Headless GDScript Test for Round 5 Item 5: Daily Quests Seeding, Reroll, Progress, Rewards & Save Migration
extends SceneTree

const SimDailyQuests = preload("res://sim/daily_quests.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")

var _failed: bool = false

func _fail(msg: String) -> void:
	_failed = true
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	# 1. Deterministic UTC date seeding (same date = identical 3 unique quests; different date = different set)
	var q_a1 := SimDailyQuests.generate_quests_for_date("2026-12-30")
	var q_a2 := SimDailyQuests.generate_quests_for_date("2026-12-30")
	var q_b := SimDailyQuests.generate_quests_for_date("2026-12-31")
	if q_a1.size() != 3:
		_fail("Expected 3 daily quests, got %d" % q_a1.size())
	var ids_a1 := [q_a1[0]["id"], q_a1[1]["id"], q_a1[2]["id"]]
	var ids_a2 := [q_a2[0]["id"], q_a2[1]["id"], q_a2[2]["id"]]
	var ids_b := [q_b[0]["id"], q_b[1]["id"], q_b[2]["id"]]
	if ids_a1 != ids_a2:
		_fail("Same UTC date must produce identical quests: %s vs %s" % [str(ids_a1), str(ids_a2)])
	if ids_a1[0] == ids_a1[1] or ids_a1[1] == ids_a1[2] or ids_a1[0] == ids_a1[2]:
		_fail("Daily quests must be 3 distinct quests: " + str(ids_a1))
	if ids_a1 == ids_b:
		_fail("Different UTC dates should roll a different quest set")

	# 2. Save migration, reroll limit (1/day), progress tracking, claiming & 3/3 Golden Bone bonus
	var tmp_save := "/tmp/clowder_test_dq_save.json"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(tmp_save)
	var sm := SimSaveManager.new()
	sm.save_path_override = tmp_save
	sm.load_profile()
	# Simulate legacy save missing daily_quests block
	sm.data.erase("daily_quests")
	var dq := SimDailyQuests.ensure_today_quests(sm, "2026-12-30")
	if (dq.get("slots", []) as Array).size() != 3:
		_fail("Migration/ensure_today_quests failed to create 3 slots")

	var old_id := str(dq["slots"][0]["id"])
	var rr1 := SimDailyQuests.reroll_quest(sm, 0, "2026-12-30")
	if not bool(rr1.get("ok", false)) or str(rr1["new_quest"]["id"]) == old_id:
		_fail("First reroll failed or returned same quest")
	var rr2 := SimDailyQuests.reroll_quest(sm, 1, "2026-12-30")
	if bool(rr2.get("ok", true)) or str(rr2.get("reason", "")) != "NO_REROLLS_LEFT":
		_fail("Second reroll on same day should be rejected with NO_REROLLS_LEFT")

	# Feed match events to complete all 3 active quests
	var slots: Array = sm.data["daily_quests"]["slots"]
	var ev := {}
	for s in slots:
		ev[str(s["event_key"])] = int(s["target"])
	var updated := SimDailyQuests.apply_match_events(sm, "2026-12-30", ev)
	if updated != 3:
		_fail("Expected 3 quests updated by match events, got %d" % updated)

	# Claim all 3 quests & check Fishcoin + no double-claim
	var fc_before := int(sm.data["economy"]["fishcoin"])
	for i in range(3):
		var c := SimDailyQuests.claim_quest(sm, i, "2026-12-30")
		if not bool(c.get("ok", false)):
			_fail("Claiming completed quest %d failed: %s" % [i, str(c)])
	if int(sm.data["economy"]["fishcoin"]) <= fc_before:
		_fail("Fishcoin did not increase after claiming quests")
	var c_dup := SimDailyQuests.claim_quest(sm, 0, "2026-12-30")
	if bool(c_dup.get("ok", true)) or str(c_dup.get("reason", "")) != "ALREADY_CLAIMED":
		_fail("Duplicate quest claim should be rejected")

	# Claim 3/3 Golden Bone bonus once
	var gb_before := int(sm.data["economy"]["golden_bones"])
	var b1 := SimDailyQuests.claim_all_complete_bonus(sm, "2026-12-30")
	if not bool(b1.get("ok", false)) or int(sm.data["economy"]["golden_bones"]) != gb_before + 1:
		_fail("3/3 Golden Bone bonus failed: " + str(b1))
	var b2 := SimDailyQuests.claim_all_complete_bonus(sm, "2026-12-30")
	if bool(b2.get("ok", true)) or str(b2.get("reason", "")) != "ALREADY_CLAIMED":
		_fail("Duplicate 3/3 bonus should be rejected")

	DirAccess.remove_absolute(tmp_save)
	if _failed:
		quit(1)
		return
	print("[PASS] Daily Quests (deterministic UTC seeding, 1/day reroll, event progress, rewards & save migration) verified.")
	quit(0)
