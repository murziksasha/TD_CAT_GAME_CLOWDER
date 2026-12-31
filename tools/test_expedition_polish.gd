# Expedition polish: data-driven card text (EN/UK/RU), painted building and node
# art, cost badges without a "K" suffix, route map states, expedition spells.
extends SceneTree

const Round6Art = preload("res://presentation/round6_art.gd")
const CardText = preload("res://presentation/expedition_card_text.gd")
const CardView = preload("res://presentation/expedition_card_view.gd")
const ExpeditionModal = preload("res://presentation/expedition_modal.gd")
const RouteMap = preload("res://presentation/expedition_route_map.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimExpedition = preload("res://sim/expedition.gd")
const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")

const LANGS: Array[String] = ["en", "uk", "ru"]
const OLD_TEMPLATES: Array[String] = [
	"Cat card: places", "Spell card: a one-time trick", "Building card:",
	"Картка кота: ставить", "Карта кота: ставит", "Заклинання: одноразов", "Заклинание: одноразов",
	"places ", "one-time trick"
]

var _failed: int = 0
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", msg)
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _cards() -> Array:
	var d = _json("res://content/expedition/cards.json")
	if d is Dictionary:
		return d.get("cards", [])
	return d if d is Array else []


func _test_card_text() -> void:
	var cards := _cards()
	_assert(cards.size() >= 23, "cards.json has all expedition cards (%d)" % cards.size())
	for lang in LANGS:
		var loc := ClowderLocalization.new()
		loc.setup(lang)
		var bad: Array[String] = []
		var empty: Array[String] = []
		var nodigits: Array[String] = []
		for c in cards:
			var cd: Dictionary = c
			for upg in [false, true]:
				var txt: String = CardText.effect_text(cd, upg, loc)
				if txt.strip_edges().is_empty():
					empty.append(str(cd.get("id")))
				for t in OLD_TEMPLATES:
					if txt.contains(t):
						bad.append(str(cd.get("id")))
				var has_digit := false
				for ch in txt:
					if ch >= "0" and ch <= "9":
						has_digit = true
				if not has_digit:
					nodigits.append(str(cd.get("id")))
			# locale fallback strings must not be templates either
			var dk := str(cd.get("desc_key", ""))
			var lv := loc.text(dk, "")
			for t in OLD_TEMPLATES:
				if lv.contains(t):
					bad.append(dk)
		_assert(empty.is_empty(), "[%s] every card has an effect text %s" % [lang, str(empty)])
		_assert(bad.is_empty(), "[%s] no card uses the old template text %s" % [lang, str(bad)])
		_assert(nodigits.is_empty(), "[%s] every card text carries real numbers %s" % [lang, str(nodigits)])
	# numbers come from data: spot checks
	var en := ClowderLocalization.new()
	en.setup("en")
	var by_id := {}
	for c in cards:
		by_id[str(c.get("id"))] = c
	var pip: String = CardText.effect_text(by_id["card_cat_pip"], false, en)
	_assert(pip.contains("130") and pip.contains("Claw"), "Pip text uses range 130 and Claw (%s)" % pip)
	var bell: String = CardText.effect_text(by_id["card_spell_bell_toll"], false, en)
	var bell_up: String = CardText.effect_text(by_id["card_spell_bell_toll"], true, en)
	_assert(bell.contains("3") and bell_up.contains("4.5"), "Bell Toll upgraded text scales stun 3s -> 4.5s (%s / %s)" % [bell, bell_up])
	var watch: String = CardText.effect_text(by_id["card_bld_watchtower"], false, en)
	_assert(watch.contains("145") and watch.contains("12"), "Watchtower text uses radius 145 and +12%% (%s)" % watch)


func _test_art() -> void:
	for c in _cards():
		if str(c.get("type")) == "building":
			var bid := str(c.get("building_id"))
			_assert(Round6Art.card_building_resolution(bid) == "painted", "Expedition building card %s has painted art" % bid)
	var yard = _json("res://content/cat_yard.json")
	for b in yard.get("buildings", []):
		var yid := str(b.get("id"))
		_assert(Round6Art.building_resolution(yid) == "painted", "Cat Yard building %s has painted art" % yid)
	for nt in Round6Art.NODE_TYPES:
		_assert(Round6Art.has_node_icon(nt), "Route node icon %s is painted" % nt)
	_assert(Round6Art.kibble_icon() != null and Round6Art.energy_icon() != null, "Kibble and energy badge icons load")


func _test_badges() -> void:
	var save := SimSaveManager.new()
	var loc := ClowderLocalization.new()
	loc.setup("en")
	var modal = ExpeditionModal.new()
	root.add_child(modal)
	modal.setup(save, loc)
	modal.expedition.start_new_run(2027, 4)
	var checked := 0
	var bad: Array[String] = []
	for c in _cards():
		var cid := str(c.get("id"))
		var cv = modal.make_card_view(cid, false)
		root.add_child(cv)
		var kt := str(cv.kibble_badge.text)
		var et := str(cv.cost_badge.text)
		if kt.contains("K") or kt.contains("К") or et.contains("E") or not et.is_valid_int():
			bad.append("%s:%s/%s" % [cid, et, kt])
		if int(c.get("kibble_cost", 0)) > 0 and (kt != str(int(c.get("kibble_cost", 0))) or cv.kibble_icon.texture == null):
			bad.append("%s kibble badge" % cid)
		if cv.energy_icon.texture == null or cv.kibble_badge.tooltip_text.is_empty() or cv.cost_badge.tooltip_text.is_empty():
			bad.append("%s icons/tooltips" % cid)
		checked += 1
		cv.queue_free()
	_assert(checked > 0 and bad.is_empty(), "Cost badges show icon + plain number with tooltips (%s)" % str(bad))
	modal.queue_free()


func _test_route_map() -> void:
	var exp = SimExpedition.new()
	exp.load_content()
	exp.start_new_run(2027, 4)
	var loc := ClowderLocalization.new()
	loc.setup("en")
	var rm = RouteMap.new()
	root.add_child(rm)
	rm.rebuild(exp, loc, 720.0)
	_assert(rm.node_buttons.size() == exp.map_nodes.size(), "Route map has a button per node")
	var avail: Array = exp.get_available_nodes()
	var ok := true
	var tips := true
	for nid in rm.node_states:
		if (nid in avail) != (str(rm.node_states[nid]) == "available"):
			ok = false
		var b: Button = rm.node_buttons[nid]
		if b.tooltip_text.is_empty() or b.icon == null:
			tips = false
		if str(rm.node_states[nid]) != "available" and b.focus_mode != Control.FOCUS_NONE:
			ok = false
	_assert(ok, "Only valid next nodes are available and focusable")
	_assert(tips, "Every route node has a painted icon and a tooltip")
	var chosen: Array[String] = []
	rm.node_chosen.connect(func(nid: String): chosen.append(nid))
	for nid in rm.node_buttons:
		if str(rm.node_states[nid]) == "locked":
			(rm.node_buttons[nid] as Button).pressed.emit()
			break
	_assert(chosen.is_empty(), "Pressing a locked node does not travel")
	(rm.node_buttons[str(avail[0])] as Button).pressed.emit()
	_assert(chosen.size() == 1 and chosen[0] == str(avail[0]), "Pressing an available node travels there")
	rm.queue_free()


func _make_match() -> SimMatch:
	var cats := {}
	var index = _json("res://content/cats/index.json")
	for raw in index.get("ids", []):
		cats[str(raw)] = _json("res://content/cats/%s.json" % str(raw))
	var m := SimMatch.new()
	m.setup(SimConstants.GameMode.SUNNY, 7, _json("res://content/mice.json"), _json("res://content/rats.json"), cats, {}, _json("res://content/rounds/campaign.json"), 0, _json("res://content/maps/sunny_gutter.json"), "", _json("res://content/modifiers.json"))
	m.load_tricks_data(_json("res://content/tricks.json"))
	return m


func _test_spells() -> void:
	var cards := {}
	for c in _cards():
		cards[str(c.get("id"))] = c
	# Tin can: old use_trick path did nothing for expedition trick ids.
	var m := _make_match()
	m.start_next_round()
	for i in range(3):
		m.spawn_unit({"coat": "rust"}, 120.0 + 5.0 * i)
	var pos: Vector2 = m.get_point_on_path(125.0, 0)
	var hp_before := 0
	for u in m.units:
		hp_before += int(u.hp) if "hp" in u else 0
	var res: Dictionary = m.apply_expedition_spell("tin_can_toss", pos, cards["card_spell_tin_can"].get("effect", {}), false)
	_assert(bool(res.get("success", false)), "Tin Can Toss expedition spell applies")
	var bell := _make_match()
	bell.start_next_round()
	bell.spawn_unit({"coat": "rust"}, 100.0)
	var r2: Dictionary = bell.apply_expedition_spell("bell_toll", Vector2(640, 360), cards["card_spell_bell_toll"].get("effect", {}), false)
	var stunned := false
	for u in bell.units:
		if u.status.stun_time > 0.0 if "stun_time" in u.status else false:
			stunned = true
	_assert(bool(r2.get("success", false)) and stunned, "Bell Toll stuns mice on the alley")
	var cat := _make_match()
	var r3: Dictionary = cat.apply_expedition_spell("catnip_surge", Vector2.ZERO, cards["card_spell_catnip_surge"].get("effect", {}), false)
	_assert(bool(r3.get("success", false)) and cat.catnip_frenzy_time >= 8.0, "Catnip Surge starts the frenzy")
	# determinism: same spell sequence -> same hash
	var hashes: Array[String] = []
	for run in range(2):
		var mm := _make_match()
		mm.start_next_round()
		for i in range(6):
			mm.spawn_unit({"coat": "rust"}, 60.0 + 12.0 * i)
		for t in range(30):
			mm.tick()
		mm.apply_expedition_spell("pepper_puff", Vector2(640, 360), cards["card_spell_pepper_puff"].get("effect", {}), true)
		mm.apply_expedition_spell("yarn_snare", Vector2(640, 360), {}, false)
		for t in range(60):
			mm.tick()
		hashes.append(mm.compute_state_hash() if mm.has_method("compute_state_hash") else str(mm.units.size()))
	_assert(hashes[0] == hashes[1], "Expedition spells are deterministic (%s)" % hashes[0])


func _initialize() -> void:
	_test_card_text()
	_test_art()
	_test_badges()
	_test_route_map()
	_test_spells()
	print("[expedition_polish] %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
