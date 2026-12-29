# Clowder: Alley Siege - Settings & Accessibility Modal
class_name SettingsModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")

signal closed
signal settings_changed
signal replay_tutorial_pressed

var save_mgr: SimSaveManager
var auto_start_check: CheckBox
var shake_btn: OptionButton
var flash_check: CheckBox
var text_scale_btn: OptionButton
var audio_slider: HSlider
var lang_btn: OptionButton
var mouse_sprites: Dictionary = {}

func setup(p_save_mgr: SimSaveManager, p_mouse_sprites: Dictionary = {}) -> void:
	save_mgr = p_save_mgr
	mouse_sprites = p_mouse_sprites
	_build_ui()
	_load_current_settings()

func _get_icon(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	if tex.get_width() > tex.get_height() and tex.get_height() >= 32:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		var h := tex.get_height()
		atlas.region = Rect2(0, 0, h, h)
		return atlas
	return tex

func _build_ui() -> void:
	custom_minimum_size = Vector2(680, 560)
	offset_left = 300.0
	offset_top = 80.0
	offset_right = 980.0
	offset_bottom = 640.0

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	add_child(root_vbox)

	# Header
	var header_hbox := HBoxContainer.new()
	root_vbox.add_child(header_hbox)

	var title_lbl := Label.new()
	title_lbl.text = "Settings & Accessibility"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header_hbox.add_child(close_btn)

	root_vbox.add_child(HSeparator.new())

	# 0. Auto-Start Waves
	var auto_hbox := HBoxContainer.new()
	root_vbox.add_child(auto_hbox)
	var auto_lbl := Label.new()
	auto_lbl.text = "Auto-Start Waves (0.4s delay):"
	auto_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_hbox.add_child(auto_lbl)

	auto_start_check = CheckBox.new()
	auto_start_check.text = "Enabled"
	auto_start_check.toggled.connect(_on_setting_changed)
	auto_hbox.add_child(auto_start_check)

	# 1. Screen Shake
	var shake_hbox := HBoxContainer.new()
	root_vbox.add_child(shake_hbox)
	var shake_lbl := Label.new()
	shake_lbl.text = "Screen Shake Impact:"
	shake_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shake_hbox.add_child(shake_lbl)

	shake_btn = OptionButton.new()
	shake_btn.custom_minimum_size = Vector2(160, 36)
	shake_btn.add_item("Off", 0)
	shake_btn.add_item("Low (Default)", 1)
	shake_btn.add_item("Full", 2)
	shake_btn.item_selected.connect(_on_setting_changed)
	shake_hbox.add_child(shake_btn)

	# 2. VFX Flash Limiter
	var flash_hbox := HBoxContainer.new()
	root_vbox.add_child(flash_hbox)
	var flash_lbl := Label.new()
	flash_lbl.text = "Reduce High-Intensity Flashes:"
	flash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flash_hbox.add_child(flash_lbl)

	flash_check = CheckBox.new()
	flash_check.text = "Enabled"
	flash_check.toggled.connect(_on_setting_changed)
	flash_hbox.add_child(flash_check)

	# 3. Text Scaling
	var text_hbox := HBoxContainer.new()
	root_vbox.add_child(text_hbox)
	var text_lbl := Label.new()
	text_lbl.text = "UI Text Scaling:"
	text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_hbox.add_child(text_lbl)

	text_scale_btn = OptionButton.new()
	text_scale_btn.custom_minimum_size = Vector2(160, 36)
	text_scale_btn.add_item("100% (Default)", 0)
	text_scale_btn.add_item("125%", 1)
	text_scale_btn.add_item("150%", 2)
	text_scale_btn.item_selected.connect(_on_setting_changed)
	text_hbox.add_child(text_scale_btn)

	# 4. Audio Volume
	var audio_vbox := VBoxContainer.new()
	root_vbox.add_child(audio_vbox)
	var audio_lbl := Label.new()
	audio_lbl.text = "Audio Synthesizer Volume:"
	audio_vbox.add_child(audio_lbl)

	audio_slider = HSlider.new()
	audio_slider.min_value = 0.0
	audio_slider.max_value = 1.0
	audio_slider.step = 0.05
	audio_slider.value = 0.8
	audio_slider.value_changed.connect(_on_setting_changed)
	audio_vbox.add_child(audio_slider)

	# 5. Language
	var lang_hbox := HBoxContainer.new()
	root_vbox.add_child(lang_hbox)
	var lang_lbl := Label.new()
	lang_lbl.text = "Game Language:"
	lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_hbox.add_child(lang_lbl)

	lang_btn = OptionButton.new()
	lang_btn.custom_minimum_size = Vector2(160, 36)
	lang_btn.add_item("English (EN)", 0)
	lang_btn.add_item("Українська (UK)", 1)
	lang_btn.item_selected.connect(_on_setting_changed)
	lang_hbox.add_child(lang_btn)

	root_vbox.add_child(HSeparator.new())

	# Replay Tutorial button
	var tut_hbox := HBoxContainer.new()
	root_vbox.add_child(tut_hbox)
	var tut_lbl := Label.new()
	tut_lbl.text = "First-Time Alley Tutorial:"
	tut_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tut_hbox.add_child(tut_lbl)
	var replay_tut_btn := Button.new()
	replay_tut_btn.text = "Replay Tutorial"
	replay_tut_btn.custom_minimum_size = Vector2(160, 36)
	replay_tut_btn.pressed.connect(func():
		replay_tutorial_pressed.emit()
		visible = false
	)
	tut_hbox.add_child(replay_tut_btn)

	# 6. Permanent Coat Shape Strip (12 coats from Stage 3)
	var coat_hdr := Label.new()
	coat_hdr.text = "Coat Shape Language (Always Active):"
	coat_hdr.add_theme_font_size_override("font_size", 13)
	coat_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	root_vbox.add_child(coat_hdr)

	var coat_grid := GridContainer.new()
	coat_grid.columns = 6
	coat_grid.add_theme_constant_override("h_separation", 8)
	coat_grid.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(coat_grid)

	var coats := [
		{"id": "rust", "shape": "Notched ear"},
		{"id": "slate", "shape": "Flat cap"},
		{"id": "moss", "shape": "Leaf tail"},
		{"id": "grain", "shape": "Satchel"},
		{"id": "sugar", "shape": "Lollipop"},
		{"id": "soot", "shape": "Brush"},
		{"id": "frost", "shape": "Scarf"},
		{"id": "ink", "shape": "Wizard hat"},
		{"id": "iron", "shape": "Bucket"},
		{"id": "marble", "shape": "Stone slab"},
		{"id": "prism", "shape": "Crystal"},
		{"id": "porcelain", "shape": "Shell"}
	]
	for c in coats:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(96, 48)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = _get_icon(mouse_sprites.get(c["id"]))
		cell.add_child(icon)
		var lbl := Label.new()
		lbl.text = "%s\n(%s)" % [str(c["id"]).capitalize(), c["shape"]]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 10)
		cell.add_child(lbl)
		coat_grid.add_child(cell)

