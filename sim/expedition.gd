class_name SimExpedition
extends RefCounted

const SCHEMA_VERSION: int = 1
const CARDS_PATH: String = "res://content/expedition/cards.json"
const RELICS_PATH: String = "res://content/expedition/relics.json"
const EVENTS_PATH: String = "res://content/expedition/events.json"

const ACTS: int = 3
const ROWS_PER_ACT: int = 5
const TOTAL_ROWS: int = ACTS * ROWS_PER_ACT
const BASE_HAND_SIZE: int = 5
const BASE_ENERGY: int = 3
const BASE_LIVES: int = 20
const BASE_KIBBLE: int = 220
const MAX_META_TIER: int = 4
const META_XP_PER_TIER: int = 120
const MAX_META_KIBBLE_BONUS: int = 15
const MAX_META_LIVES_BONUS: int = 2

const ACT_MAPS: Array = [
	["sunny_gutter", "welcome_bridge", "puddle_court", "stall_row", "rooftop_crossing"],
	["salt_steps", "spice_arcade", "weigh_house", "harbor_docks", "winter_rooftops"],
	["twin_gutters", "two_purse_lane", "sack_corner", "sewer_sluiceways", "the_warren"]
]

var cards_db: Dictionary = {}
var starter_deck_ids: Array = []
var relics_db: Dictionary = {}
var events_db: Dictionary = {}
var _loaded: bool = false

# Run state (all deterministic, serializable)
var active: bool = false
var completed: bool = false
var victory: bool = false
var run_seed: int = 1
var meta_tier: int = 0
var lives: int = BASE_LIVES
var max_lives: int = BASE_LIVES
var run_kibble: int = BASE_KIBBLE
var run_fishcoin_earned: int = 0
var current_row: int = -1
var current_node_id: String = ""
var visited_nodes: Array = []
var map_nodes: Dictionary = {}
var map_rows: Array = []
var deck: Array = []
var next_card_uid: int = 1
var relics: Array = []

# Fight state
var in_fight: bool = false
var fight_wave: int = 0
var energy: int = BASE_ENERGY
var max_energy: int = BASE_ENERGY
var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []
var placed_buildings: Array = []
var spells_played_this_wave: int = 0
var cats_played_this_fight: int = 0

# Pending node interaction state
var pending_phase: String = "map" # map, fight, rewards, shop, campfire, event, finished
var pending_card_rewards: Array = []
var pending_relic_rewards: Array = []
var pending_shop: Dictionary = {}
var pending_event_id: String = ""
var nodes_cleared: int = 0
var elites_cleared: int = 0
var bosses_cleared: int = 0


func load_content() -> void:
	if _loaded:
		return
	var cdata := _read_json(CARDS_PATH)
	starter_deck_ids = cdata.get("starter_deck", [])
	cards_db.clear()
	for c in cdata.get("cards", []):
		if c is Dictionary and c.has("id"):
			cards_db[str(c["id"])] = c
	var rdata := _read_json(RELICS_PATH)
	relics_db.clear()
	for r in rdata.get("relics", []):
		if r is Dictionary and r.has("id"):
			relics_db[str(r["id"])] = r
	var edata := _read_json(EVENTS_PATH)
	events_db.clear()
	for e in edata.get("events", []):
		if e is Dictionary and e.has("id"):
			events_db[str(e["id"])] = e
	_loaded = true


static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}


