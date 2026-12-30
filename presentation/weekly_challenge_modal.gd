# Clowder: Alley Siege - Weekly Challenge Modal
# Computes ISO week key & UTC unix timestamp in presentation and passes them to SimWeeklyChallenge.
class_name WeeklyChallengeModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimWeeklyChallenge = preload("res://sim/weekly_challenge.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")

signal launch_weekly_challenge(challenge: Dictionary)

var save_mgr: SimSaveManager = null
var week_lbl: Label = null
var details_lbl: Label = null
var status_lbl: Label = null
var play_btn: Button = null
var current_challenge: Dictionary = {}

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	_build_ui()
	refresh()

static func current_iso_week_key() -> String:
	var dt := Time.get_datetime_dict_from_system(true)
	return SimWeeklyChallenge.compute_iso_week_key(int(dt["year"]), int(dt["month"]), int(dt["day"]))

func _build_ui() -> void:
	set_anchors_preset(PRESET_CENTER)
	custom_minimum_size = Vector2(560, 400)
	offset_left = -280.0
	offset_top = -200.0
	offset_right = 280.0
	offset_bottom = 200.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)

	var title := Label.new()
	title.text = "Weekly Alley Challenge"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(92, 36)
	close_btn.pressed.connect(func(): visible = false)
	top.add_child(close_btn)

	root.add_child(HSeparator.new())

	week_lbl = Label.new()
	week_lbl.add_theme_font_size_override("font_size", 16)
	week_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
	root.add_child(week_lbl)

	details_lbl = Label.new()
	details_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_lbl.size_flags_vertical = SIZE_EXPAND_FILL
	details_lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.78))
	root.add_child(details_lbl)

	status_lbl = Label.new()
	status_lbl.add_theme_font_size_override("font_size", 14)
	root.add_child(status_lbl)

	play_btn = Button.new()
	play_btn.text = "Play Weekly Challenge"
	play_btn.custom_minimum_size = Vector2(0, 44)
	play_btn.add_theme_color_override("font_color", Color(0.45, 0.95, 0.52))
	play_btn.pressed.connect(func():
		visible = false
		launch_weekly_challenge.emit(current_challenge)
	)
	root.add_child(play_btn)

func refresh() -> void:
	if save_mgr == null:
		return
	var wk := current_iso_week_key()
	current_challenge = SimWeeklyChallenge.get_weekly_challenge(wk)
	var claimed := SimWeeklyChallenge.is_week_claimed(save_mgr, wk)
	if week_lbl != null:
		week_lbl.text = "ISO Week %s  |  Seed #%d" % [wk, int(current_challenge["seed"])]
	var mods: Array = current_challenge.get("modifiers", [])
	var mod_lines := ""
	for m in mods:
		mod_lines += "
  - %s: %s" % [str(m.get("name", "")), str(m.get("desc", ""))]
	if details_lbl != null:
		details_lbl.text = "Map: %s
Mode: %s
Active Modifiers:%s

First Weekly Clear Reward: +%d Golden Bones & +%d Fishcoin" % [
			str(current_challenge["map_id"]).replace("_", " ").capitalize(),
			str(current_challenge["mode"]).capitalize(),
			mod_lines,
			int(current_challenge["reward_golden_bones"]),
			int(current_challenge["reward_fishcoin"])
		]
	if status_lbl != null:
		if claimed:
			status_lbl.text = "Reward already claimed for %s. You may replay for practice!" % wk
			status_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.60))
		else:
			status_lbl.text = "Weekly Golden Bones reward available!"
			status_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
