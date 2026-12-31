class_name ExpeditionFightView
extends Control

## Playable Expedition fight. Runs a real SimMatch on the node's map and lets
## the player play hand cards: cat cards are placed on the alley, building
## cards drop an aura building, spell cards cast their effect. Waves are
## started one at a time; after each wave the Expedition's end_wave() pays
## Kibble / heals, and after the node's last wave complete_fight() runs and
## the reward phase begins. All rules stay in sim/ (expedition + match).

signal fight_finished(result: Dictionary)
signal state_changed

const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")
const WorldDraw = preload("res://presentation/world_draw.gd")
const ActorDraw = preload("res://presentation/actor_draw.gd")
const Round6Art = preload("res://presentation/round6_art.gd")
const CardView = preload("res://presentation/expedition_card_view.gd")
const CardText = preload("res://presentation/expedition_card_text.gd")

const WORLD_SIZE: Vector2 = Vector2(1280, 720)

var expedition = null
var localization = null
var modal = null
var match_sim = null
var node_data: Dictionary = {}
var total_waves: int = 4
var waves_done: int = 0
var selected_hand: int = -1
var finished: bool = false
var last_message: String = ""
var speed: float = 1.0

var world: Control = null
## Node2D the alley is drawn on. world_draw / actor_draw call
## draw_set_transform(..., identity) after rotated sprites, which would drop a
## scale set with draw_set_transform on the parent; a Node2D keeps its own
## transform, so the scaled alley, props and cats stay aligned.
var canvas: Node2D = null
var hand_row: HBoxContainer = null
var info_lbl: Label = null
var msg_lbl: Label = null
var start_btn: Button = null
var speed_btn: Button = null
var _world_draw = null
var _actor_draw = null
var _grass: Texture2D = null
var _cobble: Texture2D = null
var _props: Dictionary = {}
var _cats: Dictionary = {}
var _mice: Dictionary = {}
var _rats: Dictionary = {}
var _accum: float = 0.0
var _hover: Vector2 = Vector2(-1, -1)
## Building whose radius is shown because it is hovered or tapped (-1 = none).
var inspected_building: int = -1
var inspected_cat_id: int = -1
## Info line for the inspected building / cat (aura bonuses), shown under the alley.
var inspect_lbl: Label = null

const AURA_COLORS := {
	"attack_speed": Color(1.0, 0.82, 0.3),
	"damage_bonus": Color(1.0, 0.45, 0.35),
	"range_bonus": Color(0.55, 0.8, 1.0),
}
var _result_box: VBoxContainer = null


func _t(key: String, fallback: String, repl: Dictionary = {}) -> String:
	if localization != null:
		return localization.text(key, fallback, repl)
	var s := fallback
	for k in repl:
		s = s.replace("{%s}" % k, str(repl[k]))
	return s


static func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Texture2D:
			return r
	return null


static func _sheet(stem: String, suffix: String) -> Texture2D:
	var t := _tex("%s%s.png" % [stem, suffix])
	return t if t != null else _tex("%s.png" % stem)


func setup(p_modal, p_expedition, p_loc, p_node: Dictionary) -> void:
	modal = p_modal
	expedition = p_expedition
	localization = p_loc
	node_data = p_node
	total_waves = maxi(1, int(node_data.get("waves", 4)))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_art()
	_setup_match()
	_build_ui()
	refresh()


func _load_art() -> void:
	_world_draw = WorldDraw.new()
	_actor_draw = ActorDraw.new()
	_grass = _tex("res://presentation/art/tiles/grass.png")
	_cobble = _tex("res://presentation/art/tiles/cobble.png")
	var index := _json("res://content/cats/index.json")
	for raw in index.get("ids", []):
		_cats[str(raw)] = _sheet("res://presentation/art/cats/%s" % str(raw), "_sheet")
	for id in ["rust", "slate", "moss", "grain", "sugar", "soot", "frost", "ink", "iron", "marble", "prism", "porcelain"]:
		_mice[id] = _sheet("res://presentation/art/mice/%s" % id, "_walk")
	for id in ["burrow", "bristle", "monarch", "dusk", "matriarch"]:
		_rats[id] = _sheet("res://presentation/art/rats/%s" % id, "_walk")
	for id in ["stall", "lantern", "crates", "puddle", "stoop", "awning", "crate_stack", "hanging_wash", "mouse_hole", "fish_basket"]:
		_props[id] = _tex("res://presentation/art/props/%s.png" % id)