func _make_rng(salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int((run_seed * 1103515245 + salt * 2654435761 + 12345) & 0x7FFFFFFF)
	return rng


static func get_meta_bonuses(p_meta_tier: int) -> Dictionary:
	var tier: int = clampi(p_meta_tier, 0, MAX_META_TIER)
	return {
		"tier": tier,
		"starting_kibble": mini(tier * 3, MAX_META_KIBBLE_BONUS),
		"max_lives": mini(int(tier / 2), MAX_META_LIVES_BONUS)
	}


static func default_meta() -> Dictionary:
	return {
		"xp": 0,
		"unlock_tier": 0,
		"runs_started": 0,
		"runs_won": 0,
		"best_row": 0,
		"unlocked_cards": [],
		"unlocked_relics": []
	}


static func apply_run_meta(meta: Dictionary, run_result: Dictionary) -> Dictionary:
	var out: Dictionary = default_meta()
	for k in meta.keys():
		out[k] = meta[k]
	var cleared: int = int(run_result.get("nodes_cleared", 0))
	var bosses: int = int(run_result.get("bosses_cleared", 0))
	var won: bool = bool(run_result.get("victory", false))
	var gained_xp: int = cleared * 12 + bosses * 35 + (60 if won else 0)
	out["xp"] = int(out.get("xp", 0)) + gained_xp
	var new_tier: int = clampi(int(int(out["xp"]) / META_XP_PER_TIER), 0, MAX_META_TIER)
	out["unlock_tier"] = maxi(int(out.get("unlock_tier", 0)), new_tier)
	out["runs_started"] = int(out.get("runs_started", 0)) + 1
	if won:
		out["runs_won"] = int(out.get("runs_won", 0)) + 1
	out["best_row"] = maxi(int(out.get("best_row", 0)), int(run_result.get("row_reached", 0)))
	out["last_xp_gained"] = gained_xp
	return out


func start_new_run(p_seed: int, p_meta_tier: int = 0) -> void:
	load_content()
	run_seed = p_seed if p_seed != 0 else 1
	meta_tier = clampi(p_meta_tier, 0, MAX_META_TIER)
	var mb := get_meta_bonuses(meta_tier)
	active = true
	completed = false
	victory = false
	max_lives = BASE_LIVES + int(mb["max_lives"])
	lives = max_lives
	run_kibble = BASE_KIBBLE + int(mb["starting_kibble"])
	run_fishcoin_earned = 0
	current_row = -1
	current_node_id = ""
	visited_nodes = []
	relics = []
	deck = []
	next_card_uid = 1
	in_fight = false
	fight_wave = 0
	placed_buildings = []
	pending_phase = "map"
	pending_card_rewards = []
	pending_relic_rewards = []
	pending_shop = {}
	pending_event_id = ""
	nodes_cleared = 0
	elites_cleared = 0
	bosses_cleared = 0

	for cid in starter_deck_ids:
		add_card_to_deck(str(cid), false)
	_generate_branching_map()


func _generate_branching_map() -> void:
	map_nodes.clear()
	map_rows.clear()
	var rng := _make_rng(101)
	for r in range(TOTAL_ROWS):
		var act: int = int(r / ROWS_PER_ACT)
		var row_in_act: int = r % ROWS_PER_ACT
		var lane_count: int = 1 if row_in_act == ROWS_PER_ACT - 1 else (2 + (rng.randi() % 2))
		var row_ids: Array = []
		for lane in range(lane_count):
			var nid := "r%d_l%d" % [r, lane]
			var ntype := _pick_node_type(r, row_in_act, lane, rng)
			var act_maps: Array = ACT_MAPS[clampi(act, 0, ACT_MAPS.size() - 1)]
			var map_id: String = str(act_maps[clampi(row_in_act, 0, act_maps.size() - 1)])
			map_nodes[nid] = {
				"id": nid,
				"row": r,
				"act": act + 1,
				"lane": lane,
				"type": ntype,
				"map_id": map_id,
				"waves": 4 + act * 2 + (2 if ntype == "elite" else (3 if ntype == "boss" else 0)),
				"next": [],
				"cleared": false
			}
			row_ids.append(nid)
		map_rows.append(row_ids)

	# Connect every node in row r to 1..2 nodes in row r+1; ensure every node in r+1 has >=1 parent
	for r in range(TOTAL_ROWS - 1):
		var cur_row: Array = map_rows[r]
		var nxt_row: Array = map_rows[r + 1]
		var has_parent: Dictionary = {}
		for i in range(cur_row.size()):
			var nid: String = cur_row[i]
			var primary: int = clampi(int(round(float(i) * float(nxt_row.size() - 1) / maxf(1.0, float(cur_row.size() - 1)))), 0, nxt_row.size() - 1)
			var targets: Array = [nxt_row[primary]]
			has_parent[nxt_row[primary]] = true
			if nxt_row.size() > 1 and rng.randf() < 0.55:
				var alt: int = (primary + (1 if rng.randf() < 0.5 else -1) + nxt_row.size()) % nxt_row.size()
				if not (nxt_row[alt] in targets):
					targets.append(nxt_row[alt])
					has_parent[nxt_row[alt]] = true
			map_nodes[nid]["next"] = targets
		for nxt_id in nxt_row:
			if not has_parent.has(nxt_id):
				var parent_id: String = cur_row[rng.randi() % cur_row.size()]
				var t: Array = map_nodes[parent_id]["next"]
				if not (nxt_id in t):
					t.append(nxt_id)
					map_nodes[parent_id]["next"] = t


func _pick_node_type(row: int, row_in_act: int, lane: int, rng: RandomNumberGenerator) -> String:
	if row_in_act == ROWS_PER_ACT - 1:
		return "boss"
	if row_in_act == 0:
		return "fight"
	if row_in_act == 3:
		return "campfire" if lane == 0 else ("shop" if lane == 1 else "campfire")
	var roll := rng.randf()
	if row_in_act == 2:
		if roll < 0.35:
			return "elite"
		elif roll < 0.60:
			return "event"
		elif roll < 0.80:
			return "shop"
		return "fight"
	# row_in_act == 1
	if roll < 0.45:
		return "fight"
	elif roll < 0.72:
		return "event"
	elif roll < 0.88:
		return "shop"
	return "elite"


func get_available_nodes() -> Array:
	if not active or pending_phase != "map":
		return []
	if current_row < 0:
		return map_rows[0].duplicate() if map_rows.size() > 0 else []
	if not map_nodes.has(current_node_id):
		return []
	return (map_nodes[current_node_id].get("next", []) as Array).duplicate()


func add_card_to_deck(card_id: String, upgraded: bool = false) -> Dictionary:
	if not cards_db.has(card_id):
		return {}
	var entry := {
		"uid": next_card_uid,
		"card_id": card_id,
		"upgraded": upgraded
	}
	next_card_uid += 1
	deck.append(entry)
	return entry


func remove_card_from_deck(uid: int) -> bool:
	if deck.size() <= 4:
		return false
	for i in range(deck.size()):
		if int(deck[i]["uid"]) == uid:
			deck.remove_at(i)
			return true
	return false


func upgrade_card_in_deck(uid: int) -> bool:
	for i in range(deck.size()):
		if int(deck[i]["uid"]) == uid:
			if bool(deck[i].get("upgraded", false)):
				return false
			deck[i]["upgraded"] = true
			return true
	return false


func add_relic(relic_id: String) -> bool:
	if not relics_db.has(relic_id) or (relic_id in relics):
		return false
	relics.append(relic_id)
	var r: Dictionary = relics_db[relic_id]
	if str(r.get("effect_type", "")) == "max_lives":
		var bonus := int(r.get("value", 0))
		max_lives += bonus
		lives = mini(max_lives, lives + bonus)
	return true


func get_relic_bonus(effect_type: String) -> float:
	var total: float = 0.0
	for rid in relics:
		var r: Dictionary = relics_db.get(rid, {})
		if str(r.get("effect_type", "")) == effect_type:
			total += float(r.get("value", 0.0))
	return total


func get_combat_modifiers() -> Dictionary:
	return {
		"attack_speed_mult": 1.0 + get_relic_bonus("attack_speed_pct"),
		"damage_mult": 1.0 + get_relic_bonus("damage_pct"),
		"range_mult": 1.0 + get_relic_bonus("range_pct"),
		"blast_damage_mult": 1.0 + get_relic_bonus("blast_damage_pct"),
		"slow_duration_mult": 1.0 + get_relic_bonus("slow_duration_pct"),
		"boss_damage_mult": 1.0 + get_relic_bonus("boss_damage_pct"),
		"leak_shield": int(get_relic_bonus("leak_shield")),
		"building_radius_mult": 1.0 + get_relic_bonus("building_radius_pct")
	}


## Every aura_type used by building cards must be listed here with a handler.
## Spatial (radius > 0) auras buff cats standing inside the radius in the fight
## sim (SimMatch.refresh_expedition_building_auras). Global (radius 0) auras are
## paid out by the Expedition itself: kibble_per_wave / heal_lives in end_wave(),
## energy_per_wave in draw_hand().
const SPATIAL_BUILDING_AURAS: Array = ["attack_speed", "damage_bonus", "range_bonus"]
const GLOBAL_BUILDING_AURAS: Array = ["kibble_per_wave", "heal_lives", "energy_per_wave"]


static func handled_building_aura_types() -> Array:
	var out: Array = []
	out.append_array(SPATIAL_BUILDING_AURAS)
	out.append_array(GLOBAL_BUILDING_AURAS)
	return out


## Effective radius of a placed building (Catnip Pouch relic widens it).
func get_building_radius(b: Dictionary) -> float:
	return float(b.get("radius", 0.0)) * (1.0 + get_relic_bonus("building_radius_pct"))


## Building aura bonuses at a position.
## Stacking rule: buildings with the same aura_type do not stack; only the
## strongest one covering the spot applies. Different aura types stack.
func get_building_auras_at(pos: Vector2) -> Dictionary:
	var best := {"attack_speed": 0.0, "damage_bonus": 0.0, "range_bonus": 0.0}
	for b in placed_buildings:
		var r := get_building_radius(b)
		if r <= 0.0:
			continue
		var atype := str(b.get("aura_type", ""))
		if not (atype in SPATIAL_BUILDING_AURAS):
			continue
		var bpos := Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))
		if bpos.distance_to(pos) <= r:
			var val := float(b.get("aura_value", 0.0))
			if val > float(best[atype]):
				best[atype] = val
	return {
		"attack_speed_bonus": float(best["attack_speed"]),
		"damage_bonus": float(best["damage_bonus"]),
		"range_bonus": float(best["range_bonus"])
	}


