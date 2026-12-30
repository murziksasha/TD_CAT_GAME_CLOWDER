# Clowder: Alley Siege - 3-Star Map Rating & Objective Evaluator
class_name SimStars
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")
const FISHCOIN_PER_NEW_STAR: int = 25

static func get_map_objective(map_data: Dictionary) -> Dictionary:
	var obj = map_data.get("star_objective", null)
	if obj is Dictionary and not obj.is_empty():
		return obj
	# Deterministic fallback by ward so every map has a clear 3rd-star challenge
	var ward := str(map_data.get("ward", "")).to_lower()
	var map_id := str(map_data.get("id", ""))
	if "harbor" in ward or "canal" in map_id:
		return {"type": "no_sell", "desc": "Win without selling any cat"}
	if "roof" in ward or "spire" in ward:
		return {"type": "max_cats", "value": 6, "desc": "Win with at most 6 cats placed"}
	if "sewer" in ward or "night" in map_id:
		return {"type": "no_tricks", "desc": "Win without using Tricks"}
	if "market" in ward or "bazaar" in ward:
		return {"type": "no_leak_streak", "value": 5, "desc": "Achieve a 5-round no-leak streak"}
	return {"type": "max_cats", "value": 7, "desc": "Win with at most 7 cats placed"}

static func evaluate_objective(obj: Dictionary, match_summary: Dictionary) -> bool:
	var otype := str(obj.get("type", "no_sell"))
	match otype:
		"no_sell":
			return int(match_summary.get("cats_sold", 0)) == 0
		"max_cats":
			return int(match_summary.get("max_cats_fielded", 99)) <= int(obj.get("value", 6))
		"no_tricks":
			return int(match_summary.get("tricks_used", 0)) == 0
		"budget_under":
			return int(match_summary.get("total_kibble_spent", 999999)) <= int(obj.get("value", 8500))
		"no_leak_streak":
			return int(match_summary.get("best_no_leak_streak", 0)) >= int(obj.get("value", 5))
		_:
			return false

static func evaluate_match_stars(map_data: Dictionary, match_summary: Dictionary) -> Dictionary:
	var won := bool(match_summary.get("won", false))
	if not won:
		return {"stars": 0, "star1_win": false, "star2_lives": false, "star3_objective": false, "objective": get_map_objective(map_data)}

	var start_lives := maxi(1, int(match_summary.get("starting_lives", 150)))
	var end_lives := int(match_summary.get("ending_lives", 0))
	var star1 := true
	var star2 := float(end_lives) >= float(start_lives) * 0.80
	var obj := get_map_objective(map_data)
	var star3 := evaluate_objective(obj, match_summary)

	var count := 1 + (1 if star2 else 0) + (1 if star3 else 0)
	return {
		"stars": count,
		"star1_win": star1,
		"star2_lives": star2,
		"star3_objective": star3,
		"objective": obj
	}

static func record_map_stars(save_mgr: SimSaveManager, map_id: String, map_data: Dictionary, match_summary: Dictionary) -> Dictionary:
	var eval := evaluate_match_stars(map_data, match_summary)
	if save_mgr == null:
		eval["new_stars"] = 0
		eval["fishcoin_awarded"] = 0
		return eval

	var all_stars: Dictionary = save_mgr.data.get("map_stars", {})
	var prev: Dictionary = all_stars.get(map_id, {"stars": 0, "star1_win": false, "star2_lives": false, "star3_objective": false})
	var prev_count := int(prev.get("stars", 0))

	var s1 := bool(prev.get("star1_win", false)) or bool(eval["star1_win"])
	var s2 := bool(prev.get("star2_lives", false)) or bool(eval["star2_lives"])
	var s3 := bool(prev.get("star3_objective", false)) or bool(eval["star3_objective"])
	var best_count := (1 if s1 else 0) + (1 if s2 else 0) + (1 if s3 else 0)
	var new_stars := maxi(0, best_count - prev_count)
	var fishcoin := new_stars * FISHCOIN_PER_NEW_STAR

	all_stars[map_id] = {
		"stars": best_count,
		"star1_win": s1,
		"star2_lives": s2,
		"star3_objective": s3
	}
	save_mgr.data["map_stars"] = all_stars
	if fishcoin > 0:
		save_mgr.add_fishcoin(fishcoin)

	eval["best_stars"] = best_count
	eval["new_stars"] = new_stars
	eval["fishcoin_awarded"] = fishcoin
	return eval