func _setup_match() -> void:
	var map_id := str(node_data.get("map_id", "sunny_gutter"))
	var cats := {}
	var index := _json("res://content/cats/index.json")
	for raw in index.get("ids", []):
		cats[str(raw)] = _json("res://content/cats/%s.json" % str(raw))
	var heroes := {}
	for h in ["mittens", "duchess", "baron", "pebble", "clover"]:
		heroes[h] = _json("res://content/heroes/%s.json" % h)
	match_sim = SimMatch.new()
	var seed_val: int = int(expedition.run_seed) * 31 + int(node_data.get("row", 0)) * 7 + 1
	match_sim.setup(
		SimConstants.GameMode.SUNNY,
		seed_val,
		_json("res://content/mice.json"),
		_json("res://content/rats.json"),
		cats,
		heroes,
		_json("res://content/rounds/campaign.json"),
		0,
		_json("res://content/maps/%s.json" % map_id),
		"",
		_json("res://content/modifiers.json")
	)
	match_sim.load_tricks_data(_json("res://content/tricks.json"))
	# Card costs are paid from the run's Kibble, so the match wallet never blocks placement.
	match_sim.economy.kibble = 999999
	match_sim.max_rounds = 999


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.03, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 12
	root.offset_right = -12
	root.offset_top = 8
	root.offset_bottom = -8
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root.add_child(hdr)
	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 16)
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(info_lbl)
	start_btn = Button.new()
	start_btn.name = "StartWave"
	start_btn.pressed.connect(start_wave)
	hdr.add_child(start_btn)
	speed_btn = Button.new()
	speed_btn.text = "1x"
	speed_btn.pressed.connect(func():
		speed = 2.0 if speed < 1.5 else 1.0
		speed_btn.text = "%dx" % int(speed)
	)
	hdr.add_child(speed_btn)

	world = Control.new()
	world.name = "FightWorld"
	world.size_flags_vertical = Control.SIZE_EXPAND_FILL
	world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world.clip_contents = true
	world.mouse_filter = Control.MOUSE_FILTER_STOP
	world.draw.connect(_draw_world)
	canvas = Node2D.new()
	canvas.name = "FightCanvas"
	world.add_child(canvas)
	world.gui_input.connect(_on_world_input)
	world.resized.connect(func(): world.queue_redraw())
	canvas.draw.connect(_draw_canvas)
	root.add_child(world)

	msg_lbl = Label.new()
	msg_lbl.add_theme_font_size_override("font_size", 13)
	msg_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65))
	root.add_child(msg_lbl)
	inspect_lbl = Label.new()
	inspect_lbl.name = "FightInspect"
	inspect_lbl.add_theme_font_size_override("font_size", 13)
	inspect_lbl.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	inspect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(inspect_lbl)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.name = "FightHand"
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.custom_minimum_size = Vector2(0, 150)
	root.add_child(hand_scroll)
	hand_row = HBoxContainer.new()
	hand_row.add_theme_constant_override("separation", 8)
	hand_scroll.add_child(hand_row)


func _world_scale() -> float:
	if world == null:
		return 1.0
	return minf(world.size.x / WORLD_SIZE.x, world.size.y / WORLD_SIZE.y)


func _world_offset() -> Vector2:
	var s := _world_scale()
	return (world.size - WORLD_SIZE * s) * 0.5


func _to_world(p: Vector2) -> Vector2:
	return (p - _world_offset()) / maxf(0.001, _world_scale())


func _draw_world() -> void:
	if match_sim == null or canvas == null:
		return
	world.draw_rect(Rect2(Vector2.ZERO, world.size), Color(0.08, 0.07, 0.05), true)
	canvas.queue_redraw()


