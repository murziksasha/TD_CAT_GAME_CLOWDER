extends SceneTree

const SimDailySeededRun = preload("res://sim/daily_seeded_run.gd")

var _failed := false

func _fail(msg: String) -> void:
	_failed = true
	push_error("DAILY SEEDED RUN TEST FAILED: " + msg)
	printerr("FAIL: " + msg)
	quit(1)

func _init() -> void:
	print("Running Round 6 Daily Seeded Run headless tests...")

	# 1. Deterministic shared seed & config per UTC day
	var cfg1 := SimDailySeededRun.get_daily_config("2026-12-31")
	var cfg2 := SimDailySeededRun.get_daily_config("2026-12-31")
	var cfg_next := SimDailySeededRun.get_daily_config("2027-01-01")
	if JSON.stringify(cfg1) != JSON.stringify(cfg2):
		_fail("Same UTC date must produce identical daily config")
	if int(cfg1["seed"]) == int(cfg_next["seed"]):
		_fail("Different UTC dates should produce different seeds")
	if (cfg1["cat_pool"] as Array).size() != 5:
		_fail("Expected fixed 5-cat pool")

	# 2. One scored attempt per day + unlimited practice
	var st := SimDailySeededRun.default_state()
	var leaks: Array = [0, 0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0]
	var r1 := SimDailySeededRun.record_attempt(st, "2026-12-31", {
		"waves_cleared": 18, "lives_left": 17, "leaks_per_wave": leaks, "victory": true
	}, false)
	if not bool(r1["ok"]) or not bool(r1["scored"]) or int(r1["streak"]) != 1:
		_fail("First scored attempt failed: " + str(r1))
	var orig_score := int(r1["record"]["score"])

	# Second attempt same day is treated as practice and cannot overwrite scored result
	var r2 := SimDailySeededRun.record_attempt(st, "2026-12-31", {
		"waves_cleared": 18, "lives_left": 20, "leaks_per_wave": [], "victory": true
	}, false)
	if bool(r2["scored"]) or int(st["history"]["2026-12-31"]["score"]) != orig_score:
		_fail("Second attempt on same day must not overwrite scored result")

	# Practice attempt increments practice_attempts
	var rp := SimDailySeededRun.record_attempt(st, "2026-12-31", {"waves_cleared": 10}, true)
	if bool(rp["scored"]) or int(rp["practice_attempts"]) != 2:
		_fail("Practice attempt count mismatch: " + str(rp))

	# 3. Anti-clock-cheat: backward date refused for scored attempt
	var r_back := SimDailySeededRun.record_attempt(st, "2026-12-30", {"waves_cleared": 18, "victory": true}, false)
	if bool(r_back["ok"]) or str(r_back.get("reason", "")) != "clock_tampered":
		_fail("Backward date should be rejected: " + str(r_back))

	# 4. Consecutive day streak increments, gap resets to 1
	var r_day2 := SimDailySeededRun.record_attempt(st, "2027-01-01", {
		"waves_cleared": 18, "lives_left": 20, "leaks_per_wave": [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0], "victory": true
	}, false)
	if int(r_day2["streak"]) != 2 or int(st["best_streak"]) != 2:
		_fail("Consecutive day streak should be 2: " + str(r_day2))
	var r_gap := SimDailySeededRun.record_attempt(st, "2027-01-04", {
		"waves_cleared": 12, "lives_left": 0, "leaks_per_wave": [0,0,0,0,0,0,0,0,0,0,0,5], "victory": false
	}, false)
	if int(r_gap["streak"]) != 1 or int(st["best_streak"]) != 2:
		_fail("Streak after gap should reset to 1 while keeping best_streak=2")

	# 5. Wordle-style share text format
	var share := SimDailySeededRun.build_share_text("2026-12-31", cfg1, st["history"]["2026-12-31"])
	if not share.contains("Clowder Daily Run 2026-12-31") or not share.contains("🟩") or not share.contains("🟨") or not share.contains("⭐"):
		_fail("Share text missing required Wordle format elements:
" + share)

	# 6. Calendar month history
	var cal := SimDailySeededRun.get_calendar_month(st, 2027, 1)
	if cal.size() != 31 or not bool(cal[0]["played"]) or bool(cal[1]["played"]) or not bool(cal[3]["played"]):
		_fail("Calendar month history mismatch")

	print("[PASS] Daily Seeded Run tests passed (deterministic seed, 1/day scored rule, streak, Wordle share)")
	if not _failed:
		quit(0)
