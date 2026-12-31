class_name CatYardModal
extends Control

signal closed

const SimCatYard = preload("res://sim/cat_yard.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")
const Round6Art = preload("res://presentation/round6_art.gd")
const YardBoard = preload("res://presentation/cat_yard_board.gd")

const PANEL_SIZE: Vector2 = Vector2(1080, 690)

var yard: SimCatYard = null
var save_manager: SimSaveManager = null
var localization: ClowderLocalization = null
var selected_building: String = "cafe"
var placing: bool = true
var inspected_cell: Vector2i = Vector2i(-1, -1)

var _info_lbl: Label = null
var _collect_btn: Button = null
var _hint_lbl: Label = null
var _palette: HBoxContainer = null
var _palette_btns: Dictionary = {}
var board: CatYardBoard = null
var _detail: VBoxContainer = null
var _detail_icon: TextureRect = null
var _detail_name: Label = null
var _detail_desc: Label = null
var _detail_stats: Label = null
var _upgrade_btn: Button = null
var _remove_btn: Button = null
var _message_lbl: Label = null


func setup(p_save: SimSaveManager, p_loc: ClowderLocalization = null) -> void:
	save_manager = p_save
	localization = p_loc
	yard = SimCatYard.new()
	yard.load_catalog()
	if save_manager != null and not save_manager.data.has("cat_yard"):
		save_manager.data["cat_yard"] = SimCatYard.default_state()
	_build_ui()
	_refresh()


func _t(key: String, fallback: String) -> String:
	return localization.text(key, fallback) if localization != null else fallback


func _yard_state() -> Dictionary:
	if save_manager == null:
		return SimCatYard.default_state()
	if not save_manager.data.has("cat_yard"):
		save_manager.data["cat_yard"] = SimCatYard.default_state()
	return save_manager.data["cat_yard"]


func _economy() -> Dictionary:
	if save_manager == null:
		return {}
	if not (save_manager.data.get("economy", null) is Dictionary):
		save_manager.data["economy"] = {}
	return save_manager.data["economy"]


func _building_name(bid: String) -> String:
	var bdef: Dictionary = yard.catalog.get(bid, {})
	return _t(str(bdef.get("name_key", "")), bid.replace("_", " ").capitalize())


func _building_desc(bid: String) -> String:
	var bdef: Dictionary = yard.catalog.get(bid, {})
	return _t(str(bdef.get("desc_key", "")), "")


func _currency_name(bdef: Dictionary) -> String:
	return _t("yard.bones", "Bones") if str(bdef.get("currency", "")) == "golden_bones" else "FC"