func _draw_canvas() -> void:
	if match_sim == null:
		return
	var s := _world_scale()
	canvas.position = _world_offset()
	canvas.scale = Vector2(s, s)
	_world_draw.draw_world(canvas, _grass, _cobble, _props, match_sim, 0.0)
	# aura buildings: the radius ring is shown for the hovered / tapped building
	# (and faintly for every aura building so players can read the layout).
	var hover_b := _building_at(_hover) if _hover.x >= 0.0 else -1
	for bi in range(expedition.placed_buildings.size()):
		var b: Dictionary = expedition.placed_buildings[bi]
		var bp := Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))
		var rad: float = expedition.get_building_radius(b)
		var shown := bi == hover_b or bi == inspected_building
		var col: Color = AURA_COLORS.get(str(b.get("aura_type", "")), Color(1.0, 0.85, 0.4))
		if rad > 0.0:
			canvas.draw_circle(bp, rad, Color(col.r, col.g, col.b, 0.16 if shown else 0.05))
			canvas.draw_arc(bp, rad, 0, TAU, 64, Color(col.r, col.g, col.b, 0.95 if shown else 0.35), 3.0 if shown else 1.5, true)
		if shown:
			canvas.draw_arc(bp, 36.0, 0, TAU, 32, Color(1, 1, 1, 0.8), 2.0, true)
		var tex: Texture2D = Round6Art.card_art({"type": "building", "building_id": str(b.get("building_id", ""))})
		if tex != null:
			canvas.draw_texture_rect(tex, Rect2(bp - Vector2(32, 48), Vector2(64, 64)), false)
	_actor_draw.draw_actors(canvas, match_sim, {}, null, false, _cats, _mice, _rats)
	# cats buffed by a building aura get a small colored ring at their feet
	for t in match_sim.towers:
		if not t.has_building_aura():
			continue
		var srcs: Array = t.building_aura_sources
		var n := srcs.size()
		for k in range(n):
			var c: Color = AURA_COLORS.get(str(srcs[k].get("aura_type", "")), Color(1, 0.85, 0.4))
			var rr := 24.0 + 4.0 * k
			if n == 1:
				canvas.draw_arc(t.position + Vector2(0, 6), rr, 0, TAU, 32, Color(c.r, c.g, c.b, 0.85), 2.5, true)
			else:
				var a0 := TAU * float(k) / float(n)
				canvas.draw_arc(t.position + Vector2(0, 6), 24.0, a0 + 0.12, a0 + TAU / float(n) - 0.12, 16, Color(c.r, c.g, c.b, 0.9), 3.0, true)
		# tiny badge above the cat
		var badge: Vector2 = t.position + Vector2(20, -34)
		canvas.draw_circle(badge, 6.0, Color(0.1, 0.08, 0.05, 0.8))
		var bc: Color = AURA_COLORS.get(str(srcs[0].get("aura_type", "")), Color(1, 0.85, 0.4))
		canvas.draw_circle(badge, 4.0, bc)
	if inspected_cat_id >= 0:
		for t in match_sim.towers:
			if t.instance_id == inspected_cat_id:
				canvas.draw_arc(t.position, t.get_effective_range(), 0, TAU, 64, Color(1, 1, 1, 0.35), 1.5, true)
	# placement preview
	if selected_hand >= 0 and _hover.x >= 0.0 and selected_hand < expedition.hand.size():
		var inst: Dictionary = expedition.hand[selected_hand]
		var cdef: Dictionary = expedition.cards_db.get(str(inst.get("card_id", "")), {})
		var ctype := str(cdef.get("type", ""))
		if ctype == "cat":
			var ok := _cat_spot_ok(str(cdef.get("cat_id", "")), _hover)
			canvas.draw_circle(_hover, 22, Color(0.4, 1.0, 0.4, 0.35) if ok else Color(1.0, 0.3, 0.3, 0.35))
		elif ctype == "building":
			var rad2 := float(cdef.get("aura_radius", 0.0))
			canvas.draw_circle(_hover, 18, Color(0.5, 0.9, 1.0, 0.35))
			if rad2 > 0.0:
				canvas.draw_arc(_hover, rad2, 0, TAU, 48, Color(0.5, 0.9, 1.0, 0.8), 2.0, true)
		elif ctype == "spell":
			canvas.draw_circle(_hover, 30, Color(0.8, 0.6, 1.0, 0.3))