func enter_node(node_id: String) -> Dictionary:
	var avail := get_available_nodes()
	if not (node_id in avail):
		return {"ok": false, "reason": "node_not_available"}
	var node: Dictionary = map_nodes[node_id]
	current_node_id = node_id
	current_row = int(node["row"])
	visited_nodes.append(node_id)
	var ntype := str(node["type"])
	match ntype:
		"fight", "elite", "boss":
			begin_fight(node_id)
			return {"ok": true, "phase": "fight", "node": node}
		"shop":
			_open_shop(node_id)
			return {"ok": true, "phase": "shop", "shop": pending_shop}
		"campfire":
			pending_phase = "campfire"
			return {"ok": true, "phase": "campfire"}
		"event":
			_open_event(node_id)
			return {"ok": true, "phase": "event", "event": events_db.get(pending_event_id, {})}
	return {"ok": false, "reason": "unknown_node_type"}


func begin_fight(node_id: String) -> void:
	in_fight = true
	pending_phase = "fight"
	fight_wave = 0
	placed_buildings = []
	cats_played_this_fight = 0
	spells_played_this_wave = 0
	run_kibble += int(get_relic_bonus("starting_kibble"))
	draw_pile = []
	for c in deck:
		draw_pile.append(c.duplicate(true))
	hand = []
	discard_pile = []
	_shuffle_array(draw_pile, _make_rng(700 + current_row * 31 + nodes_cleared))
	draw_hand(1)


