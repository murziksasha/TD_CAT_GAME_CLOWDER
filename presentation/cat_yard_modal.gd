class_name CatYardModal
extends Control

signal closed

const SimCatYard = preload("res://sim/cat_yard.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

var yard: SimCatYard = null
var save_manager: SimSaveManager = null
var localization: ClowderLocalization = null
var selected_building: String = "cafe"

var _info_lbl: Label = null
var _collect_btn: Button = null
var _grid: GridContainer = null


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
	panel.custom_minimum_size = Vector2(820, 520)
	panel.offset_left = -410
	panel.offset_right = 410
	panel.offset_top = -260
	panel.offset_bottom = 260
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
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

	var palette := HBoxContainer.new()
	palette.add_theme_constant_override("separation", 6)
	root.add_child(palette)
	for bid in yard.catalog.keys():
		var bdef: Dictionary = yard.catalog[bid]
		var btn := Button.new()
		btn.text = "%s (%d %s)" % [
			_t(str(bdef.get("name_key", "")), str(bid)),
			int(bdef.get("cost", 0)),
			"Bones" if str(bdef.get("currency", "")) == "golden_bones" else "FC"
		]
		var b_id := str(bid)
		btn.pressed.connect(func():
			selected_building = b_id
			_refresh()
		)
		palette.add_child(btn)

	_grid = GridContainer.new()
	_grid.columns = yard.grid_width
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_grid)


func _on_collect() -> void:
	if save_manager == null:
		return
	var now_unix := int(Time.get_unix_time_from_system())
	yard.collect_fishcoin(_yard_state(), save_manager.data.get("economy", {}), now_unix)
	save_manager.save_profile()
	_refresh()


func _refresh() -> void:
	var st := _yard_state()
	var now_unix := int(Time.get_unix_time_from_system())
	var pend := yard.compute_pending_fishcoin(st, now_unix)
	var rate := yard.compute_hourly_rate(st)
	var fc := int(save_manager.data.get("economy", {}).get("fishcoin", 0)) if save_manager != null else 0
	var gb := int(save_manager.data.get("economy", {}).get("golden_bones", 0)) if save_manager != null else 0
	_info_lbl.text = "Fishcoin: %d | Golden Bones: %d | Rate: %.0f FC/h (12h / 180 FC cap) | Selected: %s" % [fc, gb, rate, selected_building]
	_collect_btn.text = "%s (+%d FC)" % [_t("yard.collect", "Collect"), int(pend["pending"])]
	_collect_btn.disabled = int(pend["pending"]) <= 0

	for c in _grid.get_children():
		c.queue_free()
	for gy in range(yard.grid_height):
		for gx in range(yard.grid_width):
			var b := Button.new()
			b.custom_minimum_size = Vector2(115, 72)
			var placed := yard.get_building_at(st, gx, gy)
			if placed.is_empty():
				b.text = "+ (%d,%d)" % [gx, gy]
				var x := gx
				var y := gy
				b.pressed.connect(func():
					if save_manager != null:
						yard.place_building(_yard_state(), save_manager.data.get("economy", {}), selected_building, x, y, int(Time.get_unix_time_from_system()))
						save_manager.save_profile()
						_refresh()
				)
			else:
				b.text = "%s
Lv.%d (Upg)" % [str(placed["id"]), int(placed["level"])]
				var x := gx
				var y := gy
				b.pressed.connect(func():
					if save_manager != null:
						yard.upgrade_building(_yard_state(), save_manager.data.get("economy", {}), x, y)
						save_manager.save_profile()
						_refresh()
				)
			_grid.add_child(b)


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.09, 0.96)
	sb.border_color = Color(0.74, 0.56, 0.34, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	return sb
