# Clowder: Alley Siege - Deterministic Achievements System
# Evaluates and unlocks ~20 profile achievements with Fishcoin or cosmetic rewards.
class_name SimAchievements
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")
const CONFIG_PATH: String = "res://content/achievements.json"

static var _cached_defs: Array[Dictionary] = []

static func load_definitions() -> Array[Dictionary]:
	if not _cached_defs.is_empty():
		return _cached_defs
	var out: Array[Dictionary] = []
	if FileAccess.file_exists(CONFIG_PATH):
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary and parsed.get("achievements", []) is Array:
				for item in parsed["achievements"]:
					if item is Dictionary:
						out.append(item)
	_cached_defs = out
	return _cached_defs

static func get_total_stars(save_mgr: SimSaveManager) -> int:
	if save_mgr == null:
		return 0
	var total := 0
	var map_stars: Dictionary = save_mgr.data.get("map_stars", {})
	for k in map_stars.keys():
		var entry = map_stars[k]
		if entry is Dictionary:
			total += int(entry.get("stars", 0))
	return total

static func has_any_three_star(save_mgr: SimSaveManager) -> bool:
	if save_mgr == null:
		return false
	var map_stars: Dictionary = save_mgr.data.get("map_stars", {})
	for k in map_stars.keys():
		var entry = map_stars[k]
		if entry is Dictionary and int(entry.get("stars", 0)) >= 3:
			return true
	return false

static func is_unlocked(save_mgr: SimSaveManager, achievement_id: String) -> bool:
	if save_mgr == null:
		return false
	var ach: Dictionary = save_mgr.data.get("achievements", {})
	var entry = ach.get(achievement_id, null)
	return entry is Dictionary and bool(entry.get("unlocked", false))

static func get_unlocked_count(save_mgr: SimSaveManager) -> int:
	if save_mgr == null:
		return 0
	var ach: Dictionary = save_mgr.data.get("achievements", {})
	var count := 0
	for k in ach.keys():
		if ach[k] is Dictionary and bool(ach[k].get("unlocked", false)):
			count += 1
	return count

static func record_match_stats(save_mgr: SimSaveManager, summary: Dictionary) -> void:
	if save_mgr == null:
		return
	var stats: Dictionary = save_mgr.data.get("achievement_stats", {})
	if bool(summary.get("won", false)):
		stats["wins"] = int(stats.get("wins", 0)) + 1
		var m_str := str(summary.get("mode", "")).to_lower()
		if m_str == "sprint":
			stats["sprint_wins"] = int(stats.get("sprint_wins", 0)) + 1
		elif m_str == "bare_paw":
			stats["bare_paw_wins"] = int(stats.get("bare_paw_wins", 0)) + 1
	var syn_add := int(summary.get("synergies_triggered", 0))
	if syn_add > 0:
		stats["synergies_triggered"] = int(stats.get("synergies_triggered", 0)) + syn_add
	var nls := int(summary.get("best_no_leak_streak", 0))
	if nls > int(stats.get("best_no_leak_streak", 0)):
		stats["best_no_leak_streak"] = nls
	var honey_add := int(summary.get("honey_placed", 0))
	if honey_add > 0:
		stats["honey_placed"] = int(stats.get("honey_placed", 0)) + honey_add
	if bool(summary.get("weekly_clear", false)):
		stats["weekly_clears"] = int(stats.get("weekly_clears", 0)) + 1
	if bool(summary.get("coop", false)) and bool(summary.get("won", false)):
		stats["coop_wins"] = int(stats.get("coop_wins", 0)) + 1
		if int(summary.get("p1_towers", 0)) >= 3 and int(summary.get("p2_towers", 0)) >= 3:
			stats["coop_dual_wins"] = int(stats.get("coop_dual_wins", 0)) + 1
	var kt := int(summary.get("kibble_transfers", 0))
	if kt > int(stats.get("max_coop_transfers", 0)):
		stats["max_coop_transfers"] = kt
	var bosses: Array = stats.get("bosses_defeated", [])
	for b in summary.get("bosses_defeated", []):
		var bs := str(b)
		if not bs.is_empty() and not bosses.has(bs):
			bosses.append(bs)
	stats["bosses_defeated"] = bosses
	save_mgr.data["achievement_stats"] = stats