func draw_hand(wave_index: int) -> Array:
	fight_wave = wave_index
	spells_played_this_wave = 0
	# Discard remaining hand
	for c in hand:
		discard_pile.append(c)
	hand = []
	var building_energy: int = 0
	for b in placed_buildings:
		if str(b.get("aura_type", "")) == "energy_per_wave":
			building_energy += int(b.get("aura_value", 0))
	max_energy = BASE_ENERGY + int(get_relic_bonus("max_energy")) + building_energy
	energy = max_energy
	var draw_count: int = BASE_HAND_SIZE + int(get_relic_bonus("hand_size"))
	for _i in range(draw_count):
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile = discard_pile.duplicate(true)
			discard_pile.clear()
			_shuffle_array(draw_pile, _make_rng(900 + current_row * 53 + wave_index * 17))
		hand.append(draw_pile.pop_back())
	return hand


func get_card_effective_costs(card_inst: Dictionary) -> Dictionary:
	var cdef: Dictionary = cards_db.get(str(card_inst.get("card_id", "")), {})
	var upg: bool = bool(card_inst.get("upgraded", false))
	var ecost: int = int(cdef.get("upgraded_energy_cost" if upg else "energy_cost", 1))
	var kcost: int = int(cdef.get("upgraded_kibble_cost" if upg else "kibble_cost", 0))
	var ctype := str(cdef.get("type", "cat"))
	if ctype == "spell" and spells_played_this_wave == 0 and get_relic_bonus("free_first_spell") >= 1.0:
		ecost = 0
	if ctype == "cat" and cats_played_this_fight == 0:
		var disc := get_relic_bonus("first_cat_discount_pct")
		if disc > 0.0:
			kcost = int(round(float(kcost) * (1.0 - disc)))
	return {"energy": maxi(0, ecost), "kibble": maxi(0, kcost)}


func play_card(hand_index: int, target_pos: Vector2 = Vector2.ZERO, match_sim = null) -> Dictionary:
	if not in_fight or hand_index < 0 or hand_index >= hand.size():
		return {"ok": false, "reason": "invalid_hand_index"}
	var inst: Dictionary = hand[hand_index]
	var cdef: Dictionary = cards_db.get(str(inst["card_id"]), {})
	if cdef.is_empty():
		return {"ok": false, "reason": "unknown_card"}
	var costs := get_card_effective_costs(inst)
	if energy < int(costs["energy"]):
		return {"ok": false, "reason": "not_enough_energy"}
	if run_kibble < int(costs["kibble"]):
		return {"ok": false, "reason": "not_enough_kibble"}

	energy -= int(costs["energy"])
	run_kibble -= int(costs["kibble"])
	var ctype := str(cdef.get("type", "cat"))
	var upg: bool = bool(inst.get("upgraded", false))

	if ctype == "cat":
		cats_played_this_fight += 1
		if match_sim != null and match_sim.has_method("place_tower"):
			match_sim.economy.kibble += int(costs["kibble"])
			match_sim.place_tower(str(cdef.get("cat_id", "pip")), target_pos)
	elif ctype == "spell":
		spells_played_this_wave += 1
		if match_sim != null and match_sim.has_method("apply_expedition_spell"):
			match_sim.apply_expedition_spell(str(cdef.get("trick_id", "")), target_pos, cdef.get("effect", {}), upg)
		elif match_sim != null and match_sim.has_method("use_trick"):
			match_sim.use_trick(str(cdef.get("trick_id", "")), target_pos)
	elif ctype == "building":
		var aval := float(cdef.get("upgraded_aura_value" if upg else "aura_value", 0.0))
		placed_buildings.append({
			"building_id": str(cdef.get("building_id", "")),
			"aura_type": str(cdef.get("aura_type", "")),
			"aura_value": aval,
			"radius": float(cdef.get("aura_radius", 0.0)),
			"x": target_pos.x,
			"y": target_pos.y
		})

	hand.remove_at(hand_index)
	discard_pile.append(inst)
	return {"ok": true, "type": ctype, "card_id": str(inst["card_id"]), "energy_left": energy, "kibble_left": run_kibble}


