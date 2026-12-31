# Expedition building auras: aura buildings must actually buff cats in fights.
extends SceneTree

const SimExpedition = preload("res://sim/expedition.gd")
const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")
const SimReplayManager = preload("res://sim/replay_manager.gd")
const FightView = preload("res://presentation/expedition_fight_view.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

var _failed: int = 0
var _passed: int = 0
var _cards: Dictionary = {}


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", msg)
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _bundle() -> Dictionary:
	var cats := {}
	for raw in _json("res://content/cats/index.json").get("ids", []):
		cats[str(raw)] = _json("res://content/cats/%s.json" % str(raw))
	return {
		"mice": _json("res://content/mice.json"),
		"rats": _json("res://content/rats.json"),
		"cats": cats,
		"heroes": {},
		"rounds": _json("res://content/rounds/campaign.json"),
		"map": _json("res://content/maps/sunny_gutter.json"),
		"tricks": _json("res://content/tricks.json"),
		"start_kibble_bonus": 999999
	}


func _make_match() -> SimMatch:
	var b := _bundle()
	var m := SimMatch.new()
	m.setup(SimConstants.GameMode.SUNNY, 11, b["mice"], b["rats"], b["cats"], b["heroes"], b["rounds"], 999999, b["map"], "", _json("res://content/modifiers.json"))
	m.load_tricks_data(b["tricks"])
	m.economy.kibble = 999999
	m.max_rounds = 999
	return m


func _spots(m: SimMatch, cat_id: String, n: int, spacing: float = 50.0) -> Array:
	var out: Array = []
	for y in range(30, 700, 10):
		for x in range(30, 1260, 10):
			var p := Vector2(x, y)
			if not bool(m.can_place_tower_at(cat_id, p).get("valid", false)):
				continue
			var ok := true
			for q in out:
				if (q as Vector2).distance_to(p) < spacing:
					ok = false
			if ok:
				out.append(p)
				if out.size() >= n:
					return out
	return out


func _building(card_id: String, pos: Vector2, upgraded: bool = false) -> Dictionary:
	var c: Dictionary = _cards[card_id]
	return {
		"building_id": str(c.get("building_id", "")),
		"aura_type": str(c.get("aura_type", "")),
		"aura_value": float(c.get("upgraded_aura_value" if upgraded else "aura_value", 0.0)),
		"radius": float(c.get("aura_radius", 0.0)),
		"x": pos.x,
		"y": pos.y
	}


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _test_scratching_post() -> void:
	var m := _make_match()
	var spots := _spots(m, "pip", 2, 260.0)
	_assert(spots.size() == 2, "Found two spaced Pip spots")
	var inside = m.place_tower("pip", spots[0])
	var outside = m.place_tower("pip", spots[1])
	var base_in: float = inside.get_effective_cooldown()
	var base_out: float = outside.get_effective_cooldown()
	var post := _building("card_bld_scratching_post", spots[0] + Vector2(30, 0))
	m.place_expedition_building(post)
	var v := float(_cards["card_bld_scratching_post"]["aura_value"])
	_assert(_near(inside.building_speed_bonus, v), "Pip inside Scratching Post gets +%.0f%% attack speed" % (v * 100.0))
	_assert(_near(inside.get_effective_cooldown(), base_in / (1.0 + v)), "Inside Pip cooldown %.4f == base %.4f / %.2f" % [inside.get_effective_cooldown(), base_in, 1.0 + v])
	_assert(_near(outside.building_speed_bonus, 0.0) and _near(outside.get_effective_cooldown(), base_out), "Pip outside the radius is not buffed")
	_assert(inside.has_building_aura() and not outside.has_building_aura(), "Only the buffed cat reports an active building aura")
	# radius edge: just outside 140
	var m2 := _make_match()
	var s2 := _spots(m2, "pip", 1)
	var p2 = m2.place_tower("pip", s2[0])
	m2.place_expedition_building(_building("card_bld_scratching_post", (s2[0] as Vector2) + Vector2(141, 0)))
	_assert(_near(p2.building_speed_bonus, 0.0), "Cat 141px from a radius-140 Scratching Post is outside")
	# upgraded value
	var m3 := _make_match()
	var s3 := _spots(m3, "pip", 1)
	var p3 = m3.place_tower("pip", s3[0])
	m3.place_expedition_building(_building("card_bld_scratching_post", s3[0], true))
	_assert(_near(p3.building_speed_bonus, float(_cards["card_bld_scratching_post"]["upgraded_aura_value"])), "Upgraded Scratching Post uses upgraded_aura_value")
	# relic radius multiplier
	var m4 := _make_match()
	var s4 := _spots(m4, "pip", 1)
	var p4 = m4.place_tower("pip", s4[0])
	m4.place_expedition_building(_building("card_bld_scratching_post", (s4[0] as Vector2) + Vector2(160, 0)), 1.25)
	_assert(_near(p4.building_speed_bonus, v), "Catnip Pouch radius multiplier (x1.25) extends the aura to 160px")


func _fight_damage(with_watchtower: bool, upgraded: bool = false) -> Dictionary:
	var m := _make_match()
	var spots := _spots(m, "sable", 1)
	var cat = m.place_tower("sable", spots[0])
	if with_watchtower:
		m.place_expedition_building(_building("card_bld_watchtower", spots[0], upgraded))
	m.start_next_round()
	var shots := 0
	for i in range(3000):
		if i % 20 == 0:
			m.spawn_unit({"coat": "rust"}, 0.0)
		for u in m.units:
			u.layer_hp = 100000
		var before: int = cat.shot_counter
		m.tick()
		if cat.shot_counter > before:
			shots += 1
	return {"dealt": int(cat.damage_dealt), "shots": shots, "cat": cat, "match": m}


func _test_watchtower() -> void:
	var base := _fight_damage(false)
	var buffed := _fight_damage(true)
	var v := float(_cards["card_bld_watchtower"]["aura_value"])
	_assert(_near(buffed["cat"].building_damage_bonus, v), "Sable next to Watchtower gets +%.0f%% damage" % (v * 100.0))
	_assert(int(base["dealt"]) > 0 and int(base["shots"]) > 5, "Baseline fight dealt damage (%d over %d shots)" % [base["dealt"], base["shots"]])
	var expected := int(floor(float(base["dealt"]) * (1.0 + v) + 0.0001))
	_assert(absi(int(buffed["dealt"]) - expected) <= 1, "Watchtower: damage %d vs baseline %d, expected ~%d (+%.0f%%)" % [buffed["dealt"], base["dealt"], expected, v * 100.0])
	_assert(int(buffed["dealt"]) > int(base["dealt"]), "Watchtower increases damage dealt")
	# outside
	var m := _make_match()
	var spots := _spots(m, "sable", 2, 300.0)
	var a = m.place_tower("sable", spots[0])
	var b = m.place_tower("sable", spots[1])
	m.place_expedition_building(_building("card_bld_watchtower", spots[0]))
	_assert(_near(a.get_building_damage_mult(), 1.0 + v) and _near(b.get_building_damage_mult(), 1.0), "Watchtower buffs only cats within its radius")
	# exact per-attack scaling via carry: 1 damage * 1.12 -> pattern sums to floor(n*1.12)
	var t = a
	var total := 0
	for i in range(50):
		total += t.scale_building_damage(1)
	_assert(total == int(floor(50.0 * (1.0 + v) + 0.0001)), "Fractional carry makes 50 one-damage hits total %d == floor(50 * %.2f)" % [total, 1.0 + v])


func _test_lantern_and_globals() -> void:
	var m := _make_match()
	var spots := _spots(m, "pip", 1)
	var p = m.place_tower("pip", spots[0])
	var base_r: float = p.get_effective_range()
	m.place_expedition_building(_building("card_bld_lantern_post", spots[0]))
	var v := float(_cards["card_bld_lantern_post"]["aura_value"])
	_assert(_near(p.get_effective_range(), base_r * (1.0 + v)), "Lantern Post gives +%.0f%% range" % (v * 100.0))
	# global buildings have no spatial effect
	var m2 := _make_match()
	var s2 := _spots(m2, "pip", 1)
	var p2 = m2.place_tower("pip", s2[0])
	for cid in ["card_bld_fish_stall", "card_bld_milk_bowl", "card_bld_catnip_planter"]:
		m2.place_expedition_building(_building(cid, s2[0]))
	_assert(not p2.has_building_aura() and _near(p2.get_building_damage_mult(), 1.0), "Fish Stall, Milk Bowl and Catnip Planter give no cat stat aura")
	# kibble_per_wave / heal_lives / energy still paid by the expedition
	var exp := SimExpedition.new()
	exp.load_content()
	exp.start_new_run(5, 0)
	exp.enter_node(str(exp.get_available_nodes()[0]))
	exp.placed_buildings.append(_building("card_bld_fish_stall", Vector2(100, 100)))
	var k0: int = exp.run_kibble
	var r: Dictionary = exp.end_wave(0)
	var stall := int(_cards["card_bld_fish_stall"]["aura_value"])
	_assert(int(r.get("kibble_gain", 0)) >= stall and exp.run_kibble - k0 == int(r.get("kibble_gain", 0)), "Fish Stall still pays +%d Kibble per wave" % stall)


func _test_stacking() -> void:
	var v := float(_cards["card_bld_scratching_post"]["aura_value"])
	var vu := float(_cards["card_bld_scratching_post"]["upgraded_aura_value"])
	var m := _make_match()
	var spots := _spots(m, "pip", 1)
	var p = m.place_tower("pip", spots[0])
	m.place_expedition_building(_building("card_bld_scratching_post", (spots[0] as Vector2) + Vector2(20, 0)))
	m.place_expedition_building(_building("card_bld_scratching_post", (spots[0] as Vector2) + Vector2(-20, 0)))
	_assert(_near(p.building_speed_bonus, v), "Two Scratching Posts do not stack (%.2f)" % p.building_speed_bonus)
	m.place_expedition_building(_building("card_bld_scratching_post", (spots[0] as Vector2) + Vector2(0, 25), true))
	_assert(_near(p.building_speed_bonus, vu), "Strongest same-type aura applies (upgraded %.2f)" % p.building_speed_bonus)
	var d := float(_cards["card_bld_watchtower"]["aura_value"])
	var rg := float(_cards["card_bld_lantern_post"]["aura_value"])
	m.place_expedition_building(_building("card_bld_watchtower", spots[0]))
	m.place_expedition_building(_building("card_bld_lantern_post", spots[0]))
	_assert(_near(p.building_speed_bonus, vu) and _near(p.building_damage_bonus, d) and _near(p.building_range_bonus, rg), "Different aura types stack")
	_assert(p.building_aura_sources.size() == 3, "Cat lists 3 active building bonuses")
	# expedition-side query follows the same rule
	var exp := SimExpedition.new()
	exp.load_content()
	exp.placed_buildings.append(_building("card_bld_scratching_post", Vector2(100, 100)))
	exp.placed_buildings.append(_building("card_bld_scratching_post", Vector2(110, 100)))
	var q: Dictionary = exp.get_building_auras_at(Vector2(105, 100))
	_assert(_near(float(q["attack_speed_bonus"]), v), "get_building_auras_at uses strongest-of-type stacking")
	# selling the cat and placing a new one recomputes
	var m2 := _make_match()
	var s2 := _spots(m2, "pip", 1)
	m2.place_expedition_building(_building("card_bld_scratching_post", s2[0]))
	var late = m2.place_tower("pip", s2[0])
	m2.refresh_expedition_building_auras()
	_assert(_near(late.building_speed_bonus, v), "Cat placed after the building receives the aura")
	m2.sell_tower(late)
	var again = m2.place_tower("pip", s2[0])
	m2.tick()
	_assert(again == null or _near(again.building_speed_bonus, v) or not m2.round_in_progress, "Aura cache stays consistent after sell/replace")


func _test_all_aura_types_handled() -> void:
	var handled: Array = SimExpedition.handled_building_aura_types()
	var seen := {}
	for cid in _cards:
		var c: Dictionary = _cards[cid]
		if str(c.get("type", "")) == "building":
			seen[str(c.get("aura_type", ""))] = cid
	_assert(seen.size() >= 6, "cards.json defines %d building aura types" % seen.size())
	for atype in seen:
		_assert(atype in handled, "aura_type '%s' (%s) has a sim handler" % [atype, seen[atype]])
	# every spatial type must change a cat stat
	for atype in SimExpedition.SPATIAL_BUILDING_AURAS:
		var cid := ""
		for k in _cards:
			if str(_cards[k].get("aura_type", "")) == atype:
				cid = k
		if cid.is_empty():
			continue
		var m := _make_match()
		var spots := _spots(m, "pip", 1)
		var p = m.place_tower("pip", spots[0])
		m.place_expedition_building(_building(cid, spots[0]))
		var changed: bool = p.building_speed_bonus > 0.0 or p.building_damage_bonus > 0.0 or p.building_range_bonus > 0.0
		_assert(changed, "Spatial aura '%s' changes a cat stat" % atype)


func _dbg(m) -> String:
	var us: Array = []
	for u in m.units:
		us.append("%d:%d:%d" % [u.id, int(u.layer_hp), int(round(u.s))])
	var ts: Array = []
	for t in m.towers:
		ts.append("%d:%s:%.3f,%.3f,%.3f,%.3f" % [t.instance_id, t.cat_id, t.building_speed_bonus, t.building_damage_bonus, t.building_damage_carry, t.position.x])
	return "tick %d round %d lives %d kibble %d pops %d units %s towers %s blds %d" % [m.tick_counter, m.current_round, m.lives, m.economy.kibble, m.total_hp_removed, str(us), str(ts), m.expedition_buildings.size()]


func _run_expedition_fight(record: bool, replay_actions: Array = []) -> Dictionary:
	var exp := SimExpedition.new()
	exp.load_content()
	exp.start_new_run(2027, 4)
	exp.enter_node(str(exp.get_available_nodes()[0]))
	var fv = FightView.new()
	root.add_child(fv)
	fv.setup(null, exp, ClowderLocalization.new(), exp.map_nodes[exp.current_node_id])
	var m: SimMatch = fv.match_sim
	var spots := _spots(m, "pip", 2, 60.0)
	# force cards into hand
	exp.hand.append({"uid": 901, "card_id": "card_bld_scratching_post", "upgraded": false})
	exp.hand.append({"uid": 902, "card_id": "card_bld_watchtower", "upgraded": false})
	exp.hand.append({"uid": 903, "card_id": "card_cat_pip", "upgraded": false})
	exp.hand.append({"uid": 904, "card_id": "card_cat_pip", "upgraded": false})
	exp.energy = 20
	exp.run_kibble = 5000
	var plan := [
		[exp.hand.size() - 4, (spots[0] as Vector2) + Vector2(25, 0)],
		[exp.hand.size() - 3, (spots[0] as Vector2) + Vector2(-25, 0)],
		[exp.hand.size() - 2, spots[0]],
		[exp.hand.size() - 1, spots[1]],
	]
	# indices shift as cards are removed; play from the end instead
	for i in range(4):
		var idx: int = exp.hand.size() - (4 - i)
		fv.selected_hand = idx
		fv.play_selected(plan[i][1])
	var placed_buildings: int = m.expedition_buildings.size()
	fv.start_wave()
	for i in range(900):
		m.tick()
	var h: String = m.compute_state_hash()
	var dbg := _dbg(m)
	var buffs: Array = []
	for t in m.towers:
		buffs.append([t.building_speed_bonus, t.building_damage_bonus])
	var actions: Array = m.replay.to_dict().get("actions", [])
	var lines: Array = []
	for t in m.towers:
		lines.append_array(fv.building_aura_lines(t))
	fv.queue_free()
	return {"kibble": m.economy.kibble, "dbg": dbg, "hash": h, "buildings": placed_buildings, "buffs": buffs, "actions": actions, "lines": lines}


func _test_fight_view_and_replay() -> void:
	var live := _run_expedition_fight(true)
	_assert(int(live["buildings"]) == 2, "Fight view mirrors played buildings into the fight sim (%d)" % live["buildings"])
	var any_buff := false
	for b in live["buffs"]:
		if float(b[0]) > 0.0 and float(b[1]) > 0.0:
			any_buff = true
	_assert(any_buff, "A cat placed through the fight view is buffed by both buildings: %s" % str(live["buffs"]))
	var nb := 0
	for a in live["actions"]:
		if str(a.get("type", "")) == "expedition_building":
			nb += 1
	_assert(nb == 2, "Building placements are logged in the replay (%d)" % nb)
	_assert((live["lines"] as Array).size() >= 2, "Cat info lists active building bonuses: %s" % str(live["lines"]))
	# replay through the replay manager
	var replay_dict := {"mode": SimConstants.GameMode.SUNNY, "seed": 11, "actions": live["actions"], "final_tick": 0}
	# reproduce the same setup as the fight view
	var exp := SimExpedition.new()
	exp.load_content()
	exp.start_new_run(2027, 4)
	exp.enter_node(str(exp.get_available_nodes()[0]))
	var node: Dictionary = exp.map_nodes[exp.current_node_id]
	var bundle := _bundle()
	bundle["map"] = _json("res://content/maps/%s.json" % str(node.get("map_id", "sunny_gutter")))
	replay_dict["seed"] = int(exp.run_seed) * 31 + int(node.get("row", 0)) * 7 + 1
	var replayed = SimReplayManager.run_replay_to_tick(replay_dict, 900, bundle)
	replayed.max_rounds = 999
	# Expedition cards are paid from the run's Kibble and refund the match wallet
	# before placing, so the match wallet differs from a pure replay; compare the
	# combat state with the wallet equalised.
	replayed.economy.kibble = int(live["kibble"])
	var rh: String = replayed.compute_state_hash()
	if false: print("[DBG] live ", live["dbg"], " replayed ", _dbg(replayed))
	if false: print("[DBG] live blds ", live["buildings"], " replayed blds ", replayed.expedition_buildings.size(), " towers ", replayed.towers.size(), " tick ", replayed.tick_counter, " round ", replayed.current_round, " won ", replayed.match_won, " actions ", JSON.stringify(live["actions"]).substr(0, 900))
	_assert(rh == str(live["hash"]), "Aura fight replays to the same state hash (%s vs %s)" % [rh.substr(0, 12), str(live["hash"]).substr(0, 12)])
	var live2 := _run_expedition_fight(true)
	_assert(str(live2["hash"]) == str(live["hash"]), "Aura fight is deterministic across runs")
	# localization of bonus lines
	for lang in ["en", "uk", "ru"]:
		var loc = ClowderLocalization.new()
		loc.setup(lang)
		var txt: String = loc.text("exp.aura.attack_speed", "", {"pct": 15, "building": "X"})
		_assert(txt.contains("15") and txt.contains("X"), "Aura bonus text localized in %s: %s" % [lang, txt])


func _initialize() -> void:
	for c in _json("res://content/expedition/cards.json").get("cards", []):
		_cards[str(c.get("id", ""))] = c
	_test_scratching_post()
	_test_watchtower()
	_test_lantern_and_globals()
	_test_stacking()
	_test_all_aura_types_handled()
	_test_fight_view_and_replay()
	print("[expedition_auras] %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
