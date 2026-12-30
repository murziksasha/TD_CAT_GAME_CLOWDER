# Clowder: Alley Siege - Replay & Action Logger
class_name SimReplay
extends RefCounted

const SimConstants = preload("res://sim/constants.gd")
const REPLAY_VERSION: int = 3
const GAME_VERSION: String = "1.0.0"

var replay_id: String = ""
var match_seed: int = 0
var map_id: String = "sunny_gutter"
var map_revision: int = 1
var mode: int = SimConstants.GameMode.SUNNY
var modifier_id: String = ""
var final_tick: int = 0
var coop_enabled: bool = false
var coop_kibble_mode: String = "split"
var p2_hero_id: String = "duchess"
var final_round: int = 0
var victory: bool = false
var favorite: bool = false
var final_hash: String = ""
var actions: Array[Dictionary] = []

func setup(p_seed: int, p_map: String, p_mode: int, p_map_revision: int = 1, p_modifier: String = "") -> void:
	match_seed = p_seed
	map_id = p_map
	mode = p_mode
	map_revision = p_map_revision
	modifier_id = p_modifier
	final_tick = 0
	final_round = 0
	victory = false
	favorite = false
	final_hash = ""
	replay_id = "%s_%d_%d" % [map_id, mode, match_seed]
	actions.clear()

func log_action(tick: int, action_type: String, payload: Dictionary = {}) -> void:
	actions.append({
		"tick": tick,
		"type": action_type,
		"payload": payload.duplicate(true)
	})

func to_dict() -> Dictionary:
	return {
		"version": REPLAY_VERSION,
		"game_version": GAME_VERSION,
		"id": replay_id,
		"seed": match_seed,
		"map": map_id,
		"map_revision": map_revision,
		"mode": mode,
		"modifier": modifier_id,
		"final_tick": final_tick,
		"coop_enabled": coop_enabled,
		"coop_kibble_mode": coop_kibble_mode,
		"p2_hero_id": p2_hero_id,
		"final_round": final_round,
		"victory": victory,
		"favorite": favorite,
		"final_hash": final_hash,
		"actions": actions.duplicate(true)
	}

func load_from_dict(data: Dictionary) -> void:
	replay_id = str(data.get("id", ""))
	match_seed = int(data.get("seed", 0))
	map_id = str(data.get("map", "sunny_gutter"))
	map_revision = int(data.get("map_revision", 1))
	mode = int(data.get("mode", SimConstants.GameMode.SUNNY))
	modifier_id = str(data.get("modifier", ""))
	final_tick = int(data.get("final_tick", 0))
	coop_enabled = bool(data.get("coop_enabled", false))
	coop_kibble_mode = str(data.get("coop_kibble_mode", "split"))
	p2_hero_id = str(data.get("p2_hero_id", "duchess"))
	final_round = int(data.get("final_round", 0))
	victory = bool(data.get("victory", false))
	favorite = bool(data.get("favorite", false))
	final_hash = str(data.get("final_hash", ""))
	actions.clear()
	for a in data.get("actions", []):
		if a is Dictionary:
			actions.append(a.duplicate(true))