func end_wave(leaked_damage: int = 0) -> Dictionary:
	if not in_fight:
		return {"ok": false}
	var shield: int = int(get_relic_bonus("leak_shield"))
	var eff_leak: int = maxi(0, leaked_damage - shield) if leaked_damage > 0 else 0
	lives = maxi(0, lives - eff_leak)
	var act_num: int = int(map_nodes.get(current_node_id, {}).get("act", 1))
	var kibble_gain: int = 55 + act_num * 18
	var heal_gain: int = 0
	for b in placed_buildings:
		var atype := str(b.get("aura_type", ""))
		if atype == "kibble_per_wave":
			kibble_gain += int(b.get("aura_value", 0))
		elif atype == "heal_lives":
			heal_gain += int(b.get("aura_value", 0))
	if leaked_damage == 0:
		kibble_gain += int(get_relic_bonus("no_leak_kibble"))
	run_kibble += kibble_gain
	if heal_gain > 0 and lives > 0:
		lives = mini(max_lives, lives + heal_gain)
	return {"ok": true, "lives": lives, "kibble_gain": kibble_gain, "heal_gain": heal_gain}


func complete_fight(won: bool, extra_lives_lost: int = 0) -> Dictionary:
	if not in_fight:
		return {"ok": false}
	in_fight = false
	lives = maxi(0, lives - extra_lives_lost)
	if not won or lives <= 0:
		active = false
		completed = true
		victory = false
		pending_phase = "finished"
		return {"ok": true, "victory": false, "finished": true, "fishcoin": run_fishcoin_earned}

	var node: Dictionary = map_nodes[current_node_id]
	node["cleared"] = true
	nodes_cleared += 1
	var ntype := str(node["type"])
	var act: int = int(node["act"])
	var kibble_reward: int = 70 + act * 25 + (40 if ntype == "elite" else (80 if ntype == "boss" else 0))
	if ntype == "elite":
		elites_cleared += 1
		kibble_reward += int(get_relic_bonus("elite_bonus_kibble"))
	elif ntype == "boss":
		bosses_cleared += 1
	run_kibble += kibble_reward
	var fc_base: int = 12 + act * 6 + (12 if ntype == "elite" else (25 if ntype == "boss" else 0))
	run_fishcoin_earned += int(round(float(fc_base) * (1.0 + get_relic_bonus("fishcoin_bonus_pct"))))

	if current_row >= TOTAL_ROWS - 1:
		active = false
		completed = true
		victory = true
		pending_phase = "finished"
		return {"ok": true, "victory": true, "finished": true, "fishcoin": run_fishcoin_earned}

	# Generate card rewards (and relic rewards on elite/boss)
	var rng := _make_rng(1400 + current_row * 97 + nodes_cleared * 13)
	var choice_count: int = 3 + int(get_relic_bonus("extra_reward_choice"))
	pending_card_rewards = _roll_cards(choice_count, rng, ntype == "boss")
	pending_relic_rewards = []
	if ntype == "elite" or ntype == "boss":
		pending_relic_rewards = _roll_relics(2, rng)
	pending_phase = "rewards"
	return {
		"ok": true,
		"finished": false,
		"kibble_reward": kibble_reward,
		"card_rewards": pending_card_rewards,
		"relic_rewards": pending_relic_rewards
	}


func pick_card_reward(choice_index: int) -> Dictionary:
	if pending_phase != "rewards":
		return {"ok": false}
	if choice_index >= 0 and choice_index < pending_card_rewards.size():
		add_card_to_deck(str(pending_card_rewards[choice_index]), false)
	pending_card_rewards = []
	if pending_relic_rewards.is_empty():
		pending_phase = "map"
	return {"ok": true, "phase": pending_phase}


func pick_relic_reward(choice_index: int) -> Dictionary:
	if pending_phase != "rewards":
		return {"ok": false}
	if choice_index >= 0 and choice_index < pending_relic_rewards.size():
		add_relic(str(pending_relic_rewards[choice_index]))
	pending_relic_rewards = []
	if pending_card_rewards.is_empty():
		pending_phase = "map"
	return {"ok": true, "phase": pending_phase}


func skip_rewards() -> void:
	pending_card_rewards = []
	pending_relic_rewards = []
	if pending_phase == "rewards":
		pending_phase = "map"


func campfire_heal() -> Dictionary:
	if pending_phase != "campfire":
		return {"ok": false}
	var heal: int = 6 + int(get_relic_bonus("campfire_heal_bonus"))
	lives = mini(max_lives, lives + heal)
	map_nodes[current_node_id]["cleared"] = true
	nodes_cleared += 1
	pending_phase = "map"
	return {"ok": true, "healed": heal, "lives": lives}


func campfire_upgrade(card_uid: int) -> Dictionary:
	if pending_phase != "campfire":
		return {"ok": false}
	if not upgrade_card_in_deck(card_uid):
		return {"ok": false, "reason": "cannot_upgrade"}
	map_nodes[current_node_id]["cleared"] = true
	nodes_cleared += 1
	pending_phase = "map"
	return {"ok": true, "upgraded_uid": card_uid}


