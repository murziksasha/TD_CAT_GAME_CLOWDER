# Clowder: Alley Siege - Non-Blocking Skippable First-Time Tutorial Banner
class_name TutorialOverlay
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimTutorial = preload("res://sim/tutorial.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")

signal tutorial_skipped

var save_mgr: SimSaveManager = null
var title_lbl: Label = null
var desc_lbl: Label = null

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	_build_ui()
	refresh()

func _build_ui() -> void:
	set_anchors_preset(PRESET_CENTER_TOP)
	custom_minimum_size = Vector2(540, 74)
	offset_left = -270.0
	offset_top = 56.0
	offset_right = 270.0
	offset_bottom = 130.0
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override("panel", WoodTheme.card_style(true))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(text_box)

	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	text_box.add_child(title_lbl)

	desc_lbl = Label.new()
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(desc_lbl)

	var skip_btn := Button.new()
	skip_btn.text = "Skip"
	skip_btn.custom_minimum_size = Vector2(78, 34)
	skip_btn.pressed.connect(func():
		if save_mgr != null:
			SimTutorial.skip(save_mgr)
		visible = false
		tutorial_skipped.emit()
	)
	row.add_child(skip_btn)

func refresh() -> void:
	if save_mgr == null or not SimTutorial.is_active(save_mgr):
		visible = false
		return
	var step := SimTutorial.get_current_step(save_mgr)
	if step.is_empty():
		visible = false
		return
	visible = true
	if title_lbl != null:
		title_lbl.text = "Tutorial — " + str(step.get("fallback_title", ""))
	if desc_lbl != null:
		desc_lbl.text = str(step.get("fallback_desc", ""))
