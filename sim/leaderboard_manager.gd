# Clowder: Alley Siege - Leaderboard & Rating Database Manager
class_name SimLeaderboardManager
extends RefCounted

const SimBossRush = preload("res://sim/boss_rush.gd")

const SAVE_PATH: String = "user://leaderboards.json"
const SALT: String = "clowder_whiskers_deterministic_salt_v1"

var entries: Array[Dictionary] = []
var endless_records: Dictionary = {}
var coop_records: Array[Dictionary] = []
var boss_rush_records: Array[Dictionary] = [] # map_id -> Array[Dictionary]
var save_path_override: String = ""

func _init() -> void:
	load_leaderboard()

static func calculate_score(rounds_cleared: int, max_rounds: int, remaining_lives: int, peak_kibble: int, won: bool, mode: int, difficulty: String, clean_sheet: bool) -> int:
	var mode_mults = {
		0: 1.0,  # SUNNY
		1: 1.5,  # ALLEY
		2: 2.0,  # NIGHT
		3: 3.0,  # LAST_WHISKER
		4: 4.0   # BARE_PAW
	}
	var diff_mults = {
		"beginner": 1.0,
		"beginner_plus": 1.15,
		"intermediate": 1.35,
		"advanced": 1.6,
		"expert": 2.0
	}
	var m_mult: float = mode_mults.get(mode, 1.0)
	var d_mult: float = diff_mults.get(difficulty.to_lower(), 1.0)

	var base_score: float = float(rounds_cleared) * 120.0
	base_score += float(remaining_lives) * 15.0
	base_score += float(peak_kibble) * 0.1
	if won:
		base_score += 1000.0
	if clean_sheet:
		base_score += 500.0

	return int(round(base_score * m_mult * d_mult))

