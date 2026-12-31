class_name PhotoModeController
extends Control

signal photo_mode_changed(active: bool)
signal screenshot_saved(path: String)

const SCREENSHOT_DIR: String = "user://screenshots"
const FILTERS: Array[String] = ["none", "warm_storybook", "sepia_alley", "noir_lantern", "vivid_bloom"]

var active: bool = false
var filter_index: int = 0
var camera_offset: Vector2 = Vector2.ZERO
var camera_zoom: float = 1.0
var _tint_rect: ColorRect = null
var _bar: HBoxContainer = null
var _filter_lbl: Label = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_tint_rect = ColorRect.new()
	_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.color = Color(0, 0, 0, 0)
	add_child(_tint_rect)

	_bar = HBoxContainer.new()
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_top = -48
	_bar.offset_bottom = -8
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("separation", 10)
	add_child(_bar)

	var flt_btn := Button.new()
	flt_btn.text = "Cycle Filter"
	flt_btn.pressed.connect(cycle_filter)
	_bar.add_child(flt_btn)

	_filter_lbl = Label.new()
	_filter_lbl.text = "Filter: none"
	_bar.add_child(_filter_lbl)

	var snap_btn := Button.new()
	snap_btn.text = "Save Screenshot"
	snap_btn.pressed.connect(func(): capture_screenshot())
	_bar.add_child(snap_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Photo Mode"
	exit_btn.pressed.connect(func(): set_active(false))
	_bar.add_child(exit_btn)


func set_active(p_active: bool) -> void:
	active = p_active
	visible = active
	if not active:
		camera_offset = Vector2.ZERO
		camera_zoom = 1.0
		filter_index = 0
		_apply_filter_visual()
	photo_mode_changed.emit(active)


func pan_camera(delta: Vector2) -> void:
	if not active:
		return
	camera_offset = Vector2(
		clampf(camera_offset.x + delta.x, -320.0, 320.0),
		clampf(camera_offset.y + delta.y, -200.0, 200.0)
	)


func adjust_zoom(delta: float) -> void:
	if not active:
		return
	camera_zoom = clampf(camera_zoom + delta, 0.75, 2.25)


func cycle_filter() -> String:
	filter_index = (filter_index + 1) % FILTERS.size()
	_apply_filter_visual()
	return FILTERS[filter_index]


func get_current_filter() -> String:
	return FILTERS[filter_index]


func _apply_filter_visual() -> void:
	var fname := FILTERS[filter_index]
	if _filter_lbl != null:
		_filter_lbl.text = "Filter: %s" % fname
	if _tint_rect == null:
		return
	match fname:
		"warm_storybook":
			_tint_rect.color = Color(1.0, 0.85, 0.62, 0.14)
		"sepia_alley":
			_tint_rect.color = Color(0.55, 0.38, 0.20, 0.22)
		"noir_lantern":
			_tint_rect.color = Color(0.08, 0.10, 0.18, 0.28)
		"vivid_bloom":
			_tint_rect.color = Color(1.0, 0.94, 0.80, 0.10)
		_:
			_tint_rect.color = Color(0, 0, 0, 0)


func capture_screenshot(timestamp_tag: String = "") -> String:
	if not DirAccess.dir_exists_absolute(SCREENSHOT_DIR):
		DirAccess.make_dir_recursive_absolute(SCREENSHOT_DIR)
	var tag := timestamp_tag if not timestamp_tag.is_empty() else str(int(Time.get_unix_time_from_system()))
	var out_path := "%s/clowder_%s.png" % [SCREENSHOT_DIR, tag]
	var vp := get_viewport()
	if vp != null and vp.get_texture() != null:
		var img := vp.get_texture().get_image()
		if img != null:
			img.save_png(out_path)
			screenshot_saved.emit(out_path)
			return out_path
	return out_path
