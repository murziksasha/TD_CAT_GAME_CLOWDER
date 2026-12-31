class_name ExpeditionModal
extends Control

signal closed
signal fight_requested(expedition_sim: SimExpedition, node_data: Dictionary)

const SimExpedition = preload("res://sim/expedition.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")
const CardView = preload("res://presentation/expedition_card_view.gd")
const RelicView = preload("res://presentation/expedition_relic_view.gd")
const DeckLayout = preload("res://presentation/deck_layout.gd")
const RouteMap = preload("res://presentation/expedition_route_map.gd")
const FightView = preload("res://presentation/expedition_fight_view.gd")
const CardText = preload("res://presentation/expedition_card_text.gd")

const PANEL_SIZE: Vector2 = Vector2(1224, 684)

var expedition: SimExpedition = null
var save_manager: SimSaveManager = null
var localization: ClowderLocalization = null

var _panel: PanelContainer = null
var _status_lbl: Label = null
var _meta_lbl: Label = null
var _map_box: VBoxContainer = null
var _action_box: VBoxContainer = null
var _deck_lbl: Label = null
var _relic_bar: HBoxContainer = null
var _cards_title: Label = null
var _cards_row: HBoxContainer = null
var _cards_scroll: ScrollContainer = null
var _cards_margin: MarginContainer = null
var _show_deck: bool = false
var _deck_toggle: Button = null
var _map_scroll: ScrollContainer = null
var route_map = null
var fight_view = null


func setup(p_save: SimSaveManager, p_loc: ClowderLocalization = null) -> void:
	save_manager = p_save
	localization = p_loc
	expedition = SimExpedition.new()
	expedition.load_content()
	if save_manager != null and save_manager.data.has("expedition_active_run"):
		var saved = save_manager.data.get("expedition_active_run", {})
		if saved is Dictionary and bool(saved.get("active", false)):
			expedition.deserialize(saved)
	_build_ui()
	_refresh()


func _t(key: String, fallback: String) -> String:
	return localization.text(key, fallback) if localization != null else fallback


func _layout_profile() -> String:
	var vp := Vector2i(1280, 720)
	if is_inside_tree():
		vp = Vector2i(get_viewport_rect().size)
	return DeckLayout.detect_profile(vp)


func _card_scale() -> float:
	# Steam Deck 1280x800 has more vertical room; keep cards a touch larger there.
	return 1.0 if _layout_profile() == DeckLayout.PROFILE_STEAM_DECK else 0.94


func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.04, 0.84)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.offset_left = -PANEL_SIZE.x * 0.5
	_panel.offset_right = PANEL_SIZE.x * 0.5
	_panel.offset_top = -PANEL_SIZE.y * 0.5
	_panel.offset_bottom = PANEL_SIZE.y * 0.5
	_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	_panel.add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)
	var title := Label.new()
	title.text = _t("exp.title", "Expeditions — Deckbuilder Run")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var new_btn := Button.new()
	new_btn.text = _t("exp.new_run", "New Run")
	new_btn.pressed.connect(_on_new_run)
	hdr.add_child(new_btn)

	var close_btn := Button.new()
	close_btn.text = _t("ui.close", "Close")
	close_btn.pressed.connect(func(): closed.emit())
	hdr.add_child(close_btn)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 18)
	root.add_child(meta_row)
	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 15)
	meta_row.add_child(_status_lbl)
	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 13)
	_meta_lbl.modulate = Color(1, 1, 1, 0.8)
	meta_row.add_child(_meta_lbl)

	# Relic bar
	var relic_row := HBoxContainer.new()
	relic_row.name = "RelicBar"
	relic_row.add_theme_constant_override("separation", 6)
	root.add_child(relic_row)
	var relic_title := Label.new()
	relic_title.text = _t("exp.relics", "Relics") + ":"
	relic_title.add_theme_font_size_override("font_size", 14)
	relic_row.add_child(relic_title)
	_relic_bar = HBoxContainer.new()
	_relic_bar.name = "RelicIcons"
	_relic_bar.add_theme_constant_override("separation", 2)
	relic_row.add_child(_relic_bar)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_map_scroll = scroll

	_map_box = VBoxContainer.new()
	_map_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_map_box)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(420, 0)
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)

	var action_scroll := ScrollContainer.new()
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(action_scroll)
	_action_box = VBoxContainer.new()
	_action_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_scroll.add_child(_action_box)

	_deck_lbl = Label.new()
	_deck_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deck_lbl.add_theme_font_size_override("font_size", 12)
	side.add_child(_deck_lbl)

	# Bottom card strip: hand (during a fight) or deck
	var cards_hdr := HBoxContainer.new()
	root.add_child(cards_hdr)
	_cards_title = Label.new()
	_cards_title.add_theme_font_size_override("font_size", 14)
	_cards_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_hdr.add_child(_cards_title)
	_deck_toggle = Button.new()
	_deck_toggle.text = _t("exp.show_deck", "Show Deck")
	_deck_toggle.pressed.connect(func():
		_show_deck = not _show_deck
		_refresh()
	)
	cards_hdr.add_child(_deck_toggle)

	var cards_scroll := ScrollContainer.new()
	cards_scroll.name = "CardStrip"
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Always reserve the horizontal scrollbar so long decks never clip card bottoms.
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	cards_scroll.custom_minimum_size = Vector2(0, 176.0 * _card_scale() + 20.0)
	_cards_scroll = cards_scroll
	_cards_margin = MarginContainer.new()
	_cards_margin.name = "CardStripMargin"
	_cards_margin.add_theme_constant_override("margin_right", 0)
	root.add_child(_cards_margin)
	_cards_margin.add_child(cards_scroll)
	cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_margin.resized.connect(_snap_card_strip)
	_cards_row = HBoxContainer.new()
	_cards_row.name = "Cards"
	_cards_row.add_theme_constant_override("separation", 8)
	cards_scroll.add_child(_cards_row)