func _open_shop(_node_id: String) -> void:
	var rng := _make_rng(2100 + current_row * 71 + nodes_cleared * 19)
	var disc := 1.0 - get_relic_bonus("shop_discount_pct")
	var shop_cards: Array = []
	for cid in _roll_cards(4, rng, false):
		var cdef: Dictionary = cards_db[cid]
		var base_p: int = 55 if str(cdef.get("rarity", "common")) == "common" else (85 if str(cdef.get("rarity")) == "uncommon" else 120)
		shop_cards.append({"card_id": cid, "price": int(round(float(base_p) * disc)), "sold": false})
	var shop_relics: Array = []
	for rid in _roll_relics(2, rng):
		var rdef: Dictionary = relics_db[rid]
		var base_r: int = 110 if str(rdef.get("rarity", "common")) == "common" else (150 if str(rdef.get("rarity")) == "uncommon" else 190)
		shop_relics.append({"relic_id": rid, "price": int(round(float(base_r) * disc)), "sold": false})
	pending_shop = {
		"cards": shop_cards,
		"relics": shop_relics,
		"remove_price": int(round(75.0 * disc)),
		"removed_used": false
	}
	pending_phase = "shop"


func shop_buy_card(idx: int) -> Dictionary:
	if pending_phase != "shop":
		return {"ok": false}
	var sc: Array = pending_shop.get("cards", [])
	if idx < 0 or idx >= sc.size() or bool(sc[idx].get("sold", false)):
		return {"ok": false}
	var price: int = int(sc[idx]["price"])
	if run_kibble < price:
		return {"ok": false, "reason": "not_enough_kibble"}
	run_kibble -= price
	sc[idx]["sold"] = true
	add_card_to_deck(str(sc[idx]["card_id"]), false)
	return {"ok": true, "kibble": run_kibble}


func shop_buy_relic(idx: int) -> Dictionary:
	if pending_phase != "shop":
		return {"ok": false}
	var sr: Array = pending_shop.get("relics", [])
	if idx < 0 or idx >= sr.size() or bool(sr[idx].get("sold", false)):
		return {"ok": false}
	var price: int = int(sr[idx]["price"])
	if run_kibble < price:
		return {"ok": false, "reason": "not_enough_kibble"}
	run_kibble -= price
	sr[idx]["sold"] = true
	add_relic(str(sr[idx]["relic_id"]))
	return {"ok": true, "kibble": run_kibble}


func shop_remove_card(uid: int) -> Dictionary:
	if pending_phase != "shop" or bool(pending_shop.get("removed_used", false)):
		return {"ok": false}
	var price: int = int(pending_shop.get("remove_price", 75))
	if run_kibble < price:
		return {"ok": false, "reason": "not_enough_kibble"}
	if not remove_card_from_deck(uid):
		return {"ok": false, "reason": "min_deck_size"}
	run_kibble -= price
	pending_shop["removed_used"] = true
	return {"ok": true, "kibble": run_kibble}


func leave_shop() -> void:
	if pending_phase != "shop":
		return
	map_nodes[current_node_id]["cleared"] = true
	nodes_cleared += 1
	pending_shop = {}
	pending_phase = "map"


func _open_event(_node_id: String) -> void:
	var rng := _make_rng(3100 + current_row * 67 + nodes_cleared * 23)
	var keys := events_db.keys()
	keys.sort()
	pending_event_id = str(keys[rng.randi() % keys.size()]) if not keys.is_empty() else ""
	pending_phase = "event"


func resolve_event(choice_id: String) -> Dictionary:
	if pending_phase != "event" or not events_db.has(pending_event_id):
		return {"ok": false}
	var ev: Dictionary = events_db[pending_event_id]
	var chosen: Dictionary = {}
	for ch in ev.get("choices", []):
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "reason": "invalid_choice"}
	var rng := _make_rng(3500 + current_row * 43 + nodes_cleared * 11)
	if chosen.has("lives_delta"):
		lives = clampi(lives + int(chosen["lives_delta"]), 1, max_lives)
	if chosen.has("kibble_delta"):
		run_kibble = maxi(0, run_kibble + int(chosen["kibble_delta"]))
	if chosen.has("fishcoin_delta"):
		run_fishcoin_earned += int(chosen["fishcoin_delta"])
	if bool(chosen.get("grant_relic", false)):
		var rolled := _roll_relics(1, rng)
		if not rolled.is_empty():
			add_relic(str(rolled[0]))
	if bool(chosen.get("upgrade_random_card", false)):
		for c in deck:
			if not bool(c.get("upgraded", false)):
				c["upgraded"] = true
				break
	if bool(chosen.get("remove_weakest_card", false)) and deck.size() > 4:
		deck.remove_at(0)
	if bool(chosen.get("grant_rare_card", false)):
		var rares := _roll_cards(1, rng, true)
		if not rares.is_empty():
			add_card_to_deck(str(rares[0]), false)

	map_nodes[current_node_id]["cleared"] = true
	nodes_cleared += 1
	pending_event_id = ""
	pending_phase = "map"
	return {"ok": true, "lives": lives, "kibble": run_kibble}


