# Clowder: Alley Siege - Deterministic Replay Storage, Hashing & Playback
class_name SimReplayManager
extends RefCounted

const SimConstants = preload("res://sim/constants.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimMatch = preload("res://sim/match.gd")

const DEFAULT_REPLAY_DIR: String = "user://replays"
const MAX_RECENT_REPLAYS: int = 20

var dir_override: String = ""

func _replay_dir() -> String:
	return dir_override if not dir_override.is_empty() else DEFAULT_REPLAY_DIR

func _ensure_dir() -> void:
	var d := _replay_dir()
	if not DirAccess.dir_exists_absolute(d):
		DirAccess.make_dir_recursive_absolute(d)

static func compute_state_hash(sim) -> String:
	var towers_arr: Array = []
	for t in sim.towers:
		towers_arr.append({
			"id": t.instance_id,
			"cat": t.cat_id,
			"x": int(round(t.position.x)),
			"y": int(round(t.position.y)),
			"pa": int(t.tiers.get("path_a", 0)),
			"pb": int(t.tiers.get("path_b", 0)),
			"pc": int(t.tiers.get("path_c", 0)),
			"spent": int(t.total_spent),
			"tgt": int(t.target_priority)
		})
	towers_arr.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))

	var units_arr: Array = []
	for u in sim.units:
		if u.is_alive:
			units_arr.append({
				"id": u.id,
				"coat": str(u.unit_type),
				"lhp": int(u.layer_hp),
				"bhp": int(u.body_hp),
				"s": int(round(u.s * 10.0))
			})
	units_arr.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))

	var hero_dict: Dictionary = {}
	if sim.hero != null:
		hero_dict = {
			"id": sim.hero.id,
			"lvl": sim.hero.level,
			"xp": int(round(sim.hero.xp)),
			"dmg": int(round(sim.hero.total_damage)),
			"x": int(round(sim.hero.position.x)),
			"y": int(round(sim.hero.position.y))
		}

	var snapshot := {
		"tick": sim.tick_counter,
		"round": sim.current_round,
		"lives": sim.lives,
		"kibble": sim.economy.kibble,
		"spent": sim.total_kibble_spent,
		"towers": towers_arr,
		"units": units_arr,
		"hero": hero_dict
	}
	return SimSaveManager.canonical_serialize(snapshot).sha256_text()

func finalize_and_save(sim, won: bool, custom_id: String = "") -> String:
	sim.replay.final_tick = sim.tick_counter
	sim.replay.final_round = sim.current_round
	sim.replay.victory = won
	sim.replay.final_hash = compute_state_hash(sim)
	var d: Dictionary = sim.replay.to_dict()
	if not custom_id.is_empty():
		d["id"] = custom_id
	elif str(d.get("id", "")).is_empty():
		d["id"] = "%s_%d_%d" % [sim.replay.map_id, sim.replay.mode, sim.replay.match_seed]
	d["saved_seq"] = _next_seq()
	return save_replay(d)

func _next_seq() -> int:
	var existing := list_replays()
	var best := 0
	for item in existing:
		best = maxi(best, int(item.get("saved_seq", 0)))
	return best + 1

func save_replay(replay_dict: Dictionary) -> String:
	_ensure_dir()
	var rid := str(replay_dict.get("id", ""))
	if rid.is_empty():
		rid = "replay_%d" % _next_seq()
		replay_dict["id"] = rid
	if not replay_dict.has("saved_seq"):
		replay_dict["saved_seq"] = _next_seq()
	var path := "%s/%s.json" % [_replay_dir(), rid]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(replay_dict, "  "))
	f.close()
	_prune_old_replays()
	return rid

func _prune_old_replays() -> void:
	var all_replays := list_replays()
	var non_favs: Array = []
	for item in all_replays:
		if not bool(item.get("favorite", false)):
			non_favs.append(item)
	# non_favs is sorted newest-first; prune past MAX_RECENT_REPLAYS
	if non_favs.size() > MAX_RECENT_REPLAYS:
		for i in range(MAX_RECENT_REPLAYS, non_favs.size()):
			delete_replay(str(non_favs[i].get("id", "")))

func list_replays() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := _replay_dir()
	if not DirAccess.dir_exists_absolute(d):
		return out
	var dir := DirAccess.open(d)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var f := FileAccess.open("%s/%s" % [d, fname], FileAccess.READ)
			if f != null:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					out.append({
						"id": str(parsed.get("id", fname.trim_suffix(".json"))),
						"version": int(parsed.get("version", 1)),
						"map": str(parsed.get("map", "sunny_gutter")),
						"mode": int(parsed.get("mode", 0)),
						"seed": int(parsed.get("seed", 0)),
						"final_tick": int(parsed.get("final_tick", 0)),
						"final_round": int(parsed.get("final_round", 0)),
						"victory": bool(parsed.get("victory", false)),
						"favorite": bool(parsed.get("favorite", false)),
						"final_hash": str(parsed.get("final_hash", "")),
						"saved_seq": int(parsed.get("saved_seq", 0)),
						"action_count": (parsed.get("actions", []) as Array).size()
					})
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a, b): return int(a["saved_seq"]) > int(b["saved_seq"]))
	return out

func load_replay(replay_id: String) -> Dictionary:
	var path := "%s/%s.json" % [_replay_dir(), replay_id]
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

func toggle_favorite(replay_id: String) -> bool:
	var d := load_replay(replay_id)
	if d.is_empty():
		return false
	d["favorite"] = not bool(d.get("favorite", false))
	save_replay(d)
	return bool(d["favorite"])

