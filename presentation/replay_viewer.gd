# Clowder: Alley Siege - Replay Playback HUD Overlay
class_name ReplayViewer
extends PanelContainer

const WoodTheme = preload("res://presentation/wood_theme.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

signal seek_requested(target_tick: int)
signal speed_changed(speed_mult: float)
signal paused_changed(is_paused: bool)
signal favorite_toggled(replay_id: String)
signal exit_requested

var localization: ClowderLocalization = null
var replay_id: String = ""
var total_ticks: int = 1
var is_paused: bool = false
var is_favorite: bool = false
var speed_mult: float = 1.0
var _updating_slider: bool = false

var status_lbl: Label
var play_pause_btn: Button
var speed_btn: Button
var fav_btn: Button
var seek_slider: HSlider

func setup(p_localization: ClowderLocalization = null) -> void:
	localization = p_localization
	_build_ui()
	visible = false

func _tx(key: String, fallback: String) -> String:
	if localization != null and not key.is_empty():
		return localization.text(key, fallback)
	return fallback

func _build_ui() -> void:
	set_anchors_preset(PRESET_BOTTOM_WIDE)
	offset_left = 180.0
	offset_right = -180.0
	offset_top = -92.0
	offset_bottom = -12.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	add_child(vbox)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vbox.add_child(top)

	status_lbl = Label.new()
	status_lbl.text = "REPLAY"
	status_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	status_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	top.add_child(status_lbl)

	play_pause_btn = Button.new()
	play_pause_btn.text = _tx("replay.pause", "Pause")
	play_pause_btn.pressed.connect(func():
		is_paused = not is_paused
		play_pause_btn.text = _tx("replay.play", "Play") if is_paused else _tx("replay.pause", "Pause")
		paused_changed.emit(is_paused)
	)
	top.add_child(play_pause_btn)

	speed_btn = Button.new()
	speed_btn.text = "1x"
	speed_btn.pressed.connect(func():
		if speed_mult < 1.0:
			speed_mult = 1.0
		elif speed_mult < 2.0:
			speed_mult = 2.0
		elif speed_mult < 4.0:
			speed_mult = 4.0
		else:
			speed_mult = 0.5
		speed_btn.text = "%sx" % str(speed_mult)
		speed_changed.emit(speed_mult)
	)
	top.add_child(speed_btn)

	fav_btn = Button.new()
	fav_btn.text = _tx("replay.fav", "Favorite")
	fav_btn.pressed.connect(func():
		favorite_toggled.emit(replay_id)
	)
	top.add_child(fav_btn)

	var exit_btn := Button.new()
	exit_btn.text = _tx("replay.exit", "Exit Replay")
	exit_btn.pressed.connect(func():
		visible = false
		exit_requested.emit()
	)
	top.add_child(exit_btn)

	seek_slider = HSlider.new()
	seek_slider.min_value = 0
	seek_slider.max_value = 100
	seek_slider.step = 1
	seek_slider.value_changed.connect(func(v: float):
		if not _updating_slider:
			seek_requested.emit(int(v))
	)
	vbox.add_child(seek_slider)

func open_replay(p_replay_id: String, p_total_ticks: int, p_fav: bool) -> void:
	replay_id = p_replay_id
	total_ticks = maxi(1, p_total_ticks)
	is_favorite = p_fav
	is_paused = false
	speed_mult = 1.0
	play_pause_btn.text = _tx("replay.pause", "Pause")
	speed_btn.text = "1x"
	set_favorite_state(p_fav)
	_updating_slider = true
	seek_slider.max_value = total_ticks
	seek_slider.value = 0
	_updating_slider = false
	visible = true

func set_favorite_state(fav: bool) -> void:
	is_favorite = fav
	fav_btn.text = _tx("replay.unfav", "* Favorited") if fav else _tx("replay.fav", "Favorite")

func update_progress(cur_tick: int, cur_round: int) -> void:
	status_lbl.text = "%s  |  %s %d  |  %d / %d" % [
		_tx("replay.badge", "REPLAY"),
		_tx("ui.round", "Round"),
		cur_round,
		cur_tick,
		total_ticks
	]
	_updating_slider = true
	seek_slider.value = clampi(cur_tick, 0, total_ticks)
	_updating_slider = false
