class_name ExpeditionModal
extends Control

signal closed
signal fight_requested(expedition_sim: SimExpedition, node_data: Dictionary)

const SimExpedition = preload("res://sim/expedition.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

var expedition: SimExpedition = null
var save_manager: SimSaveManager = null
var localization: ClowderLocalization = null

var _status_lbl: Label = null
var _meta_lbl: Label = null
var _map_box: VBoxContainer = null
var _action_box: VBoxContainer = null
var _deck_lbl: Label = null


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


func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.04, 0.84)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(860, 560)
	panel.offset_left = -430
	panel.offset_right = 430
	panel.offset_top = -280
	panel.offset_bottom = 280
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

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

	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 13)
	root.add_child(_meta_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 15)
	root.add_child(_status_lbl)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	_map_box = VBoxContainer.new()
	_map_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_map_box)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(300, 0)
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)

	_action_box = VBoxContainer.new()
	_action_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_action_box)

	_deck_lbl = Label.new()
	_deck_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deck_lbl.add_theme_font_size_override("font_size", 12)
	side.add_child(_deck_lbl)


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


func _refresh() -> void:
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

	for c in _map_box.get_children():
		c.queue_free()
	var avail := expedition.get_available_nodes()
	for r in range(expedition.map_rows.size()):
		var row_hb := HBoxContainer.new()
		var rlbl := Label.new()
		rlbl.text = "R%02d" % (r + 1)
		rlbl.custom_minimum_size = Vector2(36, 0)
		row_hb.add_child(rlbl)
		for nid in expedition.map_rows[r]:
			var node: Dictionary = expedition.map_nodes[nid]
			var btn := Button.new()
			var tag := str(node["type"]).to_upper()
			btn.text = "%s%s" % [tag, " [OK]" if bool(node["cleared"]) else ""]
			btn.disabled = not (nid in avail)
			btn.pressed.connect(func(): _on_enter_node(str(nid)))
			row_hb.add_child(btn)
		_map_box.add_child(row_hb)

	for c in _action_box.get_children():
		c.queue_free()
	if expedition.pending_phase == "rewards":
		var lbl := Label.new()
		lbl.text = _t("exp.pick_reward", "Choose a Reward:")
		_action_box.add_child(lbl)
		for i in range(expedition.pending_card_rewards.size()):
			var cid: String = str(expedition.pending_card_rewards[i])
			var b := Button.new()
			b.text = "+ Card: %s" % cid
			b.pressed.connect(func():
				expedition.pick_card_reward(i)
				_persist()
				_refresh()
			)
			_action_box.add_child(b)
		for i in range(expedition.pending_relic_rewards.size()):
			var rid: String = str(expedition.pending_relic_rewards[i])
			var b := Button.new()
			b.text = "+ Relic: %s" % rid
			b.pressed.connect(func():
				expedition.pick_relic_reward(i)
				_persist()
				_refresh()
			)
			_action_box.add_child(b)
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
				upg_b.text = "Upgrade %s" % str(c["card_id"])
				var uid := int(c["uid"])
				upg_b.pressed.connect(func():
					expedition.campfire_upgrade(uid)
					_persist()
					_refresh()
				)
				_action_box.add_child(upg_b)
				break
	elif expedition.pending_phase == "shop":
		for i in range((expedition.pending_shop.get("cards", []) as Array).size()):
			var sc: Dictionary = expedition.pending_shop["cards"][i]
			var b := Button.new()
			b.text = "%s (%d Kibble)" % [str(sc["card_id"]), int(sc["price"])]
			b.disabled = bool(sc["sold"]) or expedition.run_kibble < int(sc["price"])
			b.pressed.connect(func():
				expedition.shop_buy_card(i)
				_persist()
				_refresh()
			)
			_action_box.add_child(b)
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

	_deck_lbl.text = "Relics: %s
Deck (%d cards)" % [", ".join(expedition.relics), expedition.deck.size()]


func _on_enter_node(node_id: String) -> void:
	var res := expedition.enter_node(node_id)
	_persist()
	if bool(res.get("ok", false)) and str(res.get("phase", "")) == "fight":
		fight_requested.emit(expedition, res.get("node", {}))
	else:
		_refresh()


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.09, 0.96)
	sb.border_color = Color(0.74, 0.56, 0.34, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	return sb
