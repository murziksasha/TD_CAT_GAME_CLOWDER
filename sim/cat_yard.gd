class_name SimCatYard
extends RefCounted

const CATALOG_PATH: String = "res://content/cat_yard.json"
const DEFAULT_GRID_W: int = 6
const DEFAULT_GRID_H: int = 4
const DEFAULT_MAX_OFFLINE_HOURS: float = 12.0
const DEFAULT_MAX_ACCUMULATED: int = 180

var catalog: Dictionary = {}
var grid_width: int = DEFAULT_GRID_W
var grid_height: int = DEFAULT_GRID_H
var max_offline_hours: float = DEFAULT_MAX_OFFLINE_HOURS
var max_accumulated_fishcoin: int = DEFAULT_MAX_ACCUMULATED
var _loaded: bool = false


func load_catalog() -> void:
	if _loaded:
		return
	var f := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if parsed is Dictionary:
			grid_width = int(parsed.get("grid_width", DEFAULT_GRID_W))
			grid_height = int(parsed.get("grid_height", DEFAULT_GRID_H))
			max_offline_hours = float(parsed.get("max_offline_hours", DEFAULT_MAX_OFFLINE_HOURS))
			max_accumulated_fishcoin = int(parsed.get("max_accumulated_fishcoin", DEFAULT_MAX_ACCUMULATED))
			catalog.clear()
			for b in parsed.get("buildings", []):
				if b is Dictionary and b.has("id"):
					catalog[str(b["id"])] = b
	_loaded = true


static func default_state() -> Dictionary:
	return {
		"schema_version": 1,
		"placements": [],
		"last_collected_unix": 0,
		"total_collected": 0,
		"clock_tampered_count": 0
	}


static func get_combat_bonuses(_state: Dictionary) -> Dictionary:
	# Cat Yard is strictly cozy & stat-neutral: never grants combat power.
	return {}


func is_tile_valid(gx: int, gy: int) -> bool:
	load_catalog()
	return gx >= 0 and gx < grid_width and gy >= 0 and gy < grid_height


func get_building_at(state: Dictionary, gx: int, gy: int) -> Dictionary:
	for p in state.get("placements", []):
		if int(p.get("x", -1)) == gx and int(p.get("y", -1)) == gy:
			return p
	return {}


func place_building(state: Dictionary, profile: Dictionary, building_id: String, gx: int, gy: int, now_unix: int = 0) -> Dictionary:
	load_catalog()
	if not catalog.has(building_id):
		return {"ok": false, "reason": "unknown_building"}
	if not is_tile_valid(gx, gy):
		return {"ok": false, "reason": "out_of_bounds"}
	if not get_building_at(state, gx, gy).is_empty():
		return {"ok": false, "reason": "tile_occupied"}
	var bdef: Dictionary = catalog[building_id]
	var cur := str(bdef.get("currency", "fishcoin"))
	var cost := int(bdef.get("cost", 0))
	if cur == "golden_bones":
		var bones := int(profile.get("golden_bones", 0))
		if bones < cost:
			return {"ok": false, "reason": "insufficient_golden_bones"}
		profile["golden_bones"] = bones - cost
	else:
		var fc := int(profile.get("fishcoin", 0))
		if fc < cost:
			return {"ok": false, "reason": "insufficient_fishcoin"}
		profile["fishcoin"] = fc - cost

	var placements: Array = state.get("placements", [])
	placements.append({
		"id": building_id,
		"x": gx,
		"y": gy,
		"level": 1
	})
	state["placements"] = placements
	if int(state.get("last_collected_unix", 0)) == 0 and now_unix > 0:
		state["last_collected_unix"] = now_unix
	return {"ok": true, "building_id": building_id, "x": gx, "y": gy, "level": 1}