func _on_new_run() -> void:
	var meta: Dictionary = save_manager.data.get("expedition_meta", SimExpedition.default_meta()) if save_manager != null else SimExpedition.default_meta()
	var seed_val: int = int(Time.get_unix_time_from_system()) % 999999 + 1
	expedition.start_new_run(seed_val, int(meta.get("unlock_tier", 0)))
	_persist()
	_refresh()


func _persist() -> void:
	if save_manager == null:
		return
	save_manager.data["expedition_active_run"] = expedition.serialize()
	save_manager.save_profile()


# ---------------------------------------------------------------- card helpers

func _card_def(card_id: String) -> Dictionary:
	return expedition.cards_db.get(card_id, {"id": card_id, "type": "cat"})


func _card_name(card_id: String) -> String:
	var d := _card_def(card_id)
	var fallback := card_id.replace("card_", "").replace("_", " ").capitalize()
	if str(d.get("type", "")) == "cat":
		fallback = str(d.get("cat_id", fallback)).capitalize()
	return _t(str(d.get("name_key", "")), fallback)


func _card_desc(card_id: String, upgraded: bool = false) -> String:
	return CardText.describe(_card_def(card_id), upgraded, localization)


func _cost_text(energy: int, kibble: int) -> String:
	var s := "%d %s" % [energy, _t("exp.energy", "Energy")]
	if kibble > 0:
		s += " · %d %s" % [kibble, _t("ui.kibble", "Kibble")]
	return s


func card_opts(card_id: String, upgraded: bool = false) -> Dictionary:
	var d := _card_def(card_id)
	var o := {}
	var ec := int(d.get("upgraded_energy_cost" if upgraded else "energy_cost", 1))
	var kc := int(d.get("upgraded_kibble_cost" if upgraded else "kibble_cost", 0))
	o["card_name"] = ("★ " if upgraded else "") + _card_name(card_id)
	o["name"] = o["card_name"]
	o["energy_cost"] = ec
	o["kibble_cost"] = kc
	o["energy_tooltip"] = localization.text("exp.badge.energy", "Energy cost: {n}", {"n": ec}) if localization != null else "Energy cost: %d" % ec
	o["kibble_tooltip"] = localization.text("exp.badge.kibble", "Kibble cost: {n}", {"n": kc}) if localization != null else "Kibble cost: %d" % kc
	o["desc"] = CardText.effect_text(_card_def(card_id), upgraded, localization)
	var flavor := CardText.flavor_text(_card_def(card_id), localization)
	o["tooltip"] = "%s\n%s%s\n%s" % [o["card_name"], o["desc"], ("\n" + flavor) if not flavor.is_empty() else "", _cost_text(ec, kc)]
	o["cost_text"] = ""
	o["display_scale"] = _card_scale()
	return o