func _load_current_settings() -> void:
	if save_mgr == null:
		return
	var s: Dictionary = save_mgr.data.get("settings", {})

	auto_start_check.button_pressed = bool(s.get("auto_start", false))

	match str(s.get("screen_shake", "low")):
		"off": shake_btn.selected = 0
		"low": shake_btn.selected = 1
		"full": shake_btn.selected = 2

	flash_check.button_pressed = bool(s.get("vfx_reduced", false))

	match int(s.get("text_scale", 100)):
		100: text_scale_btn.selected = 0
		125: text_scale_btn.selected = 1
		150: text_scale_btn.selected = 2

	audio_slider.value = float(s.get("audio_volume", 0.8))

	var l = str(s.get("language", "en"))
	lang_btn.selected = 1 if l == "uk" else 0

func _on_setting_changed(_val = null) -> void:
	if save_mgr == null:
		return
	var s: Dictionary = save_mgr.data.get("settings", {})

	s["auto_start"] = auto_start_check.button_pressed

	var shake_options = ["off", "low", "full"]
	s["screen_shake"] = shake_options[shake_btn.selected]

	s["vfx_reduced"] = flash_check.button_pressed

	var scale_options = [100, 125, 150]
	s["text_scale"] = scale_options[text_scale_btn.selected]

	s["audio_volume"] = audio_slider.value

	s["language"] = "uk" if lang_btn.selected == 1 else "en"

	save_mgr.data["settings"] = s
	save_mgr.save_profile()
	settings_changed.emit()
