class_name DailySeededRunModal
extends Control

signal closed
signal run_requested(config: Dictionary, is_practice: bool)

const SimDailySeededRun = preload("res://sim/daily_seeded_run.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

var save_manager: SimSaveManager = null
var localization: ClowderLocalization = null
var _utc_date: String = ""
var _config: Dictionary = {}
var _share_box: TextEdit = null
var _status_lbl: Label = null
var _scored_btn: Button = null


func setup(p_save: SimSaveManager, p_loc: ClowderLocalization = null, utc_date_override: String = "") -> void:
	save_manager = p_save
	localization = p_loc
	if not utc_date_override.is_empty():
		_utc_date = utc_date_override
	else:
		var dt := Time.get_datetime_dict_from_system(true)
		_utc_date = "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]
	_config = SimDailySeededRun.get_daily_config(_utc_date)
	if save_manager != null and not save_manager.data.has("daily_seeded_run"):
		save_manager.data["daily_seeded_run"] = SimDailySeededRun.default_state()
	_build_ui()
	_refresh()


func _t(key: String, fallback: String) -> String:
	return localization.text(key, fallback) if localization != null else fallback


func _state() -> Dictionary:
	if save_manager == null:
		return SimDailySeededRun.default_state()
	return save_manager.data.get("daily_seeded_run", SimDailySeededRun.default_state())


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
	panel.custom_minimum_size = Vector2(720, 500)
	panel.offset_left = -360
	panel.offset_right = 360
	panel.offset_top = -250
	panel.offset_bottom = 250
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)
	var title := Label.new()
	title.text = "%s (%s)" % [_t("daily_run.title", "Daily Seeded Run"), _utc_date]
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = _t("ui.close", "Close")
	close_btn.pressed.connect(func(): closed.emit())
	hdr.add_child(close_btn)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	root.add_child(btns)

	_scored_btn = Button.new()
	_scored_btn.text = _t("daily_run.play_scored", "Play Scored Run (1/day)")
	_scored_btn.pressed.connect(func(): run_requested.emit(_config, false))
	btns.add_child(_scored_btn)

	var practice_btn := Button.new()
	practice_btn.text = _t("daily_run.play_practice", "Practice Run (Unlimited)")
	practice_btn.pressed.connect(func(): run_requested.emit(_config, true))
	btns.add_child(practice_btn)

	var copy_btn := Button.new()
	copy_btn.text = _t("daily_run.copy_share", "Copy Share Result")
	copy_btn.pressed.connect(func():
		if _share_box != null and not _share_box.text.is_empty():
			DisplayServer.clipboard_set(_share_box.text)
	)
	btns.add_child(copy_btn)

	_share_box = TextEdit.new()
	_share_box.editable = false
	_share_box.custom_minimum_size = Vector2(0, 170)
	root.add_child(_share_box)


func _refresh() -> void:
	var st := _state()
	var can_sc := SimDailySeededRun.can_submit_scored(st, _utc_date)
	_scored_btn.disabled = not bool(can_sc["allowed"])
	_status_lbl.text = "Seed #%d | Map: %s | Modifiers: %s | Cats: %s
Streak: %d (Best: %d)" % [
		int(_config["seed"]),
		str(_config["map_id"]),
		", ".join(_config["modifiers"]),
		", ".join(_config["cat_pool"]),
		int(st.get("current_streak", 0)),
		int(st.get("best_streak", 0))
	]
	var hist: Dictionary = st.get("history", {})
	if hist.has(_utc_date) and bool(hist[_utc_date].get("scored_done", false)):
		_share_box.text = SimDailySeededRun.build_share_text(_utc_date, _config, hist[_utc_date])
	else:
		_share_box.text = _t("daily_run.no_result", "Complete today's scored run to generate your shareable Wordle grid.")


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.09, 0.96)
	sb.border_color = Color(0.74, 0.56, 0.34, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	return sb