func make_card_view(card_id: String, upgraded: bool = false, opts: Dictionary = {}) -> Button:
	var d := _card_def(card_id)
	var o := card_opts(card_id, upgraded)
	for k in opts:
		o[k] = opts[k]
	var cv := CardView.new()
	cv.setup(card_id, d, o)
	return cv


func _relic_name(rid: String) -> String:
	var d: Dictionary = expedition.relics_db.get(rid, {})
	return _t(str(d.get("name_key", "")), rid.replace("_", " ").capitalize())


func _relic_desc(rid: String) -> String:
	var d: Dictionary = expedition.relics_db.get(rid, {})
	return _t(str(d.get("desc_key", "")), str(d.get("effect_type", "")).replace("_", " "))


func make_relic_view(rid: String, opts: Dictionary = {}) -> Button:
	var o := opts.duplicate()
	o["name"] = _relic_name(rid)
	o["desc"] = _relic_desc(rid)
	var rv := RelicView.new()
	rv.setup(rid, o)
	return rv


func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Trims the deck strip's right edge so it always ends between two cards:
## a long deck scrolls, but no card is ever sliced in half at the panel edge.
func _snap_card_strip() -> void:
	if _cards_margin == null or _cards_scroll == null:
		return
	var avail := _cards_margin.size.x - float(_cards_margin.get_theme_constant("margin_right"))
	if avail < 200.0:
		return
	var pitch := CardView.BASE_SIZE.x * _card_scale() + 8.0
	var n := floorf((avail + 8.0) / pitch)
	var used := n * pitch - 8.0
	var extra := int(round(avail - used))
	if extra != _cards_margin.get_theme_constant("margin_right"):
		_cards_margin.add_theme_constant_override("margin_right", maxi(0, extra))


