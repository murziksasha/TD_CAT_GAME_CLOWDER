class_name SimDailySeededRun
extends RefCounted

const MAP_POOL: Array[String] = [
	"sunny_gutter", "welcome_bridge", "puddle_court", "stall_row",
	"rooftop_crossing", "salt_steps", "spice_arcade", "weigh_house",
	"harbor_docks", "winter_rooftops", "sewer_sluiceways", "the_warren"
]
const MODIFIER_POOL: Array[String] = [
	"swift_mice", "armored_coats", "tight_budget", "early_boss",
	"double_bounty", "foggy_alley", "bargain_cats", "iron_march"
]
const CAT_POOL: Array[String] = [
	"pip", "nibs", "pudding", "biscuit", "sable", "nim",
	"goldie", "miso", "marlow", "bub", "honey", "cinder", "vesper"
]
const TOTAL_WAVES: int = 18
const FIXED_POOL_SIZE: int = 5


static func default_state() -> Dictionary:
	return {
		"schema_version": 1,
		"history": {},
		"current_streak": 0,
		"best_streak": 0,
		"last_scored_date": ""
	}


static func seed_for_date(utc_date: String) -> int:
	var h: int = 2166136261
	var s := "clowder_daily_run_v1:" + utc_date
	for i in range(s.length()):
		h = int(((h ^ s.unicode_at(i)) * 16777619) & 0x7FFFFFFF)
	return h if h != 0 else 1


static func get_daily_config(utc_date: String) -> Dictionary:
	var s := seed_for_date(utc_date)
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var map_id: String = MAP_POOL[rng.randi() % MAP_POOL.size()]
	var mods := MODIFIER_POOL.duplicate()
	_shuffle(mods, rng)
	var mod_count: int = 1 + (rng.randi() % 2)
	var chosen_mods: Array = mods.slice(0, mod_count)
	var cats := CAT_POOL.duplicate()
	_shuffle(cats, rng)
	var chosen_cats: Array = cats.slice(0, FIXED_POOL_SIZE)
	chosen_cats.sort()
	return {
		"date": utc_date,
		"seed": s,
		"map_id": map_id,
		"modifiers": chosen_mods,
		"cat_pool": chosen_cats,
		"total_waves": TOTAL_WAVES
	}


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _parse_date_days(utc_date: String) -> int:
	var parts := utc_date.split("-")
	if parts.size() != 3:
		return -1
	var y := int(parts[0])
	var m := int(parts[1])
	var d := int(parts[2])
	if y < 2020 or m < 1 or m > 12 or d < 1 or d > 31:
		return -1
	# Howard Hinnant civil-from-days algorithm (pure integer, deterministic)
	var yr := y - (1 if m <= 2 else 0)
	var era := int(yr / 400)
	var yoe := yr - era * 400
	var doy := int((153 * (m + (9 if m <= 2 else -3)) + 2) / 5) + d - 1
	var doe := yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
	return era * 146097 + doe


static func can_submit_scored(state: Dictionary, utc_date: String) -> Dictionary:
	var hist: Dictionary = state.get("history", {})
	var last_date := str(state.get("last_scored_date", ""))
	if not last_date.is_empty():
		var cur_d := _parse_date_days(utc_date)
		var last_d := _parse_date_days(last_date)
		if cur_d < last_d:
			return {"allowed": false, "reason": "clock_tampered"}
	if hist.has(utc_date) and bool(hist[utc_date].get("scored_done", false)):
		return {"allowed": false, "reason": "already_scored_today"}
	return {"allowed": true, "reason": "ok"}


static func compute_score(waves_cleared: int, lives_left: int, stars: int, total_leaks: int) -> int:
	var raw: int = waves_cleared * 100 + lives_left * 10 + stars * 250 - total_leaks * 15
	return maxi(0, raw)