static func _check_condition(ach_id: String, save_mgr: SimSaveManager) -> bool:
	var stats: Dictionary = save_mgr.data.get("achievement_stats", {})
	var bosses: Array = stats.get("bosses_defeated", [])
	var daily: Dictionary = save_mgr.data.get("daily_rewards", {})
	var owned: Array = save_mgr.data.get("economy", {}).get("owned_shop_ids", [])
	var tut: Dictionary = save_mgr.data.get("tutorial", {})
	var weekly: Dictionary = save_mgr.data.get("weekly_challenge", {})
	var total_stars := get_total_stars(save_mgr)

	match ach_id:
		"first_win": return int(stats.get("wins", 0)) >= 1
		"coop_first_win": return int(stats.get("coop_wins", 0)) >= 1
		"coop_kibble_share": return int(stats.get("max_coop_transfers", 0)) >= 5
		"coop_dual_defense": return int(stats.get("coop_dual_wins", 0)) >= 1
		"sprint_victor": return int(stats.get("sprint_wins", 0)) >= 1
		"bare_paw_legend": return int(stats.get("bare_paw_wins", 0)) >= 1
		"three_star_clear": return has_any_three_star(save_mgr)
		"star_collector_15": return total_stars >= 15
		"star_collector_30": return total_stars >= 30
		"streak_7_days": return int(daily.get("streak", 0)) >= 7
		"boss_ironback": return bosses.has("ironback_captain")
		"boss_burrow": return bosses.has("burrow")
		"boss_bristle": return bosses.has("bristle")
		"boss_monarch": return bosses.has("monarch")
		"boss_dusk": return bosses.has("dusk")
		"boss_matriarch": return bosses.has("matriarch")
		"synergy_spark": return int(stats.get("synergies_triggered", 0)) >= 1
		"synergy_master": return int(stats.get("synergies_triggered", 0)) >= 50
		"no_leak_10": return int(stats.get("best_no_leak_streak", 0)) >= 10
		"honey_keeper": return int(stats.get("honey_placed", 0)) >= 1
		"boutique_patron": return owned.size() >= 1
		"weekly_challenger": return int(stats.get("weekly_clears", 0)) >= 1 or int(weekly.get("total_clears", 0)) >= 1
		"tutorial_grad": return bool(tut.get("completed", false))
		_: return false

static func evaluate_and_unlock(save_mgr: SimSaveManager, match_summary: Dictionary = {}) -> Array[Dictionary]:
	var newly_unlocked: Array[Dictionary] = []
	if save_mgr == null:
		return newly_unlocked
	if not match_summary.is_empty():
		record_match_stats(save_mgr, match_summary)

	var defs := load_definitions()
	var ach_map: Dictionary = save_mgr.data.get("achievements", {})
	var changed := false

	for def_item in defs:
		var aid := str(def_item.get("id", ""))
		if aid.is_empty() or is_unlocked(save_mgr, aid):
			continue
		if _check_condition(aid, save_mgr):
			ach_map[aid] = {"unlocked": true}
			var fc := int(def_item.get("reward_fishcoin", 0))
			var cosm := str(def_item.get("reward_cosmetic", ""))
			var granted_cosmetic := ""
			if not cosm.is_empty() and not save_mgr.is_item_owned(cosm):
				var owned: Array = save_mgr.data.get("economy", {}).get("owned_shop_ids", [])
				owned.append(cosm)
				save_mgr.data["economy"]["owned_shop_ids"] = owned
				granted_cosmetic = cosm
			if fc > 0:
				save_mgr.add_fishcoin(fc)
			var toast := def_item.duplicate(true)
			toast["granted_cosmetic"] = granted_cosmetic
			newly_unlocked.append(toast)
			changed = true

	save_mgr.data["achievements"] = ach_map
	if changed:
		save_mgr.save_profile()
	return newly_unlocked