func _refresh() -> void:
	_snap_card_strip()
	var meta: Dictionary = save_manager.data.get("expedition_meta", SimExpedition.default_meta()) if save_manager != null else SimExpedition.default_meta()
	_meta_lbl.text = "%s: Tier %d | XP: %d | %s: %d" % [
		_t("exp.meta_tier", "Meta Unlock"),
		int(meta.get("unlock_tier", 0)),
		int(meta.get("xp", 0)),
		_t("exp.runs_won", "Wins"),
		int(meta.get("runs_won", 0))
	]
	if not expedition.active:
		_status_lbl.text = _t("exp.no_active", "Start a new Expedition run (3 Acts, 15 nodes, deck + relics).")
	else:
		_status_lbl.text = "Seed #%d | Lives %d/%d | Kibble %d | Relics %d | Deck %d" % [
			expedition.run_seed, expedition.lives, expedition.max_lives,
			expedition.run_kibble, expedition.relics.size(), expedition.deck.size()
		]

	_refresh_relic_bar()

	_clear(_map_box)
	route_map = RouteMap.new()
	route_map.name = "RouteMap"
	route_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_box.add_child(route_map)
	route_map.set_scroll(_map_scroll)
	var map_w := _map_scroll.size.x - 16.0 if _map_scroll.size.x > 100.0 else 720.0
	route_map.rebuild(expedition, localization, map_w)
	route_map.node_chosen.connect(func(nid: String): _on_enter_node(nid))

	_clear(_action_box)
	if expedition.pending_phase == "rewards":
		var lbl := Label.new()
		lbl.text = _t("exp.pick_reward", "Choose a Reward:")
		_action_box.add_child(lbl)
		if not expedition.pending_card_rewards.is_empty():
			var cl := Label.new()
			cl.text = _t("exp.card_rewards", "Card rewards (pick one)")
			cl.add_theme_font_size_override("font_size", 12)
			_action_box.add_child(cl)
			var crow := HFlowContainer.new()
			crow.name = "CardRewards"
			crow.add_theme_constant_override("h_separation", 6)
			crow.add_theme_constant_override("v_separation", 6)
			_action_box.add_child(crow)
			for i in range(expedition.pending_card_rewards.size()):
				var cid: String = str(expedition.pending_card_rewards[i])
				var cv := make_card_view(cid, false, {"display_scale": 1.0})
				cv.pressed.connect(func():
					expedition.pick_card_reward(i)
					_persist()
					_refresh()
				)
				crow.add_child(cv)
		if not expedition.pending_relic_rewards.is_empty():
			var rl := Label.new()
			rl.text = _t("exp.relic_rewards", "Relic rewards (pick one)")
			rl.add_theme_font_size_override("font_size", 12)
			_action_box.add_child(rl)
			var rbox := HFlowContainer.new()
			rbox.name = "RelicRewards"
			rbox.add_theme_constant_override("h_separation", 10)
			rbox.add_theme_constant_override("v_separation", 6)
			_action_box.add_child(rbox)
			for i in range(expedition.pending_relic_rewards.size()):
				var rid: String = str(expedition.pending_relic_rewards[i])
				var rv := make_relic_view(rid, {"show_text": false, "icon_size": 40.0})
				var rcol := VBoxContainer.new()
				rcol.add_theme_constant_override("separation", 2)
				var rname := Label.new()
				rname.text = _relic_name(rid)
				rname.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				rname.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				rname.add_theme_font_size_override("font_size", 11)
				rname.custom_minimum_size = Vector2(124, 16)
				rname.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
				rname.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rcol.add_child(rv)
				rcol.add_child(rname)
				rv.pressed.connect(func():
					expedition.pick_relic_reward(i)
					_persist()
					_refresh()
				)
				rbox.add_child(rcol)
		var skip_b := Button.new()
		skip_b.text = _t("exp.skip_rewards", "Skip Rewards")
		skip_b.pressed.connect(func():
			expedition.skip_rewards()
			_persist()
			_refresh()
		)
		_action_box.add_child(skip_b)
	elif expedition.pending_phase == "campfire":
		var heal_b := Button.new()
		heal_b.text = _t("exp.campfire_heal", "Rest (+6 Lives)")
		heal_b.pressed.connect(func():
			expedition.campfire_heal()
			_persist()
			_refresh()
		)
		_action_box.add_child(heal_b)
		for c in expedition.deck:
			if not bool(c.get("upgraded", false)):
				var upg_b := Button.new()
				upg_b.text = "%s: %s" % [_t("exp.upgrade", "Upgrade"), _card_name(str(c["card_id"]))]
				var uid := int(c["uid"])
				upg_b.pressed.connect(func():
					expedition.campfire_upgrade(uid)
					_persist()
					_refresh()
				)
				_action_box.add_child(upg_b)
				break
	elif expedition.pending_phase == "shop":
		var shop_cards: Array = expedition.pending_shop.get("cards", [])
		if not shop_cards.is_empty():
			var srow := HFlowContainer.new()
			srow.name = "ShopCards"
			srow.add_theme_constant_override("h_separation", 6)
			srow.add_theme_constant_override("v_separation", 6)
			_action_box.add_child(srow)
			for i in range(shop_cards.size()):
				var sc: Dictionary = shop_cards[i]
				var sold := bool(sc["sold"])
				var cv := make_card_view(str(sc["card_id"]), false, {
					"display_scale": 0.92,
					"badge": "%d %s" % [int(sc["price"]), _t("ui.kibble", "Kibble")],
					"disabled": sold or expedition.run_kibble < int(sc["price"])
				})
				cv.pressed.connect(func():
					expedition.shop_buy_card(i)
					_persist()
					_refresh()
				)
				srow.add_child(cv)
		var shop_relics: Array = expedition.pending_shop.get("relics", [])
		for i in range(shop_relics.size()):
			var sr: Dictionary = shop_relics[i]
			var rv := make_relic_view(str(sr["relic_id"]), {
				"show_text": true, "icon_size": 48.0,
				"price_text": "%d %s" % [int(sr["price"]), _t("ui.kibble", "Kibble")],
				"disabled": bool(sr["sold"]) or expedition.run_kibble < int(sr["price"])
			})
			rv.pressed.connect(func():
				expedition.shop_buy_relic(i)
				_persist()
				_refresh()
			)
			_action_box.add_child(rv)
		var leave_b := Button.new()
		leave_b.text = _t("exp.leave_shop", "Leave Shop")
		leave_b.pressed.connect(func():
			expedition.leave_shop()
			_persist()
			_refresh()
		)
		_action_box.add_child(leave_b)
	elif expedition.pending_phase == "event":
		var ev: Dictionary = expedition.events_db.get(expedition.pending_event_id, {})
		var elbl := Label.new()
		elbl.text = _t(str(ev.get("title_key", "")), str(ev.get("id", "Event")))
		_action_box.add_child(elbl)
		for ch in ev.get("choices", []):
			var b := Button.new()
			b.text = _t(str(ch.get("label_key", "")), str(ch.get("id", "")))
			var cid := str(ch.get("id", ""))
			b.pressed.connect(func():
				expedition.resolve_event(cid)
				_persist()
				_refresh()
			)
			_action_box.add_child(b)

	_refresh_card_strip()

	_deck_lbl.text = "%s: %d" % [_t("exp.deck", "Deck"), expedition.deck.size()]


