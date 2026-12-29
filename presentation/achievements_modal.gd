# Clowder: Alley Siege - Achievements Screen & Toast Banner
class_name AchievementsModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimAchievements = preload("res://sim/achievements.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")

var save_mgr: SimSaveManager = null
var header_lbl: Label = null
var list_vbox: VBoxContainer = null

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	_build_ui()
	refresh()

func _build_ui() -> void:
	set_anchors_preset(PRESET_CENTER)
	custom_minimum_size = Vector2(720, 560)
	offset_left = -360.0
	offset_top = -280.0
	offset_right = 360.0
	offset_bottom = 280.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)

	header_lbl = Label.new()
	header_lbl.text = "Achievements (0/20)"
	header_lbl.add_theme_font_size_override("font_size", 24)
	header_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	header_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(header_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(96, 36)
	close_btn.pressed.connect(func(): visible = false)
	top.add_child(close_btn)

	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(list_vbox)

func refresh() -> void:
	if list_vbox == null or save_mgr == null:
		return
	for c in list_vbox.get_children():
		c.queue_free()

	var defs := SimAchievements.load_definitions()
	var unlocked := SimAchievements.get_unlocked_count(save_mgr)
	if header_lbl != null:
		header_lbl.text = "Achievements (%d / %d)" % [unlocked, defs.size()]

	for item in defs:
		var aid := str(item.get("id", ""))
		var done := SimAchievements.is_unlocked(save_mgr, aid)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", WoodTheme.card_style(done))
		list_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var badge := Label.new()
		badge.text = "[DONE]" if done else "[LOCK]"
		badge.custom_minimum_size = Vector2(68, 0)
		badge.add_theme_color_override("font_color", Color(0.45, 0.96, 0.52) if done else Color(0.68, 0.62, 0.56))
		row.add_child(badge)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(info)

		var title := Label.new()
		title.text = str(item.get("name", aid))
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55) if done else Color(0.92, 0.88, 0.82))
		info.add_child(title)

		var desc := Label.new()
		desc.text = str(item.get("desc", ""))
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.78, 0.74, 0.68))
		info.add_child(desc)

		var reward_lbl := Label.new()
		var fc := int(item.get("reward_fishcoin", 0))
		var cosm := str(item.get("reward_cosmetic", ""))
		var rtxt := "+%d Fishcoin" % fc
		if not cosm.is_empty():
			rtxt += " + Cosmetic"
		reward_lbl.text = rtxt
		reward_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
		row.add_child(reward_lbl)