func _roll_cards(count: int, rng: RandomNumberGenerator, prefer_rare: bool) -> Array:
	var pool: Array = []
	var keys := cards_db.keys()
	keys.sort()
	for k in keys:
		var c: Dictionary = cards_db[k]
		if int(c.get("unlock_tier", 0)) <= meta_tier:
			if (not prefer_rare) or str(c.get("rarity", "common")) == "rare":
				pool.append(k)
	if pool.is_empty():
		for k in keys:
			if int(cards_db[k].get("unlock_tier", 0)) <= meta_tier:
				pool.append(k)
	_shuffle_array(pool, rng)
	return pool.slice(0, mini(count, pool.size()))


func _roll_relics(count: int, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	var keys := relics_db.keys()
	keys.sort()
	for k in keys:
		var r: Dictionary = relics_db[k]
		if int(r.get("unlock_tier", 0)) <= meta_tier and not (k in relics):
			pool.append(k)
	_shuffle_array(pool, rng)
	return pool.slice(0, mini(count, pool.size()))


func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"active": active,
		"completed": completed,
		"victory": victory,
		"run_seed": run_seed,
		"meta_tier": meta_tier,
		"lives": lives,
		"max_lives": max_lives,
		"run_kibble": run_kibble,
		"run_fishcoin_earned": run_fishcoin_earned,
		"current_row": current_row,
		"current_node_id": current_node_id,
		"visited_nodes": visited_nodes.duplicate(),
		"map_nodes": map_nodes.duplicate(true),
		"map_rows": map_rows.duplicate(true),
		"deck": deck.duplicate(true),
		"next_card_uid": next_card_uid,
		"relics": relics.duplicate(),
		"in_fight": in_fight,
		"fight_wave": fight_wave,
		"energy": energy,
		"max_energy": max_energy,
		"draw_pile": draw_pile.duplicate(true),
		"hand": hand.duplicate(true),
		"discard_pile": discard_pile.duplicate(true),
		"placed_buildings": placed_buildings.duplicate(true),
		"spells_played_this_wave": spells_played_this_wave,
		"cats_played_this_fight": cats_played_this_fight,
		"pending_phase": pending_phase,
		"pending_card_rewards": pending_card_rewards.duplicate(),
		"pending_relic_rewards": pending_relic_rewards.duplicate(),
		"pending_shop": pending_shop.duplicate(true),
		"pending_event_id": pending_event_id,
		"nodes_cleared": nodes_cleared,
		"elites_cleared": elites_cleared,
		"bosses_cleared": bosses_cleared
	}


func deserialize(d: Dictionary) -> bool:
	load_content()
	if d.is_empty() or int(d.get("schema_version", 0)) != SCHEMA_VERSION:
		return false
	active = bool(d.get("active", false))
	completed = bool(d.get("completed", false))
	victory = bool(d.get("victory", false))
	run_seed = int(d.get("run_seed", 1))
	meta_tier = int(d.get("meta_tier", 0))
	lives = int(d.get("lives", BASE_LIVES))
	max_lives = int(d.get("max_lives", BASE_LIVES))
	run_kibble = int(d.get("run_kibble", BASE_KIBBLE))
	run_fishcoin_earned = int(d.get("run_fishcoin_earned", 0))
	current_row = int(d.get("current_row", -1))
	current_node_id = str(d.get("current_node_id", ""))
	visited_nodes = (d.get("visited_nodes", []) as Array).duplicate()
	map_nodes = (d.get("map_nodes", {}) as Dictionary).duplicate(true)
	map_rows = (d.get("map_rows", []) as Array).duplicate(true)
	deck = (d.get("deck", []) as Array).duplicate(true)
	next_card_uid = int(d.get("next_card_uid", deck.size() + 1))
	relics = (d.get("relics", []) as Array).duplicate()
	in_fight = bool(d.get("in_fight", false))
	fight_wave = int(d.get("fight_wave", 0))
	energy = int(d.get("energy", BASE_ENERGY))
	max_energy = int(d.get("max_energy", BASE_ENERGY))
	draw_pile = (d.get("draw_pile", []) as Array).duplicate(true)
	hand = (d.get("hand", []) as Array).duplicate(true)
	discard_pile = (d.get("discard_pile", []) as Array).duplicate(true)
	placed_buildings = (d.get("placed_buildings", []) as Array).duplicate(true)
	spells_played_this_wave = int(d.get("spells_played_this_wave", 0))
	cats_played_this_fight = int(d.get("cats_played_this_fight", 0))
	pending_phase = str(d.get("pending_phase", "map"))
	pending_card_rewards = (d.get("pending_card_rewards", []) as Array).duplicate()
	pending_relic_rewards = (d.get("pending_relic_rewards", []) as Array).duplicate()
	pending_shop = (d.get("pending_shop", {}) as Dictionary).duplicate(true)
	pending_event_id = str(d.get("pending_event_id", ""))
	nodes_cleared = int(d.get("nodes_cleared", 0))
	elites_cleared = int(d.get("elites_cleared", 0))
	bosses_cleared = int(d.get("bosses_cleared", 0))
	return true