func _cat_spot_ok(cat_id: String, pos: Vector2) -> bool:
	var res: Dictionary = match_sim.can_place_tower_at(cat_id, pos)
	return bool(res.get("valid", false))


func _on_world_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_hover = _to_world(ev.position)
		world.queue_redraw()
		if inspect_lbl != null and not finished:
			inspect_lbl.text = inspect_text()
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			selected_hand = -1
			inspected_building = -1
			inspected_cat_id = -1
			refresh()
			return
		if ev.button_index == MOUSE_BUTTON_LEFT and selected_hand >= 0:
			play_selected(_to_world(ev.position))
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			inspect_at(_to_world(ev.position))


func select_hand(i: int) -> void:
	if finished:
		return
	selected_hand = -1 if selected_hand == i else i
	if selected_hand >= 0 and selected_hand < expedition.hand.size():
		var inst: Dictionary = expedition.hand[selected_hand]
		var cdef: Dictionary = expedition.cards_db.get(str(inst.get("card_id", "")), {})
		if str(cdef.get("type", "")) == "spell" and str(cdef.get("trick_id", "")) != "tin_can_toss":
			# Global spells cast immediately.
			play_selected(Vector2(640, 360))
			return
		last_message = _t("exp.fight.pick_spot", "Click the alley to play this card (right-click to cancel).")
	refresh()


## Plays the selected hand card at a world position. Returns the sim result.
func play_selected(pos: Vector2) -> Dictionary:
	if selected_hand < 0 or selected_hand >= expedition.hand.size() or finished:
		return {"ok": false, "reason": "no_selection"}
	var idx := selected_hand
	var inst: Dictionary = expedition.hand[idx]
	var cdef: Dictionary = expedition.cards_db.get(str(inst.get("card_id", "")), {})
	var ctype := str(cdef.get("type", ""))
	if ctype == "cat" and not _cat_spot_ok(str(cdef.get("cat_id", "")), pos):
		last_message = _t("exp.fight.bad_spot", "Can't place a cat there.")
		refresh()
		return {"ok": false, "reason": "bad_spot"}
	var before: int = match_sim.towers.size()
	var buildings_before: int = expedition.placed_buildings.size()
	var res: Dictionary = expedition.play_card(idx, pos, match_sim)
	if bool(res.get("ok", false)) and ctype == "building" and expedition.placed_buildings.size() > buildings_before:
		# Mirror the building into the fight sim so its aura buffs cats (and replays).
		var rm: float = float(expedition.get_combat_modifiers().get("building_radius_mult", 1.0))
		match_sim.place_expedition_building(expedition.placed_buildings[expedition.placed_buildings.size() - 1], rm)
		inspected_building = expedition.placed_buildings.size() - 1
	if not bool(res.get("ok", false)):
		var reason := str(res.get("reason", ""))
		if reason == "not_enough_energy":
			last_message = _t("exp.fight.no_energy", "Not enough Energy.")
		elif reason == "not_enough_kibble":
			last_message = _t("exp.fight.no_kibble", "Not enough Kibble.")
		else:
			last_message = reason
	else:
		selected_hand = -1
		if ctype == "cat" and match_sim.towers.size() == before:
			last_message = _t("exp.fight.bad_spot", "Can't place a cat there.")
		else:
			last_message = _t("exp.fight.played", "Played {card}.", {"card": _card_name(str(inst.get("card_id", "")))})
	refresh()
	state_changed.emit()
	return res


func _building_at(pos: Vector2) -> int:
	if expedition == null or pos.x < 0.0:
		return -1
	var best := -1
	var best_d := 40.0
	for i in range(expedition.placed_buildings.size()):
		var b: Dictionary = expedition.placed_buildings[i]
		var bp := Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))
		var d := bp.distance_to(pos + Vector2(0, 16))
		d = minf(d, bp.distance_to(pos))
		if d < best_d:
			best_d = d
			best = i
	return best