func get_default_database() -> Array[Dictionary]:
	var authentic_rivals = [
		{"name": "Baron_Salt", "hero": "baron", "map": "grand_bazaar", "diff": "advanced", "mode": 4, "wave": 100, "won": true, "score": 98500, "date": "2026-10-12"},
		{"name": "Mittens_Protector", "hero": "mittens", "map": "the_warren", "diff": "expert", "mode": 3, "wave": 100, "won": true, "score": 94200, "date": "2026-10-15"},
		{"name": "Duchess_AlleyQueen", "hero": "duchess", "map": "night_onion", "diff": "advanced", "mode": 4, "wave": 100, "won": true, "score": 91800, "date": "2026-10-18"},
		{"name": "SisterPebble_Zen", "hero": "pebble", "map": "canal_night", "diff": "advanced", "mode": 4, "wave": 100, "won": true, "score": 88400, "date": "2026-10-20"},
		{"name": "Clowder_GrandMaster", "hero": "mittens", "map": "fishmarket_maze", "diff": "advanced", "mode": 3, "wave": 100, "won": true, "score": 85600, "date": "2026-10-22"},
		{"name": "FishMarket_Watcher", "hero": "baron", "map": "twin_gutters", "diff": "intermediate", "mode": 4, "wave": 100, "won": true, "score": 82900, "date": "2026-10-25"},
		{"name": "Whiskers_Vindicator", "hero": "duchess", "map": "basket_bridge", "diff": "intermediate", "mode": 4, "wave": 100, "won": true, "score": 79500, "date": "2026-10-27"},
		{"name": "AlleyProwler_99", "hero": "mittens", "map": "rooftop_crossing", "diff": "intermediate", "mode": 3, "wave": 98, "won": false, "score": 76200, "date": "2026-10-29"},
		{"name": "ShadowCatcher", "hero": "pebble", "map": "canopy_cross", "diff": "intermediate", "mode": 4, "wave": 100, "won": true, "score": 74100, "date": "2026-10-30"},
		{"name": "Tuna_Tycoon", "hero": "baron", "map": "two_purse_lane", "diff": "advanced", "mode": 2, "wave": 80, "won": true, "score": 71800, "date": "2026-11-01"},
		{"name": "VelvetPaw", "hero": "mittens", "map": "copper_scale", "diff": "intermediate", "mode": 3, "wave": 95, "won": false, "score": 69300, "date": "2026-11-02"},
		{"name": "CobbleRunner", "hero": "duchess", "map": "welcome_bridge", "diff": "intermediate", "mode": 4, "wave": 100, "won": true, "score": 67400, "date": "2026-11-03"},
		{"name": "MidnightCat", "hero": "mittens", "map": "chimney_step", "diff": "intermediate", "mode": 3, "wave": 92, "won": false, "score": 65200, "date": "2026-11-04"},
		{"name": "GutterSniper", "hero": "baron", "map": "sunny_gutter", "diff": "beginner", "mode": 4, "wave": 100, "won": true, "score": 63800, "date": "2026-11-05"},
		{"name": "AlleyKeeper_Prime", "hero": "pebble", "map": "stall_row", "diff": "beginner_plus", "mode": 4, "wave": 100, "won": true, "score": 62100, "date": "2026-11-05"},
		{"name": "Fishbone_Fighter", "hero": "mittens", "map": "fishbone_straight", "diff": "beginner", "mode": 4, "wave": 100, "won": true, "score": 59800, "date": "2026-11-06"},
		{"name": "SackCorner_Boss", "hero": "duchess", "map": "sack_corner", "diff": "beginner_plus", "mode": 3, "wave": 90, "won": false, "score": 57900, "date": "2026-11-06"},
		{"name": "HerringGuard", "hero": "baron", "map": "herring_square", "diff": "beginner_plus", "mode": 3, "wave": 88, "won": false, "score": 55400, "date": "2026-11-07"},
		{"name": "Lantern_Lookout", "hero": "pebble", "map": "lantern_stoop", "diff": "beginner", "mode": 3, "wave": 85, "won": false, "score": 53200, "date": "2026-11-07"},
		{"name": "PuddleJumper", "hero": "mittens", "map": "puddle_court", "diff": "beginner_plus", "mode": 2, "wave": 80, "won": true, "score": 51000, "date": "2026-11-08"},
		{"name": "Crabapple_Cat", "hero": "duchess", "map": "crabapple_bend", "diff": "beginner", "mode": 3, "wave": 82, "won": false, "score": 48900, "date": "2026-11-08"},
		{"name": "SpiceMercenary", "hero": "baron", "map": "spice_arcade", "diff": "beginner_plus", "mode": 2, "wave": 80, "won": true, "score": 46800, "date": "2026-11-09"},
		{"name": "MarketStroller", "hero": "pebble", "map": "market_lane", "diff": "beginner_plus", "mode": 2, "wave": 80, "won": true, "score": 44500, "date": "2026-11-09"},
		{"name": "MorningHerald", "hero": "mittens", "map": "morning_arch", "diff": "beginner", "mode": 2, "wave": 80, "won": true, "score": 42100, "date": "2026-11-10"},
		{"name": "FigTwine_Trader", "hero": "duchess", "map": "fig_and_twine", "diff": "beginner_plus", "mode": 1, "wave": 60, "won": true, "score": 39500, "date": "2026-11-10"},
		{"name": "WeighHouse_Scale", "hero": "baron", "map": "weigh_house", "diff": "intermediate", "mode": 1, "wave": 60, "won": true, "score": 37200, "date": "2026-11-11"},
		{"name": "SunnyDay_Defender", "hero": "mittens", "map": "sunny_gutter", "diff": "beginner", "mode": 0, "wave": 40, "won": true, "score": 35100, "date": "2026-11-11"},
		{"name": "NoviceWhisker", "hero": "mittens", "map": "lantern_stoop", "diff": "beginner", "mode": 0, "wave": 40, "won": true, "score": 31200, "date": "2026-11-12"}
	]

	var result: Array[Dictionary] = []
	for r in authentic_rivals:
		var d = r.duplicate()
		d["is_local_player"] = false
		result.append(d)

	# Generate filler authentic records to make a rich Top 100 ladder
	var heroes = ["mittens", "duchess", "baron", "pebble"]
	var maps = ["sunny_gutter", "twin_gutters", "grand_bazaar", "lantern_stoop", "market_lane", "rooftop_crossing"]
	var diffs = ["beginner", "beginner_plus", "intermediate", "advanced", "expert"]
	for i in range(result.size(), 100):
		var rank_val = 100 - i
		var score_val = 1500 + rank_val * 380 + (i % 5) * 45
		result.append({
			"name": "Keeper_%03d" % (i + 1),
			"hero": heroes[i % heroes.size()],
			"map": maps[i % maps.size()],
			"diff": diffs[i % diffs.size()],
			"mode": i % 5,
			"wave": 40 + (i % 61),
			"won": (i % 3) != 0,
			"score": score_val,
			"date": "2026-11-1%02d" % (1 + (i % 4)),
			"is_local_player": false
		})

	result.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	return result

func _lb_path() -> String:
	return save_path_override if not save_path_override.is_empty() else SAVE_PATH