func _refresh_relic_bar() -> void:
	_clear(_relic_bar)
	if expedition.relics.is_empty():
		var none := Label.new()
		none.text = _t("exp.no_relics", "No relics yet")
		none.add_theme_font_size_override("font_size", 12)
		none.modulate = Color(1, 1, 1, 0.7)
		_relic_bar.add_child(none)
		return
	for rid in expedition.relics:
		_relic_bar.add_child(make_relic_view(str(rid), {"icon_size": 38.0}))


func _refresh_card_strip() -> void:
	_clear(_cards_row)
	var in_fight := expedition.in_fight and not expedition.hand.is_empty()
	var show_hand := in_fight and not _show_deck
	_deck_toggle.visible = in_fight
	_deck_toggle.text = _t("exp.show_hand", "Show Hand") if _show_deck else _t("exp.show_deck", "Show Deck")
	if show_hand:
		_cards_title.text = "%s (%d) · %s %d/%d" % [_t("exp.hand", "Hand"), expedition.hand.size(), _t("exp.energy", "Energy"), expedition.energy, expedition.max_energy]
		for i in range(expedition.hand.size()):
			var inst: Dictionary = expedition.hand[i]
			var costs: Dictionary = expedition.get_card_effective_costs(inst)
			var cv := make_card_view(str(inst.get("card_id", "")), bool(inst.get("upgraded", false)), {
				"cost_text": _cost_text(int(costs.get("energy", 0)), int(costs.get("kibble", 0)))
			})
			_cards_row.add_child(cv)
	else:
		_cards_title.text = "%s (%d)" % [_t("exp.deck", "Deck"), expedition.deck.size()]
		for c in expedition.deck:
			var cv := make_card_view(str(c.get("card_id", "")), bool(c.get("upgraded", false)))
			_cards_row.add_child(cv)
	if _cards_row.get_child_count() == 0:
		var empty := Label.new()
		empty.text = _t("exp.no_active", "Start a new Expedition run (3 Acts, 15 nodes, deck + relics).")
		_cards_row.add_child(empty)


func _on_enter_node(node_id: String) -> void:
	var res := expedition.enter_node(node_id)
	_persist()
	if bool(res.get("ok", false)) and str(res.get("phase", "")) == "fight":
		fight_requested.emit(expedition, res.get("node", {}))
		_refresh()
		open_fight(res.get("node", {}))
	else:
		_refresh()


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.09, 0.96)
	sb.border_color = Color(0.74, 0.56, 0.34, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	return sb


## Opens the playable fight view for the current fight node.
func open_fight(node: Dictionary) -> void:
	close_fight()
	fight_view = FightView.new()
	fight_view.name = "ExpeditionFight"
	add_child(fight_view)
	fight_view.setup(self, expedition, localization, node)
	fight_view.fight_finished.connect(_on_fight_finished)


func close_fight() -> void:
	if fight_view != null and is_instance_valid(fight_view):
		remove_child(fight_view)
		fight_view.queue_free()
	fight_view = null


func _on_fight_finished(result: Dictionary) -> void:
	if bool(result.get("continued", false)):
		close_fight()
	_persist()
	_refresh()