func upgrade_building(state: Dictionary, profile: Dictionary, gx: int, gy: int) -> Dictionary:
	load_catalog()
	var placements: Array = state.get("placements", [])
	for i in range(placements.size()):
		var p: Dictionary = placements[i]
		if int(p.get("x", -1)) == gx and int(p.get("y", -1)) == gy:
			var bdef: Dictionary = catalog.get(str(p["id"]), {})
			var cur_lvl := int(p.get("level", 1))
			var max_lvl := int(bdef.get("max_level", 3))
			if cur_lvl >= max_lvl:
				return {"ok": false, "reason": "max_level"}
			var upg_costs: Array = bdef.get("upgrade_costs", [])
			var cost := int(upg_costs[cur_lvl - 1]) if cur_lvl - 1 < upg_costs.size() else 200
			var fc := int(profile.get("fishcoin", 0))
			if fc < cost:
				return {"ok": false, "reason": "insufficient_fishcoin"}
			profile["fishcoin"] = fc - cost
			p["level"] = cur_lvl + 1
			placements[i] = p
			state["placements"] = placements
			return {"ok": true, "level": cur_lvl + 1, "cost": cost}
	return {"ok": false, "reason": "not_found"}


func remove_building(state: Dictionary, gx: int, gy: int) -> Dictionary:
	var placements: Array = state.get("placements", [])
	for i in range(placements.size()):
		var p: Dictionary = placements[i]
		if int(p.get("x", -1)) == gx and int(p.get("y", -1)) == gy:
			var removed := p.duplicate(true)
			placements.remove_at(i)
			state["placements"] = placements
			return {"ok": true, "removed": removed}
	return {"ok": false, "reason": "not_found"}


func compute_hourly_rate(state: Dictionary) -> float:
	load_catalog()
	var total: float = 0.0
	for p in state.get("placements", []):
		var bdef: Dictionary = catalog.get(str(p.get("id", "")), {})
		var rates: Array = bdef.get("fishcoin_per_hour", [0])
		var idx: int = clampi(int(p.get("level", 1)) - 1, 0, rates.size() - 1)
		total += float(rates[idx])
	return total


func compute_pending_fishcoin(state: Dictionary, now_unix: int) -> Dictionary:
	load_catalog()
	var last_unix: int = int(state.get("last_collected_unix", 0))
	if last_unix <= 0:
		return {"pending": 0, "elapsed_hours": 0.0, "capped": false, "clock_tampered": false}
	if now_unix < last_unix:
		# Anti-clock-cheat: refuse offline production if system clock went backwards
		return {"pending": 0, "elapsed_hours": 0.0, "capped": false, "clock_tampered": true}
	var raw_hours: float = float(now_unix - last_unix) / 3600.0
	var eff_hours: float = minf(raw_hours, max_offline_hours)
	var rate: float = compute_hourly_rate(state)
	var raw_fc: int = int(floor(rate * eff_hours))
	var capped_fc: int = mini(raw_fc, max_accumulated_fishcoin)
	return {
		"pending": maxi(0, capped_fc),
		"elapsed_hours": eff_hours,
		"capped": raw_hours > max_offline_hours or raw_fc > max_accumulated_fishcoin,
		"clock_tampered": false
	}


func collect_fishcoin(state: Dictionary, profile: Dictionary, now_unix: int) -> Dictionary:
	var info := compute_pending_fishcoin(state, now_unix)
	if bool(info["clock_tampered"]):
		state["clock_tampered_count"] = int(state.get("clock_tampered_count", 0)) + 1
		return {"ok": false, "reason": "clock_tampered", "collected": 0}
	var amt: int = int(info["pending"])
	if int(state.get("last_collected_unix", 0)) == 0:
		state["last_collected_unix"] = now_unix
		return {"ok": true, "collected": 0}
	if amt <= 0:
		return {"ok": true, "collected": 0}
	profile["fishcoin"] = int(profile.get("fishcoin", 0)) + amt
	state["last_collected_unix"] = now_unix
	state["total_collected"] = int(state.get("total_collected", 0)) + amt
	return {"ok": true, "collected": amt, "fishcoin": int(profile["fishcoin"]), "capped": bool(info["capped"])}


func get_wandering_cats(unlocked_cats: Array, tick: int) -> Array:
	load_catalog()
	var out: Array = []
	for i in range(unlocked_cats.size()):
		var cat_id := str(unlocked_cats[i])
		var rng := RandomNumberGenerator.new()
		rng.seed = int((i * 7919 + int(tick / 90) * 104729 + 31) & 0x7FFFFFFF)
		var tx: float = rng.randf_range(0.4, float(grid_width) - 0.4)
		var ty: float = rng.randf_range(0.4, float(grid_height) - 0.4)
		out.append({"cat_id": cat_id, "x": tx, "y": ty})
	return out