func delete_replay(replay_id: String) -> bool:
	var path := "%s/%s.json" % [_replay_dir(), replay_id]
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(path) == OK
	return false

static func _find_tower_by_id(sim, tid: int):
	for t in sim.towers:
		if t.instance_id == tid:
			return t
	return null

static func apply_action(sim, action: Dictionary) -> void:
	var atype := str(action.get("type", ""))
	var p: Dictionary = action.get("payload", {})
	match atype:
		"place_tower":
			var pos_arr: Array = p.get("pos", [0.0, 0.0])
			var pos := Vector2(float(pos_arr[0]), float(pos_arr[1])) if pos_arr.size() >= 2 else Vector2.ZERO
			sim.place_tower(str(p.get("cat_id", "pip")), pos, int(p.get("owner_id", 1)))
		"place_hero":
			var pos_arr: Array = p.get("pos", [0.0, 0.0])
			var pos := Vector2(float(pos_arr[0]), float(pos_arr[1])) if pos_arr.size() >= 2 else Vector2.ZERO
			sim.place_hero(str(p.get("hero_id", "mittens")), pos)
		"upgrade_tower":
			var t = _find_tower_by_id(sim, int(p.get("tower_id", -1)))
			if t != null:
				sim.upgrade_tower(t, str(p.get("path", "path_a")), int(p.get("actor_id", 0)))
		"sell_tower":
			var t = _find_tower_by_id(sim, int(p.get("tower_id", -1)))
			if t != null:
				sim.sell_tower(t, int(p.get("actor_id", 0)))
		"set_target":
			var t = _find_tower_by_id(sim, int(p.get("tower_id", -1)))
			if t != null:
				sim.set_tower_target(t, int(p.get("priority", 0)))
		"start_round":
			sim.start_next_round()
		"hero_ability":
			sim.trigger_hero_ability(int(p.get("slot", 1)))
		"tower_ability":
			var t = _find_tower_by_id(sim, int(p.get("tower_id", -1)))
			if t != null:
				sim.trigger_tower_ability(t)
		"use_trick":
			sim.use_trick(str(p.get("trick_id", "")), Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0))))
		"expedition_building":
			if sim.has_method("place_expedition_building"):
				sim.place_expedition_building(p, float(p.get("radius_mult", 1.0)), false)
		"expedition_spell":
			if sim.has_method("apply_expedition_spell"):
				sim.apply_expedition_spell(str(p.get("trick_id", "")), Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0))), p.get("effect", {}), bool(p.get("upgraded", false)))
		"clear_obstacle":
			sim.clear_obstacle(str(p.get("id", "")))
		"assign_brew":
			var bub = _find_tower_by_id(sim, int(p.get("tower_id", -1)))
			var tgt = _find_tower_by_id(sim, int(p.get("target_id", -1)))
			if bub != null and tgt != null:
				sim.assign_brew_target(bub, tgt)
		"transfer_kibble":
			sim.transfer_kibble(int(p.get("from", 1)), int(p.get("to", 2)), int(p.get("amount", 0)))
		"commander_toggle":
			sim.set_commander_mode(bool(p.get("enabled", false)))
		"commander_input":
			sim.commander_input(int(p.get("mx", 0)), int(p.get("my", 0)), bool(p.get("atk", false)), bool(p.get("dash", false)), int(p.get("ab", 0)))
		"undo_last_build":
			sim.undo_last_build()
		"queue_upgrade":
			sim.queue_upgrade(int(p.get("tower_id", -1)), str(p.get("path", "path_a")))
		"set_auto_upgrade":
			sim.set_auto_upgrade_priority(int(p.get("tower_id", -1)), str(p.get("priority", "")))
		"speed":
			pass # Viewer-only playback metadata

static func run_replay_to_tick(replay_dict: Dictionary, target_tick: int, bundle: Dictionary) -> SimMatch:
	var sim := SimMatch.new()
	var mode := int(replay_dict.get("mode", SimConstants.GameMode.SUNNY))
	var seed_val := int(replay_dict.get("seed", 0))
	var modifier_id := str(replay_dict.get("modifier", ""))
	sim.setup(
		mode,
		seed_val,
		bundle.get("mice", {}),
		bundle.get("rats", {}),
		bundle.get("cats", {}),
		bundle.get("heroes", {}),
		bundle.get("rounds", {}),
		int(bundle.get("start_kibble_bonus", 0)),
		bundle.get("map", {}),
		modifier_id,
		bundle.get("modifier_rules", {})
	)
	if bundle.has("tricks"):
		sim.load_tricks_data(bundle["tricks"])
	if bool(replay_dict.get("coop_enabled", false)):
		sim.enable_coop(str(replay_dict.get("coop_kibble_mode", "split")), str(replay_dict.get("hero_id", "mittens")), str(replay_dict.get("p2_hero_id", "duchess")))

	var actions: Array = replay_dict.get("actions", [])
	var action_idx := 0
	var clamp_target := maxi(0, target_tick)

	while sim.tick_counter < clamp_target:
		while action_idx < actions.size() and int(actions[action_idx].get("tick", 0)) == sim.tick_counter:
			apply_action(sim, actions[action_idx])
			action_idx += 1
		sim.tick()

	# Apply any actions recorded right at clamp_target
	while action_idx < actions.size() and int(actions[action_idx].get("tick", 0)) == clamp_target:
		apply_action(sim, actions[action_idx])
		action_idx += 1

	return sim