func compute_deck_power() -> float:
	var total: float = 0.0
	for inst in deck:
		var cdef: Dictionary = cards_db.get(str(inst["card_id"]), {})
		var base_p := float(cdef.get("power_score", 1.0))
		if bool(inst.get("upgraded", false)):
			base_p *= 1.22
		total += base_p
	var avg_p: float = total / maxf(1.0, float(deck.size()))
	var mods := get_combat_modifiers()
	var relic_mult: float = (
		float(mods["attack_speed_mult"]) *
		float(mods["damage_mult"]) *
		(1.0 + 0.07 * get_relic_bonus("max_energy")) *
		(1.0 + 0.04 * get_relic_bonus("hand_size")) *
		(1.0 + 0.05 * get_relic_bonus("free_first_spell"))
	)
	return avg_p * relic_mult * (1.0 + minf(0.35, float(deck.size() - 6) * 0.03))


static func simulate_run(p_seed: int, strategy: String = "balanced", p_meta_tier: int = 0) -> Dictionary:
	var exp = load("res://sim/expedition.gd").new()
	exp.start_new_run(p_seed, p_meta_tier)
	var sim_rng: RandomNumberGenerator = exp._make_rng(9999)
	while exp.active and not exp.completed:
		var avail: Array = exp.get_available_nodes()
		if avail.is_empty():
			break
		var chosen_id: String = str(avail[0])
		if strategy == "greedy_elite":
			for nid in avail:
				if str(exp.map_nodes[nid]["type"]) == "elite":
					chosen_id = str(nid)
					break
		elif strategy == "balanced":
			for nid in avail:
				var nt := str(exp.map_nodes[nid]["type"])
				if exp.lives < 12 and nt == "campfire":
					chosen_id = str(nid)
					break
				elif nt == "shop" and exp.run_kibble >= 180:
					chosen_id = str(nid)
					break
		exp.enter_node(chosen_id)
		match exp.pending_phase:
			"fight":
				var node: Dictionary = exp.map_nodes[chosen_id]
				var waves: int = int(node["waves"])
				var act: int = int(node["act"])
				var ntype := str(node["type"])
				for w in range(1, waves + 1):
					exp.draw_hand(w)
					var played: int = 0
					var idx: int = 0
					while idx < exp.hand.size():
						var cdef: Dictionary = exp.cards_db.get(str(exp.hand[idx]["card_id"]), {})
						var ct := str(cdef.get("type", "cat"))
						var want := true
						if strategy == "cats_only" and ct != "cat":
							want = false
						if want:
							var res: Dictionary = exp.play_card(idx, Vector2(120.0 + played * 20.0, 120.0))
							if bool(res.get("ok", false)):
								played += 1
								continue
						idx += 1
					var deck_p: float = float(exp.compute_deck_power()) + float(played) * 0.14
					var wave_req: float = 1.12 + float(act - 1) * 0.31 + float(w) * 0.045 + (0.22 if ntype == "elite" else (0.38 if ntype == "boss" else 0.0))
					var variance: float = (sim_rng.randf() - 0.5) * 0.30
					var deficit: float = wave_req - (deck_p + variance)
					var leak := int(ceil(deficit * 3.5)) if deficit > 0.0 else 0
					exp.end_wave(leak)
					if exp.lives <= 0:
						break
				exp.complete_fight(exp.lives > 0)
				if exp.pending_phase == "rewards":
					if not exp.pending_card_rewards.is_empty():
						var pick := 0
						if strategy == "economy_buildings":
							for i in range(exp.pending_card_rewards.size()):
								if str(exp.cards_db[exp.pending_card_rewards[i]].get("type", "")) == "building":
									pick = i
									break
						exp.pick_card_reward(pick)
					if not exp.pending_relic_rewards.is_empty():
						exp.pick_relic_reward(0)
			"campfire":
				if exp.lives < int(exp.max_lives * 0.7):
					exp.campfire_heal()
				else:
					var upgraded := false
					for c in exp.deck:
						if not bool(c.get("upgraded", false)):
							exp.campfire_upgrade(int(c["uid"]))
							upgraded = true
							break
					if not upgraded:
						exp.campfire_heal()
			"shop":
				if exp.pending_shop.has("relics") and (exp.pending_shop["relics"] as Array).size() > 0:
					exp.shop_buy_relic(0)
				if exp.pending_shop.has("cards") and (exp.pending_shop["cards"] as Array).size() > 0:
					exp.shop_buy_card(0)
				exp.leave_shop()
			"event":
				var ev: Dictionary = exp.events_db.get(exp.pending_event_id, {})
				var chs: Array = ev.get("choices", [])
				if not chs.is_empty():
					exp.resolve_event(str(chs[0]["id"]))
	return {
		"seed": p_seed,
		"strategy": strategy,
		"victory": exp.victory,
		"row_reached": exp.current_row + 1,
		"nodes_cleared": exp.nodes_cleared,
		"elites_cleared": exp.elites_cleared,
		"bosses_cleared": exp.bosses_cleared,
		"relics": exp.relics.duplicate(),
		"deck_size": exp.deck.size(),
		"fishcoin": exp.run_fishcoin_earned
	}
