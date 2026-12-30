# Clowder: Alley Siege - Lifetime Stats Tracker
class_name SimStatsTracker
extends RefCounted

const SimConstants = preload("res://sim/constants.gd")

static func default_stats() -> Dictionary:
	return {
		"matches_played": 0,
		"total_wins": 0,
		"wins_by_difficulty": {
			"sunny": 0,
			"sprint": 0,
			"alley": 0,
			"night": 0,
			"last_whisker": 0,
			"bare_paw": 0
		},
		"mice_popped_by_type": {},
		"damage_by_cat": {},
		"best_endless_round": 0,
		"total_kibble_earned": 0,
		"play_streak_current": 0,
		"play_streak_best": 0
	}

static func mode_to_key(mode: int) -> String:
	match mode:
		SimConstants.GameMode.SUNNY: return "sunny"
		SimConstants.GameMode.SPRINT: return "sprint"
		SimConstants.GameMode.BOSS_RUSH: return "boss_rush"
		SimConstants.GameMode.ALLEY: return "alley"
		SimConstants.GameMode.NIGHT: return "night"
		SimConstants.GameMode.LAST_WHISKER: return "last_whisker"
		SimConstants.GameMode.BARE_PAW: return "bare_paw"
		_: return "sunny"

static func _ensure(save_mgr) -> Dictionary:
	var st = save_mgr.data.get("lifetime_stats", null)
	if not (st is Dictionary):
		st = default_stats()
		save_mgr.data["lifetime_stats"] = st
	var def := default_stats()
	for k in def.keys():
		if not st.has(k):
			st[k] = def[k].duplicate(true) if (def[k] is Dictionary) else def[k]
	return st

static func record_match(
	save_mgr,
	mode: int,
	won: bool,
	damage_by_cat: Dictionary,
	pops_by_type: Dictionary,
	kibble_earned: int,
	endless_round: int = 0
) -> Dictionary:
	if save_mgr == null:
		return {}
	var st := _ensure(save_mgr)
	st["matches_played"] = int(st.get("matches_played", 0)) + 1
	if won:
		st["total_wins"] = int(st.get("total_wins", 0)) + 1
		var wbd: Dictionary = st.get("wins_by_difficulty", {})
		var mk := mode_to_key(mode)
		wbd[mk] = int(wbd.get(mk, 0)) + 1
		st["wins_by_difficulty"] = wbd

	var dmg_map: Dictionary = st.get("damage_by_cat", {})
	for cid in damage_by_cat.keys():
		var val := int(round(float(damage_by_cat[cid])))
		if val > 0:
			dmg_map[str(cid)] = int(dmg_map.get(str(cid), 0)) + val
	st["damage_by_cat"] = dmg_map

	var pop_map: Dictionary = st.get("mice_popped_by_type", {})
	for mtype in pops_by_type.keys():
		var cnt := int(pops_by_type[mtype])
		if cnt > 0:
			pop_map[str(mtype)] = int(pop_map.get(str(mtype), 0)) + cnt
	st["mice_popped_by_type"] = pop_map

	if endless_round > int(st.get("best_endless_round", 0)):
		st["best_endless_round"] = endless_round

	st["total_kibble_earned"] = int(st.get("total_kibble_earned", 0)) + maxi(0, kibble_earned)

	var streak := int(save_mgr.data.get("daily_rewards", {}).get("streak", 0))
	st["play_streak_current"] = streak
	st["play_streak_best"] = maxi(int(st.get("play_streak_best", 0)), streak)

	save_mgr.data["lifetime_stats"] = st
	return st

static func get_favorite_cat(save_mgr) -> String:
	if save_mgr == null:
		return "none"
	var st := _ensure(save_mgr)
	var dmg_map: Dictionary = st.get("damage_by_cat", {})
	var best_id := "none"
	var best_val := 0
	for cid in dmg_map.keys():
		var v := int(dmg_map[cid])
		if v > best_val:
			best_val = v
			best_id = str(cid)
	return best_id

static func get_top_entries(dict: Dictionary, limit: int = 6) -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for k in dict.keys():
		var v := int(dict[k])
		if v > 0:
			arr.append({"key": str(k), "value": v})
	arr.sort_custom(func(a, b):
		if int(a["value"]) == int(b["value"]):
			return str(a["key"]) < str(b["key"])
		return int(a["value"]) > int(b["value"])
	)
	if arr.size() > limit:
		arr.resize(limit)
	return arr
