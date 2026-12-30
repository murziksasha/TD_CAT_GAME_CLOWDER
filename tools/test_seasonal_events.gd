# Headless GDScript Test for Round 5 Item 3: Seasonal Event Date Windows, Preview Override, Anti-Clock-Cheat & Reward Track
extends SceneTree

const SimSeasonalEvents = preload("res://sim/seasonal_events.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")

var _failed: bool = false

func _fail(msg: String) -> void:
	_failed = true
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	var all_events := SimSeasonalEvents.load_all_events(true)
	if all_events.is_empty():
		_fail("No seasonal events loaded from content/events/")
		return
	var ny := SimSeasonalEvents.get_event_by_id("new_year_lantern_festival")
	if ny.is_empty():
		_fail("Missing new_year_lantern_festival event")
		return
	if bool(ny.get("is_currency", true)):
		_fail("Event tokens must NOT be a currency (is_currency must be false)")

	# 1. Year-wrapping date window check (Dec 20 -> Jan 10)
	if SimSeasonalEvents.is_event_active(ny, 12, 19):
		_fail("Dec 19 should be inactive")
	if not SimSeasonalEvents.is_event_active(ny, 12, 20):
		_fail("Dec 20 should be active")
	if not SimSeasonalEvents.is_event_active(ny, 12, 31):
		_fail("Dec 31 should be active")
	if not SimSeasonalEvents.is_event_active(ny, 1, 1):
		_fail("Jan 1 should be active")
	if not SimSeasonalEvents.is_event_active(ny, 1, 10):
		_fail("Jan 10 should be active")
	if SimSeasonalEvents.is_event_active(ny, 1, 11):
		_fail("Jan 11 should be inactive")
	if SimSeasonalEvents.is_event_active(ny, 7, 15):
		_fail("July 15 should be inactive")

	# 2. Preview override outside window
	if not SimSeasonalEvents.is_event_active(ny, 7, 15, "new_year_lantern_festival"):
		_fail("Preview override should activate event outside window")

	# 3. Season key continuity across New Year boundary (Dec 2026 & Jan 2027 share season 2026)
	var sk_dec := SimSeasonalEvents.season_key_for_date(ny, 2026, 12)
	var sk_jan := SimSeasonalEvents.season_key_for_date(ny, 2027, 1)
	if sk_dec != sk_jan:
		_fail("Expected Dec 2026 and Jan 2027 to share season key: %s vs %s" % [sk_dec, sk_jan])

	# 4. Token progress, reward track claiming (Fishcoin, Cosmetics, Golden Bones), no double-claim, and anti-clock-cheat
	var tmp_save := "/tmp/clowder_test_events_save.json"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(tmp_save)
	var sm := SimSaveManager.new()
	sm.save_path_override = tmp_save
	sm.load_profile()
	var t0 := 1798600000 # Dec 2026 UTC

	var r1 := SimSeasonalEvents.record_match_tokens(sm, ny, 2026, 12, 30, t0, 20, true)
	if not bool(r1.get("ok", false)) or int(r1.get("earned", 0)) != 60:
		_fail("Expected 60 Lantern Tokens for 20 rounds + win, got " + str(r1))

	# Anti-clock-cheat: rolling clock back by 3600s must fail
	var rollback := SimSeasonalEvents.record_match_tokens(sm, ny, 2026, 12, 30, t0 - 3600, 10, false)
	if bool(rollback.get("ok", true)) or str(rollback.get("reason", "")) != "CLOCK_ROLLBACK":
		_fail("Expected CLOCK_ROLLBACK rejection on reversed clock")

	# Claim Tier 2 cosmetic (60 tokens required)
	var c2 := SimSeasonalEvents.claim_track_tier(sm, ny, 2, 2026, 12, 30, t0 + 10)
	if not bool(c2.get("ok", false)):
		_fail("Expected Tier 2 cosmetic claim to succeed: " + str(c2))
	var owned: Array = sm.data.get("economy", {}).get("owned_shop_ids", [])
	if not owned.has("hat_festive_santa_cap"):
		_fail("Expected hat_festive_santa_cap to be granted to owned_shop_ids")

	# Double-claim rejected
	var c2_dup := SimSeasonalEvents.claim_track_tier(sm, ny, 2, 2026, 12, 30, t0 + 20)
	if bool(c2_dup.get("ok", true)) or str(c2_dup.get("reason", "")) != "ALREADY_CLAIMED":
		_fail("Expected ALREADY_CLAIMED on duplicate tier claim")

	# Event challenge first-clear once per season
	var ch1 := SimSeasonalEvents.complete_event_challenge(sm, ny, 2026, 12, 30, t0 + 30)
	if not bool(ch1.get("ok", false)) or int(ch1.get("tokens", 0)) != 50:
		_fail("Expected event challenge completion to grant +50 tokens")
	var ch2 := SimSeasonalEvents.complete_event_challenge(sm, ny, 2026, 12, 30, t0 + 40)
	if bool(ch2.get("ok", true)) or str(ch2.get("reason", "")) != "ALREADY_CLEARED":
		_fail("Expected ALREADY_CLEARED on second event challenge claim")

	# Verify festive cosmetic PNG files exist
	for cid in ["hat_festive_santa_cap", "collar_winter_lantern_scarf"]:
		if not FileAccess.file_exists("res://presentation/art/cosmetics/%s.png" % cid):
			_fail("Missing festive cosmetic PNG: " + cid)

	DirAccess.remove_absolute(tmp_save)
	if _failed:
		quit(1)
		return
	print("[PASS] Seasonal Event System (New Year Lantern Festival window, preview override, anti-clock-cheat, reward track & cosmetics) verified.")
	quit(0)