func load_leaderboard() -> bool:
	var path := _lb_path()
	if not FileAccess.file_exists(path):
		entries = get_default_database()
		save_leaderboard()
		return true

	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		entries = get_default_database()
		return false

	var content = file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(content)
	if parsed == null or not (parsed is Dictionary):
		entries = get_default_database()
		return false

	var payload: Array = parsed.get("payload", [])
	entries.clear()
	endless_records.clear()
	var raw_coop = parsed.get("coop_records", [])
	if raw_coop is Array:
		coop_records.clear()
		for cr in raw_coop:
			if cr is Dictionary:
				coop_records.append(cr)
	var raw_br = parsed.get("boss_rush_records", [])
	if raw_br is Array:
		boss_rush_records.clear()
		for br in raw_br:
			if br is Dictionary:
				boss_rush_records.append(br)
	var raw_endless = parsed.get("endless_records", {})
	if raw_endless is Dictionary:
		for mk in raw_endless.keys():
			if raw_endless[mk] is Array:
				endless_records[str(mk)] = (raw_endless[mk] as Array).duplicate(true)
	for item in payload:
		if item is Dictionary:
			entries.append(item)

	if entries.is_empty():
		entries = get_default_database()
		save_leaderboard()
		return true

	entries.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	return true

func save_leaderboard() -> bool:
	entries.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	if entries.size() > 100:
		entries = entries.slice(0, 100)

	var payload_json = JSON.stringify(entries)
	var checksum = (payload_json + SALT).sha256_text()

	var envelope = {
		"version": 2,
		"checksum": checksum,
		"payload": entries,
		"endless_records": endless_records,
		"coop_records": coop_records,
		"boss_rush_records": boss_rush_records
	}

	var file = FileAccess.open(_lb_path(), FileAccess.WRITE)
	if not file:
		return false

	file.store_string(JSON.stringify(envelope, "  "))
	file.close()
	return true

func record_match(
	player_name: String,
	map_id: String,
	difficulty: String,
	mode: int,
	rounds_cleared: int,
	max_rounds: int,
	remaining_lives: int,
	peak_kibble: int,
	won: bool,
	hero_id: String,
	clean_sheet: bool
) -> Dictionary:
	var final_score = calculate_score(rounds_cleared, max_rounds, remaining_lives, peak_kibble, won, mode, difficulty, clean_sheet)
	var current_date = "2026-11-14"

	var entry = {
		"name": player_name if player_name != "" else "AlleyKeeper",
		"hero": hero_id if hero_id != "" else "mittens",
		"map": map_id,
		"diff": difficulty,
		"mode": mode,
		"wave": rounds_cleared,
		"won": won,
		"score": final_score,
		"date": current_date,
		"is_local_player": true
	}

	entries.append(entry)
	entries.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))

	var rank = -1
	for i in range(entries.size()):
		if entries[i] == entry:
			rank = i + 1
			break

	save_leaderboard()

	return {
		"score": final_score,
		"rank": rank,
		"in_top_100": rank > 0 and rank <= 100
	}

func get_top_100(map_filter: String = "", mode_filter: int = -1) -> Array[Dictionary]:
	var filtered: Array[Dictionary] = []
	for item in entries:
		if map_filter != "" and item.get("map", "") != map_filter:
			continue
		if mode_filter >= 0 and int(item.get("mode", 0)) != mode_filter:
			continue
		filtered.append(item)

	filtered.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	if filtered.size() > 100:
		filtered = filtered.slice(0, 100)

	var result: Array[Dictionary] = []
	for i in range(filtered.size()):
		var copy = filtered[i].duplicate()
		copy["rank"] = i + 1
		result.append(copy)

	return result

func record_endless_run(
	player_name: String,
	map_id: String,
	best_round: int,
	base_max_rounds: int,
	cats_used: Array,
	hero_id: String = "mittens",
	mode: int = 0,
	date_str: String = ""
) -> Dictionary:
	var clean_cats: Array[String] = []
	for c in cats_used:
		var cid := str(c)
		if not cid.is_empty() and not clean_cats.has(cid):
			clean_cats.append(cid)
	clean_cats.sort()
	var rec_date := date_str if not date_str.is_empty() else Time.get_date_string_from_system(true)
	var rec := {
		"name": player_name if not player_name.is_empty() else "AlleyKeeper",
		"map": map_id,
		"best_round": best_round,
		"endless_cleared": maxi(0, best_round - base_max_rounds),
		"cats_used": clean_cats,
		"hero": hero_id if not hero_id.is_empty() else "mittens",
		"mode": mode,
		"date": rec_date
	}
	var list: Array = endless_records.get(map_id, [])
	var prev_best := 0
	for existing in list:
		prev_best = maxi(prev_best, int(existing.get("best_round", 0)))
	list.append(rec)
	list.sort_custom(func(a, b): return int(a.get("best_round", 0)) > int(b.get("best_round", 0)))
	if list.size() > 10:
		list = list.slice(0, 10)
	endless_records[map_id] = list
	save_leaderboard()
	var rank := -1
	for i in range(list.size()):
		if list[i] == rec:
			rank = i + 1
			break
	return {
		"is_new_record": best_round > prev_best,
		"best_round": best_round,
		"rank": rank
	}

