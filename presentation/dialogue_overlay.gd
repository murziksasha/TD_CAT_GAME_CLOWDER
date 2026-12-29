# Clowder: Alley Siege - Storybook Dialogue Overlay
class_name DialogueOverlay
extends Control

const WoodTheme = preload("res://presentation/wood_theme.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

signal dialogue_finished(scene_id: String)

const NORMAL_CPS: float = 44.0
const FAST_CPS: float = 150.0

var localization: ClowderLocalization = null
var current_scene: Dictionary = {}
var lines: Array = []
var line_index: int = 0
var full_text: String = ""
var visible_chars_float: float = 0.0
var fast_forward: bool = false
var is_active: bool = false

var title_lbl: Label
var speaker_lbl: Label
var counter_lbl: Label
var body_lbl: Label
var portrait_rect: TextureRect
var portrait_fallback_lbl: Label
var next_btn: Button
var fast_btn: Button
var skip_btn: Button

func setup(p_localization: ClowderLocalization = null) -> void:
	localization = p_localization
	_build_ui()
	visible = false

func _tx(key: String, fallback: String) -> String:
	if localization != null and not key.is_empty():
		return localization.text(key, fallback)
	return fallback

func _build_ui() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.04, 0.03, 0.62)
	add_child(dim)

	var box := PanelContainer.new()
	box.set_anchors_preset(PRESET_BOTTOM_WIDE)
	box.offset_left = 110.0
	box.offset_right = -110.0
	box.offset_top = -235.0
	box.offset_bottom = -24.0
	box.add_theme_stylebox_override("panel", WoodTheme.panel_style())
	add_child(box)

	var root_hbox := HBoxContainer.new()
	root_hbox.add_theme_constant_override("separation", 16)
	box.add_child(root_hbox)

	# Portrait frame
	var p_frame := PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(144, 164)
	p_frame.add_theme_stylebox_override("panel", WoodTheme.card_style(true))
	root_hbox.add_child(p_frame)

	portrait_rect = TextureRect.new()
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.custom_minimum_size = Vector2(130, 148)
	p_frame.add_child(portrait_rect)

	portrait_fallback_lbl = Label.new()
	portrait_fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_fallback_lbl.add_theme_font_size_override("font_size", 28)
	portrait_fallback_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	portrait_fallback_lbl.visible = false
	p_frame.add_child(portrait_fallback_lbl)

	# Text column
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	root_hbox.add_child(col)

	var top_bar := HBoxContainer.new()
	col.add_child(top_bar)

	speaker_lbl = Label.new()
	speaker_lbl.add_theme_font_size_override("font_size", 20)
	speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	speaker_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	top_bar.add_child(speaker_lbl)

	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color(0.84, 0.76, 0.64))
	top_bar.add_child(title_lbl)

	counter_lbl = Label.new()
	counter_lbl.add_theme_font_size_override("font_size", 13)
	counter_lbl.add_theme_color_override("font_color", Color(0.75, 0.70, 0.62))
	counter_lbl.text = "  1/1"
	top_bar.add_child(counter_lbl)

	body_lbl = Label.new()
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.size_flags_vertical = SIZE_EXPAND_FILL
	body_lbl.add_theme_font_size_override("font_size", 17)
	body_lbl.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88))
	col.add_child(body_lbl)

	var btn_bar := HBoxContainer.new()
	btn_bar.alignment = BoxContainer.ALIGNMENT_END
	btn_bar.add_theme_constant_override("separation", 10)
	col.add_child(btn_bar)

	fast_btn = Button.new()
	fast_btn.text = _tx("story.fast_forward", "Fast >>")
	fast_btn.toggle_mode = true
	fast_btn.toggled.connect(func(pressed: bool): fast_forward = pressed)
	btn_bar.add_child(fast_btn)

	skip_btn = Button.new()
	skip_btn.text = _tx("story.skip", "Skip")
	skip_btn.pressed.connect(_finish_scene)
	btn_bar.add_child(skip_btn)

	next_btn = Button.new()
	next_btn.text = _tx("story.next", "Next")
	next_btn.custom_minimum_size = Vector2(110, 34)
	next_btn.pressed.connect(advance)
	btn_bar.add_child(next_btn)

func play_scene(scene: Dictionary) -> void:
	current_scene = scene.duplicate(true)
	lines = current_scene.get("lines", [])
	if lines.is_empty():
		_finish_scene()
		return
	line_index = 0
	is_active = true
	visible = true
	title_lbl.text = _tx(str(current_scene.get("title_key", "")), str(current_scene.get("title_fallback", "")))
	_show_current_line()

func _show_current_line() -> void:
	if line_index >= lines.size():
		_finish_scene()
		return
	var entry: Dictionary = lines[line_index]
	var spk := _tx(str(entry.get("speaker_key", "")), str(entry.get("speaker_fallback", "Cat")))
	speaker_lbl.text = spk
	full_text = _tx(str(entry.get("text_key", "")), str(entry.get("text_fallback", "")))
	visible_chars_float = 0.0
	body_lbl.text = full_text
	body_lbl.visible_characters = 0
	counter_lbl.text = "   %d / %d" % [line_index + 1, lines.size()]
	next_btn.text = _tx("story.finish", "Continue") if line_index == lines.size() - 1 else _tx("story.next", "Next")
	_load_portrait(str(entry.get("portrait_id", "pip")), str(entry.get("portrait_kind", "cat")), spk)

func _load_portrait(pid: String, kind: String, spk: String) -> void:
	var folder := "rats" if kind == "rat" else "cats"
	var path := "res://presentation/art/%s/%s.png" % [folder, pid]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex != null:
		portrait_rect.texture = tex
		portrait_rect.visible = true
		portrait_fallback_lbl.visible = false
	else:
		portrait_rect.texture = null
		portrait_rect.visible = false
		portrait_fallback_lbl.text = spk.left(2).to_upper()
		portrait_fallback_lbl.visible = true

func _process(delta: float) -> void:
	if not is_active or not visible:
		return
	if body_lbl.visible_characters < full_text.length():
		var cps := FAST_CPS if fast_forward else NORMAL_CPS
		visible_chars_float += cps * delta
		body_lbl.visible_characters = mini(full_text.length(), int(visible_chars_float))

func advance() -> void:
	if not is_active:
		return
	if body_lbl.visible_characters < full_text.length():
		visible_chars_float = float(full_text.length())
		body_lbl.visible_characters = full_text.length()
		return
	line_index += 1
	_show_current_line()

func _finish_scene() -> void:
	var sid := str(current_scene.get("id", ""))
	is_active = false
	visible = false
	dialogue_finished.emit(sid)

func _unhandled_input(event: InputEvent) -> void:
	if not is_active or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			advance()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_finish_scene()
			get_viewport().set_input_as_handled()