func _cat_at(pos: Vector2):
	if match_sim == null:
		return null
	var best = null
	var best_d := 32.0
	for t in match_sim.towers:
		var d: float = t.position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = t
	return best


## Tap / click on the alley with no card selected: inspect a building (shows
## its radius) or a cat (shows its active building aura bonuses).
func inspect_at(pos: Vector2) -> void:
	inspected_building = _building_at(pos)
	inspected_cat_id = -1
	if inspected_building < 0:
		var t = _cat_at(pos)
		if t != null:
			inspected_cat_id = t.instance_id
	refresh()
	if world != null:
		world.queue_redraw()


func _building_name(building_id: String) -> String:
	return _t("exp.card.bld_%s.name" % building_id, building_id.capitalize())


## Localized "+15% attack speed (Scratching Post)" lines for a cat.
func building_aura_lines(tower) -> Array[String]:
	var out: Array[String] = []
	if tower == null or match_sim == null:
		return out
	for s in match_sim.get_tower_building_auras(tower):
		var atype := str(s.get("aura_type", ""))
		var pct := int(round(float(s.get("value", 0.0)) * 100.0))
		var bname := _building_name(str(s.get("building_id", "")))
		match atype:
			"attack_speed":
				out.append(_t("exp.aura.attack_speed", "+{pct}% attack speed ({building})", {"pct": pct, "building": bname}))
			"damage_bonus":
				out.append(_t("exp.aura.damage_bonus", "+{pct}% damage ({building})", {"pct": pct, "building": bname}))
			"range_bonus":
				out.append(_t("exp.aura.range_bonus", "+{pct}% range ({building})", {"pct": pct, "building": bname}))
	return out


func inspect_text() -> String:
	if expedition == null:
		return ""
	var hover_b := _building_at(_hover) if _hover.x >= 0.0 else -1
	var bi := hover_b if hover_b >= 0 else inspected_building
	if bi >= 0 and bi < expedition.placed_buildings.size():
		var b: Dictionary = expedition.placed_buildings[bi]
		var bname := _building_name(str(b.get("building_id", "")))
		var rad: float = expedition.get_building_radius(b)
		var buffed := 0
		if match_sim != null and rad > 0.0:
			var bp := Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))
			for t in match_sim.towers:
				if t.position.distance_to(bp) <= rad:
					buffed += 1
		if rad > 0.0:
			return _t("exp.aura.building_info", "{building} · aura radius {radius} · cats buffed: {count}", {"building": bname, "radius": int(round(rad)), "count": buffed})
		return bname
	var cat = null
	if match_sim != null:
		if inspected_cat_id >= 0:
			for t in match_sim.towers:
				if t.instance_id == inspected_cat_id:
					cat = t
		if _hover.x >= 0.0:
			var hc = _cat_at(_hover)
			if hc != null:
				cat = hc
	if cat != null:
		var lines := building_aura_lines(cat)
		var cname := str(cat.cat_name) if "cat_name" in cat and not str(cat.cat_name).is_empty() else str(cat.cat_id).capitalize()
		if lines.is_empty():
			return _t("exp.aura.cat_none", "{cat}: no building aura", {"cat": cname})
		return "%s: %s" % [cname, " · ".join(lines)]
	return ""


func _card_name(card_id: String) -> String:
	if modal != null and modal.has_method("_card_name"):
		return modal._card_name(card_id)
	return card_id


func start_wave() -> void:
	if finished or match_sim.round_in_progress:
		return
	if waves_done >= total_waves:
		return
	match_sim.start_next_round()
	last_message = ""
	refresh()