static func record_attempt(state: Dictionary, utc_date: String, result: Dictionary, is_practice: bool = false) -> Dictionary:
	var hist: Dictionary = state.get("history", {})
	var check := can_submit_scored(state, utc_date)
	if is_practice or not bool(check["allowed"]):
		if not is_practice and str(check["reason"]) == "clock_tampered":
			return {"ok": false, "reason": "clock_tampered", "scored": false}
		var entry: Dictionary = hist.get(utc_date, {
			"scored_done": false,
			"practice_attempts": 0
		})
		entry["practice_attempts"] = int(entry.get("practice_attempts", 0)) + 1
		hist[utc_date] = entry
		state["history"] = hist
		return {
			"ok": true,
			"scored": false,
			"practice_attempts": int(entry["practice_attempts"]),
			"fishcoin_reward": 0
		}

	var waves_cleared: int = clampi(int(result.get("waves_cleared", 0)), 0, TOTAL_WAVES)
	var lives_left: int = maxi(0, int(result.get("lives_left", 0)))
	var leaks_arr: Array = result.get("leaks_per_wave", [])
	var total_leaks: int = 0
	for lk in leaks_arr:
		total_leaks += maxi(0, int(lk))
	var victory: bool = bool(result.get("victory", waves_cleared >= TOTAL_WAVES and lives_left > 0))
	var stars: int = 0
	if victory:
		stars = 3 if total_leaks == 0 else (2 if total_leaks <= 5 else 1)
	var score: int = compute_score(waves_cleared, lives_left, stars, total_leaks)

	# Update streak
	var last_date := str(state.get("last_scored_date", ""))
	var cur_days := _parse_date_days(utc_date)
	var last_days := _parse_date_days(last_date) if not last_date.is_empty() else -999
	var streak: int = int(state.get("current_streak", 0))
	if last_days == cur_days - 1:
		streak += 1
	else:
		streak = 1
	state["current_streak"] = streak
	state["best_streak"] = maxi(int(state.get("best_streak", 0)), streak)
	state["last_scored_date"] = utc_date

	var prev_practice: int = int(hist.get(utc_date, {}).get("practice_attempts", 0))
	var rec := {
		"scored_done": true,
		"date": utc_date,
		"score": score,
		"stars": stars,
		"waves_cleared": waves_cleared,
		"total_waves": TOTAL_WAVES,
		"total_leaks": total_leaks,
		"leaks_per_wave": leaks_arr.duplicate(),
		"victory": victory,
		"practice_attempts": prev_practice
	}
	hist[utc_date] = rec
	state["history"] = hist
	var fc_reward: int = mini(75, 25 + stars * 15) if victory else mini(20, waves_cleared)
	return {
		"ok": true,
		"scored": true,
		"record": rec,
		"streak": streak,
		"fishcoin_reward": fc_reward
	}


static func build_share_text(utc_date: String, config: Dictionary, record: Dictionary) -> String:
	var map_id := str(config.get("map_id", "sunny_gutter"))
	var score := int(record.get("score", 0))
	var stars := clampi(int(record.get("stars", 0)), 0, 3)
	var waves_cleared := clampi(int(record.get("waves_cleared", 0)), 0, TOTAL_WAVES)
	var total_waves := int(record.get("total_waves", TOTAL_WAVES))
	var leaks_arr: Array = record.get("leaks_per_wave", [])
	var total_leaks := int(record.get("total_leaks", 0))

	var star_str := ""
	for _s in range(stars):
		star_str += "⭐"
	if star_str.is_empty():
		star_str = "☆"

	var cells: Array[String] = []
	for w in range(total_waves):
		if w >= waves_cleared:
			cells.append("⬛")
		else:
			var lk: int = int(leaks_arr[w]) if w < leaks_arr.size() else 0
			if lk <= 0:
				cells.append("🟩")
			elif lk <= 3:
				cells.append("🟨")
			else:
				cells.append("🟥")

	var rows: Array[String] = []
	for i in range(0, cells.size(), 6):
		var row_str := ""
		for j in range(i, mini(i + 6, cells.size())):
			row_str += cells[j]
		rows.append(row_str)

	return "Clowder Daily Run %s
Map: %s | Score: %d | %s
%s
Leaks: %d | Waves: %d/%d" % [
		utc_date,
		map_id,
		score,
		star_str,
		"
".join(rows),
		total_leaks,
		waves_cleared,
		total_waves
	]


static func get_calendar_month(state: Dictionary, year: int, month: int) -> Array:
	var hist: Dictionary = state.get("history", {})
	var prefix := "%04d-%02d-" % [year, month]
	var out: Array = []
	for d in range(1, 32):
		var key := "%s%02d" % [prefix, d]
		if hist.has(key) and bool(hist[key].get("scored_done", false)):
			var rec: Dictionary = hist[key]
			out.append({
				"date": key,
				"day": d,
				"played": true,
				"victory": bool(rec.get("victory", false)),
				"stars": int(rec.get("stars", 0)),
				"score": int(rec.get("score", 0))
			})
		else:
			out.append({"date": key, "day": d, "played": false, "victory": false, "stars": 0, "score": 0})
	return out