func _can_afford(bid: String) -> bool:
	var bdef: Dictionary = yard.catalog.get(bid, {})
	var eco := _economy()
	if str(bdef.get("currency", "fishcoin")) == "golden_bones":
		return int(eco.get("golden_bones", 0)) >= int(bdef.get("cost", 0))
	return int(eco.get("fishcoin", 0)) >= int(bdef.get("cost", 0))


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
	panel.custom_minimum_size = PANEL_SIZE
	panel.offset_left = -PANEL_SIZE.x * 0.5
	panel.offset_right = PANEL_SIZE.x * 0.5
	panel.offset_top = -PANEL_SIZE.y * 0.5
	panel.offset_bottom = PANEL_SIZE.y * 0.5
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)
	var title := Label.new()
	title.text = _t("yard.title", "Cat Yard — Cozy Hub")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_collect_btn = Button.new()
	_collect_btn.pressed.connect(_on_collect)
	hdr.add_child(_collect_btn)

	var close_btn := Button.new()
	close_btn.text = _t("ui.close", "Close")
	close_btn.pressed.connect(func(): closed.emit())
	hdr.add_child(close_btn)

	_info_lbl = Label.new()
	_info_lbl.add_theme_font_size_override("font_size", 14)
	root.add_child(_info_lbl)

	# Palette: one button per building with its painted sprite.
	_palette = HBoxContainer.new()
	_palette.name = "Palette"
	_palette.add_theme_constant_override("separation", 6)
	root.add_child(_palette)
	_palette_btns.clear()
	for bid in yard.catalog.keys():
		var bdef: Dictionary = yard.catalog[bid]
		var btn := Button.new()
		btn.name = "Palette_%s" % str(bid)
		btn.custom_minimum_size = Vector2(140, 64)
		btn.icon = Round6Art.building_texture(str(bid))
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 52)
		btn.text = "%s\n%d %s" % [_building_name(str(bid)), int(bdef.get("cost", 0)), _currency_name(bdef)]
		btn.tooltip_text = "%s\n%s" % [_building_name(str(bid)), _building_desc(str(bid))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var b_id := str(bid)
		btn.pressed.connect(func():
			selected_building = b_id
			placing = true
			inspected_cell = Vector2i(-1, -1)
			_refresh()
		)
		_palette.add_child(btn)
		_palette_btns[str(bid)] = btn

	_hint_lbl = Label.new()
	_hint_lbl.add_theme_font_size_override("font_size", 12)
	_hint_lbl.modulate = Color(1, 1, 1, 0.8)
	root.add_child(_hint_lbl)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	board = YardBoard.new()
	board.name = "YardBoard"
	board.level_text = _t("yard.level_short", "Lv.%d")
	board.setup(yard.grid_width, yard.grid_height)
	board.cell_pressed.connect(_on_cell_pressed)
	board.pile_pressed.connect(_on_collect)
	body.add_child(board)

	# Detail panel: info, upgrade and remove for the clicked building.
	var detail_panel := PanelContainer.new()
	detail_panel.name = "DetailPanel"
	detail_panel.custom_minimum_size = Vector2(380, 0)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.11, 0.08, 0.06, 0.9)
	dsb.border_color = Color(0.55, 0.42, 0.26)
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(8)
	dsb.set_content_margin_all(12)
	detail_panel.add_theme_stylebox_override("panel", dsb)
	body.add_child(detail_panel)

	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	detail_panel.add_child(_detail)

	_detail_icon = TextureRect.new()
	_detail_icon.name = "DetailIcon"
	_detail_icon.custom_minimum_size = Vector2(128, 128)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail.add_child(_detail_icon)

	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 19)
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(_detail_name)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 13)
	_detail.add_child(_detail_desc)

	_detail_stats = Label.new()
	_detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_stats.add_theme_font_size_override("font_size", 13)
	_detail.add_child(_detail_stats)

	_upgrade_btn = Button.new()
	_upgrade_btn.pressed.connect(_on_upgrade)
	_detail.add_child(_upgrade_btn)

	_remove_btn = Button.new()
	_remove_btn.text = _t("yard.remove", "Remove")
	_remove_btn.pressed.connect(_on_remove)
	_detail.add_child(_remove_btn)

	_message_lbl = Label.new()
	_message_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_lbl.add_theme_font_size_override("font_size", 12)
	_message_lbl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.55))
	_detail.add_child(_message_lbl)


func _on_collect() -> void:
	if save_manager == null:
		return
	var now_unix := int(Time.get_unix_time_from_system())
	var res := yard.collect_fishcoin(_yard_state(), _economy(), now_unix)
	if bool(res.get("ok", false)) and int(res.get("collected", 0)) > 0:
		_message_lbl.text = _t("yard.collected", "Collected %d Fishcoin.") % int(res.get("collected", 0))
	save_manager.save_profile()
	_refresh()


func _on_cell_pressed(gx: int, gy: int) -> void:
	if save_manager == null:
		return
	var st := _yard_state()
	var placed := yard.get_building_at(st, gx, gy)
	if placed.is_empty():
		var res := yard.place_building(st, _economy(), selected_building, gx, gy, int(Time.get_unix_time_from_system()))
		if bool(res.get("ok", false)):
			save_manager.save_profile()
			_message_lbl.text = ""
		else:
			_message_lbl.text = _reason_text(str(res.get("reason", "")))
		inspected_cell = Vector2i(-1, -1)
		placing = true
	else:
		inspected_cell = Vector2i(gx, gy)
		placing = false
		_message_lbl.text = ""
	_refresh()


func _reason_text(reason: String) -> String:
	match reason:
		"insufficient_fishcoin":
			return _t("yard.err_fishcoin", "Not enough Fishcoin.")
		"insufficient_golden_bones":
			return _t("yard.err_bones", "Not enough Golden Bones.")
		"max_level":
			return _t("yard.max_level", "Max level")
		_:
			return _t("yard.err_generic", "Can't do that here.")