func get_endless_records(map_filter: String = "") -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not map_filter.is_empty():
		var list: Array = endless_records.get(map_filter, [])
		for item in list:
			if item is Dictionary:
				rows.append((item as Dictionary).duplicate(true))
	else:
		# Best record per map across all maps
		for mk in endless_records.keys():
			var list: Array = endless_records[mk]
			if not list.is_empty() and list[0] is Dictionary:
				rows.append((list[0] as Dictionary).duplicate(true))
	rows.sort_custom(func(a, b): return int(a.get("best_round", 0)) > int(b.get("best_round", 0)))
	for i in range(rows.size()):
		rows[i]["rank"] = i + 1
	return rows

func record_coop_match(
	p1_name: String,
	p2_name: String,
	map_id: String,
	difficulty: String,
	mode: int,
	rounds_cleared: int,
	max_rounds: int,
	remaining_lives: int,
	peak_kibble: int,
	won: bool,
	p1_hero: String,
	p2_hero: String,
	kibble_mode: String = "split",
	date_str: String = ""
) -> Dictionary:
	var final_score := calculate_score(rounds_cleared, max_rounds, remaining_lives, peak_kibble, won, mode, difficulty, false)
	var rec_date := date_str if not date_str.is_empty() else Time.get_date_string_from_system(true)
	var entry := {
		"name": "%s + %s" % [p1_name if not p1_name.is_empty() else "P1", p2_name if not p2_name.is_empty() else "P2"],
		"hero": p1_hero if not p1_hero.is_empty() else "mittens",
		"p2_hero": p2_hero if not p2_hero.is_empty() else "duchess",
		"kibble_mode": kibble_mode,
		"map": map_id,
		"diff": difficulty,
		"mode": mode,
		"wave": rounds_cleared,
		"won": won,
		"score": final_score,
		"date": rec_date,
		"is_coop": true,
		"is_local_player": true
	}
	coop_records.append(entry)
	coop_records.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	if coop_records.size() > 100:
		coop_records = coop_records.slice(0, 100)
	var rank := -1
	for i in range(coop_records.size()):
		if coop_records[i] == entry:
			rank = i + 1
			break
	save_leaderboard()
	return {"score": final_score, "rank": rank, "in_top_100": rank > 0 and rank <= 100}

func get_coop_top_100(map_filter: String = "") -> Array[Dictionary]:
	var filtered: Array[Dictionary] = []
	for item in coop_records:
		if map_filter != "" and str(item.get("map", "")) != map_filter:
			continue
		filtered.append(item)
	filtered.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	if filtered.size() > 100:
		filtered = filtered.slice(0, 100)
	var out: Array[Dictionary] = []
	for i in range(filtered.size()):
		var copy := filtered[i].duplicate()
		copy["rank"] = i + 1
		out.append(copy)
	return out

func record_boss_rush_run(
	player_name: String,
	map_id: String,
	stages_cleared: int,
	total_ticks: int,
	remaining_lives: int,
	won: bool,
	splits: Array,
	hero_id: String = "mittens",
	date_str: String = ""
) -> Dictionary:
	var score := SimBossRush.calculate_score(stages_cleared, total_ticks, remaining_lives, won)
	var rec_date := date_str if not date_str.is_empty() else Time.get_date_string_from_system(true)
	var entry := {
		"name": player_name if not player_name.is_empty() else "AlleyKeeper",
		"hero": hero_id if not hero_id.is_empty() else "mittens",
		"map": map_id,
		"stages_cleared": stages_cleared,
		"total_ticks": total_ticks,
		"seconds": snappedf(float(total_ticks) / 30.0, 0.1),
		"splits": splits.duplicate(true),
		"won": won,
		"score": score,
		"date": rec_date
	}
	boss_rush_records.append(entry)
	boss_rush_records.sort_custom(func(a, b):
		if int(a.get("score", 0)) != int(b.get("score", 0)):
			return int(a.get("score", 0)) > int(b.get("score", 0))
		return int(a.get("total_ticks", 999999)) < int(b.get("total_ticks", 999999))
	)
	if boss_rush_records.size() > 50:
		boss_rush_records = boss_rush_records.slice(0, 50)
	var rank := -1
	for i in range(boss_rush_records.size()):
		if boss_rush_records[i] == entry:
			rank = i + 1
			break
	save_leaderboard()
	return {"score": score, "rank": rank}

func get_boss_rush_top(map_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in boss_rush_records:
		if map_filter != "" and str(item.get("map", "")) != map_filter:
			continue
		var copy := item.duplicate(true)
		copy["rank"] = out.size() + 1
		out.append(copy)
	return out