func _process(delta: float) -> void:
	if match_sim == null or finished:
		return
	_actor_draw.advance(delta)
	if match_sim.round_in_progress:
		_accum += delta * speed
		var tick_dt: float = SimConstants.TICK_DELTA
		var guard := 0
		while _accum >= tick_dt and guard < 20:
			_accum -= tick_dt
			guard += 1
			match_sim.tick()
			if not match_sim.round_in_progress or match_sim.match_lost:
				break
		if match_sim.match_lost or match_sim.lives <= 0:
			_finish(false)
		elif not match_sim.round_in_progress:
			_on_wave_cleared()
	world.queue_redraw()


func _on_wave_cleared() -> void:
	waves_done += 1
	var leaks: int = int(match_sim.round_leaks)
	var res: Dictionary = expedition.end_wave(leaks)
	last_message = _t("exp.fight.wave_cleared", "Wave cleared! +{kibble} Kibble.", {"kibble": int(res.get("kibble_gain", 0))})
	if expedition.lives <= 0:
		_finish(false)
		return
	if waves_done >= total_waves:
		_finish(true)
		return
	expedition.draw_hand(waves_done + 1)
	refresh()
	state_changed.emit()


func _finish(won: bool) -> void:
	if finished:
		return
	finished = true
	var res: Dictionary = expedition.complete_fight(won)
	refresh()
	fight_finished.emit(res)


func refresh() -> void:
	if expedition == null or info_lbl == null:
		return
	var ntype := str(node_data.get("type", "fight"))
	info_lbl.text = "%s · %s %d/%d · %s %d/%d · %s %d/%d · %s %d" % [
		_t("exp.node." + ntype, ntype.capitalize()),
		_t("exp.waves", "Waves"), mini(waves_done + (1 if match_sim.round_in_progress else 0), total_waves), total_waves,
		_t("ui.lives", "Lives"), expedition.lives, expedition.max_lives,
		_t("exp.energy", "Energy"), expedition.energy, expedition.max_energy,
		_t("ui.kibble", "Kibble"), expedition.run_kibble
	]
	if match_sim.round_in_progress:
		start_btn.text = _t("exp.fight.wave_running", "Wave in progress…")
		start_btn.disabled = true
	elif waves_done == 0:
		start_btn.text = _t("exp.fight.start_wave", "Start Wave")
		start_btn.disabled = finished
	else:
		start_btn.text = _t("exp.fight.next_wave", "Next Wave")
		start_btn.disabled = finished
	msg_lbl.text = last_message if not finished else ""
	if inspect_lbl != null:
		inspect_lbl.text = "" if finished else inspect_text()
	for c in hand_row.get_children():
		hand_row.remove_child(c)
		c.queue_free()
	if finished:
		_show_result()
		return
	for i in range(expedition.hand.size()):
		var inst: Dictionary = expedition.hand[i]
		var cid := str(inst.get("card_id", ""))
		var upg := bool(inst.get("upgraded", false))
		var cdef: Dictionary = expedition.cards_db.get(cid, {})
		var costs: Dictionary = expedition.get_card_effective_costs(inst)
		var cv := CardView.new()
		var o := {}
		if modal != null and modal.has_method("card_opts"):
			o = modal.card_opts(cid, upg)
		o["display_scale"] = 0.8
		o["energy_cost"] = int(costs.get("energy", 0))
		o["kibble_cost"] = int(costs.get("kibble", 0))
		cv.setup(cid, cdef, o)
		if i == selected_hand:
			cv.modulate = Color(1.15, 1.1, 0.8)
		var idx := i
		cv.pressed.connect(func(): select_hand(idx))
		hand_row.add_child(cv)


func _show_result() -> void:
	var box := VBoxContainer.new()
	var lbl := Label.new()
	var won: bool = expedition.pending_phase == "rewards" or bool(expedition.victory)
	lbl.text = _t("exp.fight.won", "Fight won!") if won else _t("exp.fight.lost", "The expedition is over.")
	lbl.add_theme_font_size_override("font_size", 18)
	box.add_child(lbl)
	var b := Button.new()
	b.name = "FightContinue"
	b.text = _t("exp.fight.continue", "Continue")
	b.pressed.connect(func(): fight_finished.emit({"ok": true, "continued": true}))
	box.add_child(b)
	hand_row.add_child(box)
	b.call_deferred("grab_focus")