func _on_upgrade() -> void:
	if save_manager == null or inspected_cell.x < 0:
		return
	var res := yard.upgrade_building(_yard_state(), _economy(), inspected_cell.x, inspected_cell.y)
	if bool(res.get("ok", false)):
		save_manager.save_profile()
		_message_lbl.text = ""
	else:
		_message_lbl.text = _reason_text(str(res.get("reason", "")))
	_refresh()


func _on_remove() -> void:
	if save_manager == null or inspected_cell.x < 0:
		return
	var res := yard.remove_building(_yard_state(), inspected_cell.x, inspected_cell.y)
	if bool(res.get("ok", false)):
		save_manager.save_profile()
	inspected_cell = Vector2i(-1, -1)
	placing = true
	_message_lbl.text = ""
	_refresh()
	if board != null and not board.cells.is_empty() and board.cells[0].is_inside_tree():
		board.cells[0].grab_focus()


func _refresh() -> void:
	var st := _yard_state()
	var now_unix := int(Time.get_unix_time_from_system())
	var pend := yard.compute_pending_fishcoin(st, now_unix)
	var rate := yard.compute_hourly_rate(st)
	var fc := int(_economy().get("fishcoin", 0))
	var gb := int(_economy().get("golden_bones", 0))
	_info_lbl.text = "Fishcoin: %d | Golden Bones: %d | Rate: %.0f FC/h (12h / 180 FC cap) | Selected: %s" % [fc, gb, rate, _building_name(selected_building)]
	_collect_btn.text = "%s (+%d FC)" % [_t("yard.collect", "Collect"), int(pend["pending"])]
	_collect_btn.disabled = int(pend["pending"]) <= 0
	_hint_lbl.text = _t("yard.hint", "Pick a building above, then choose an empty tile. Click a building to see its info, upgrade or remove it.")

	for bid in _palette_btns.keys():
		var pb: Button = _palette_btns[bid]
		pb.modulate = Color(1.0, 0.92, 0.6) if (placing and str(bid) == selected_building) else Color.WHITE

	if inspected_cell.x >= 0 and yard.get_building_at(st, inspected_cell.x, inspected_cell.y).is_empty():
		inspected_cell = Vector2i(-1, -1)
		placing = true

	board.set_state(st.get("placements", []), selected_building, placing, int(pend["pending"]), _can_afford(selected_building))
	board.pile_btn.tooltip_text = "%s (+%d FC)" % [_t("yard.collect", "Collect"), int(pend["pending"])]

	if inspected_cell.x >= 0:
		var p := yard.get_building_at(st, inspected_cell.x, inspected_cell.y)
		var bid := str(p.get("id", ""))
		var bdef: Dictionary = yard.catalog.get(bid, {})
		var lvl := int(p.get("level", 1))
		var max_lvl := int(bdef.get("max_level", 3))
		var rates: Array = bdef.get("fishcoin_per_hour", [0])
		_detail_icon.texture = Round6Art.building_texture(bid)
		_detail_name.text = _building_name(bid)
		_detail_desc.text = _building_desc(bid)
		var rate_now := float(rates[clampi(lvl - 1, 0, rates.size() - 1)])
		_detail_stats.text = "%s %d/%d · %.0f FC/h" % [_t("yard.level", "Level"), lvl, max_lvl, rate_now]
		if lvl >= max_lvl:
			_upgrade_btn.text = _t("yard.max_level", "Max level")
			_upgrade_btn.disabled = true
		else:
			var upg_costs: Array = bdef.get("upgrade_costs", [])
			var cost := int(upg_costs[lvl - 1]) if lvl - 1 < upg_costs.size() else 200
			_upgrade_btn.text = "%s (%d FC)" % [_t("yard.upgrade", "Upgrade"), cost]
			_upgrade_btn.disabled = false
		_upgrade_btn.visible = true
		_remove_btn.visible = true
	else:
		var bdef2: Dictionary = yard.catalog.get(selected_building, {})
		_detail_icon.texture = Round6Art.building_texture(selected_building)
		_detail_name.text = "%s: %s" % [_t("yard.placing", "Placing"), _building_name(selected_building)]
		_detail_desc.text = _building_desc(selected_building)
		_detail_stats.text = "%d %s · %.0f FC/h" % [int(bdef2.get("cost", 0)), _currency_name(bdef2), float((bdef2.get("fishcoin_per_hour", [0]) as Array)[0])]
		_upgrade_btn.visible = false
		_remove_btn.visible = false


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.09, 0.96)
	sb.border_color = Color(0.74, 0.56, 0.34, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	return sb
