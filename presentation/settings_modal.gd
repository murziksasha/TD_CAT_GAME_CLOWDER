# Clowder: Alley Siege - Settings & Accessibility Modal
class_name SettingsModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const PresentationAccessibility = preload("res://presentation/accessibility.gd")
const PresentationGamepadInput = preload("res://presentation/gamepad_input.gd")
const SimSaveTransfer = preload("res://sim/save_transfer.gd")

signal closed
signal settings_changed
signal replay_tutorial_pressed

var save_mgr: SimSaveManager
var auto_start_check: CheckBox
var shake_btn: OptionButton
var flash_check: CheckBox
var text_scale_btn: OptionButton
var colorblind_btn: OptionButton
var high_contrast_check: CheckBox
var keybind_buttons: Dictionary = {}
var listening_action: String = ""
var gamepad_layout_btn: OptionButton
var gamepad_buttons: Dictionary = {}
var listening_gamepad_action: String = ""
var save_status_lbl: Label
var export_dialog: FileDialog
var import_dialog: FileDialog
var import_confirm_dialog: ConfirmationDialog
var _pending_import_path: String = ""
var audio_slider: HSlider
var music_slider: HSlider
var sfx_slider: HSlider
var master_mute_check: CheckBox
var music_mute_check: CheckBox
var sfx_mute_check: CheckBox
var lang_btn: OptionButton
var event_preview_btn: OptionButton
var mouse_sprites: Dictionary = {}
var _loading_ui: bool = false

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

func _add_volume_row(parent: VBoxContainer, label_text: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(160, 0)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 0.8
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_on_setting_changed)
	row.add_child(slider)

	var mute_cb := CheckBox.new()
	mute_cb.text = "Mute"
	mute_cb.toggled.connect(_on_setting_changed)
	row.add_child(mute_cb)

	return {"slider": slider, "mute": mute_cb}

func _build_ui() -> void:
	custom_minimum_size = Vector2(720, 600)
	offset_left = 280.0
	offset_top = 60.0
	offset_right = 1000.0
	offset_bottom = 660.0

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	add_child(outer_vbox)

	# Header
	var header_hbox := HBoxContainer.new()
	outer_vbox.add_child(header_hbox)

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

	outer_vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.add_child(scroll)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(root_vbox)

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
	text_scale_btn.add_item("80%", 80)
	text_scale_btn.add_item("90%", 90)
	text_scale_btn.add_item("100% (Default)", 100)
	text_scale_btn.add_item("115%", 115)
	text_scale_btn.add_item("125%", 125)
	text_scale_btn.add_item("140%", 140)
	text_scale_btn.add_item("150%", 150)
	text_scale_btn.item_selected.connect(_on_setting_changed)
	text_hbox.add_child(text_scale_btn)


	# 3b. Colorblind Palette Mode
	var cb_hbox := HBoxContainer.new()
	root_vbox.add_child(cb_hbox)
	var cb_lbl := Label.new()
	cb_lbl.text = "Colorblind Palette & Immunity Patterns:"
	cb_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb_hbox.add_child(cb_lbl)

	colorblind_btn = OptionButton.new()
	colorblind_btn.custom_minimum_size = Vector2(180, 36)
	colorblind_btn.add_item("Off (Default)", 0)
	colorblind_btn.add_item("Deuteranopia", 1)
	colorblind_btn.add_item("Protanopia", 2)
	colorblind_btn.add_item("Tritanopia", 3)
	colorblind_btn.item_selected.connect(_on_setting_changed)
	cb_hbox.add_child(colorblind_btn)

	# 3c. High-Contrast Path Outline
	var hc_hbox := HBoxContainer.new()
	root_vbox.add_child(hc_hbox)
	var hc_lbl := Label.new()
	hc_lbl.text = "High-Contrast Path Outline:"
	hc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hc_hbox.add_child(hc_lbl)

	high_contrast_check = CheckBox.new()
	high_contrast_check.text = "Enabled"
	high_contrast_check.toggled.connect(_on_setting_changed)
	hc_hbox.add_child(high_contrast_check)

	# 3d. Key Rebinding
	var kb_hdr_row := HBoxContainer.new()
	root_vbox.add_child(kb_hdr_row)
	var kb_hdr := Label.new()
	kb_hdr.text = "Hotkey Rebinding (click a button, then press a key):"
	kb_hdr.add_theme_font_size_override("font_size", 13)
	kb_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	kb_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb_hdr_row.add_child(kb_hdr)

	var kb_reset_btn := Button.new()
	kb_reset_btn.text = "Reset Keys"
	kb_reset_btn.pressed.connect(_on_reset_keybindings)
	kb_hdr_row.add_child(kb_reset_btn)

	var kb_grid := GridContainer.new()
	kb_grid.columns = 2
	kb_grid.add_theme_constant_override("h_separation", 12)
	kb_grid.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(kb_grid)

	var kb_labels := {
		"clowder_start_wave": "Start Wave",
		"clowder_speed_1": "Speed 1x",
		"clowder_speed_2": "Speed 2x",
		"clowder_speed_3": "Speed 3x",
		"clowder_cat_1": "Cat Slot 1",
		"clowder_cat_2": "Cat Slot 2",
		"clowder_cat_3": "Cat Slot 3",
		"clowder_cat_4": "Cat Slot 4",
		"clowder_upgrade": "Upgrade Cat",
		"clowder_sell": "Sell Cat",
		"clowder_hero_1": "Hero Ability 1",
		"clowder_hero_2": "Hero Ability 2"
	}
	for act in PresentationAccessibility.ACTION_ORDER:
		var cell_row := HBoxContainer.new()
		cell_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var albl := Label.new()
		albl.text = str(kb_labels.get(act, act))
		albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell_row.add_child(albl)
		var abtn := Button.new()
		abtn.custom_minimum_size = Vector2(105, 30)
		abtn.pressed.connect(func(): _begin_rebind(act))
		cell_row.add_child(abtn)
		kb_grid.add_child(cell_row)
		keybind_buttons[act] = abtn

	# 3e. Gamepad Layout & Rebinding
	var gp_layout_hbox := HBoxContainer.new()
	root_vbox.add_child(gp_layout_hbox)
	var gp_layout_lbl := Label.new()
	gp_layout_lbl.text = "Controller Prompts:"
	gp_layout_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gp_layout_hbox.add_child(gp_layout_lbl)
	gamepad_layout_btn = OptionButton.new()
	gamepad_layout_btn.add_item("Auto-Detect")
	gamepad_layout_btn.add_item("Xbox (A/B/X/Y)")
	gamepad_layout_btn.add_item("PlayStation (Cross/Circle)")
	gamepad_layout_btn.item_selected.connect(_on_setting_changed)
	gp_layout_hbox.add_child(gamepad_layout_btn)

	var gp_hdr_row := HBoxContainer.new()
	root_vbox.add_child(gp_hdr_row)
	var gp_hdr := Label.new()
	gp_hdr.text = "Gamepad Rebinding (click, then press controller button):"
	gp_hdr.add_theme_font_size_override("font_size", 13)
	gp_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	gp_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gp_hdr_row.add_child(gp_hdr)
	var gp_reset_btn := Button.new()
	gp_reset_btn.text = "Reset Gamepad"
	gp_reset_btn.pressed.connect(_on_reset_gamepad_bindings)
	gp_hdr_row.add_child(gp_reset_btn)

	var gp_grid := GridContainer.new()
	gp_grid.columns = 2
	gp_grid.add_theme_constant_override("h_separation", 12)
	gp_grid.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(gp_grid)
	var gp_labels := {
		"clowder_gp_confirm": "Place / Confirm",
		"clowder_gp_cancel": "Cancel / Back",
		"clowder_gp_upgrade": "Upgrade Cat",
		"clowder_gp_target": "Cycle Target",
		"clowder_gp_sell": "Sell Cat",
		"clowder_gp_radial": "Cat Radial Menu",
		"clowder_gp_prev_cat": "Previous Cat",
		"clowder_gp_next_cat": "Next Cat",
		"clowder_gp_start_wave": "Start Wave",
		"clowder_gp_speed": "Cycle Speed",
		"clowder_gp_hero_1": "Hero Ability 1",
		"clowder_gp_hero_2": "Hero Ability 2",
		"clowder_gp_trick": "Use Trick",
		"clowder_gp_pause": "Pause Menu"
	}
	for gp_act in PresentationGamepadInput.GAMEPAD_ACTION_ORDER:
		var gp_row := HBoxContainer.new()
		gp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var glbl := Label.new()
		glbl.text = str(gp_labels.get(gp_act, gp_act))
		glbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gp_row.add_child(glbl)
		var gbtn := Button.new()
		gbtn.custom_minimum_size = Vector2(105, 30)
		gbtn.pressed.connect(func(): _begin_gamepad_rebind(gp_act))
		gp_row.add_child(gbtn)
		gp_grid.add_child(gp_row)
		gamepad_buttons[gp_act] = gbtn

	root_vbox.add_child(HSeparator.new())

	# 4. Audio Mixer (Master, Music, SFX + Mute)
	var audio_hdr := Label.new()
	audio_hdr.text = "Audio Mixer:"
	audio_hdr.add_theme_font_size_override("font_size", 14)
	audio_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	root_vbox.add_child(audio_hdr)

	var master_row := _add_volume_row(root_vbox, "Master Volume:")
	audio_slider = master_row["slider"]
	master_mute_check = master_row["mute"]

	var music_row := _add_volume_row(root_vbox, "Music Volume:")
	music_slider = music_row["slider"]
	music_mute_check = music_row["mute"]

	var sfx_row := _add_volume_row(root_vbox, "SFX Volume:")
	sfx_slider = sfx_row["slider"]
	sfx_mute_check = sfx_row["mute"]

	root_vbox.add_child(HSeparator.new())

	# 4b. Seasonal Event Preview Override
	var ev_hbox := HBoxContainer.new()
	root_vbox.add_child(ev_hbox)
	var ev_lbl := Label.new()
	ev_lbl.text = "Seasonal Event Preview:"
	ev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_hbox.add_child(ev_lbl)
	event_preview_btn = OptionButton.new()
	event_preview_btn.add_item("Auto (Real Calendar)")
	event_preview_btn.add_item("Preview: New Year Lantern Festival")
	event_preview_btn.item_selected.connect(_on_setting_changed)
	ev_hbox.add_child(event_preview_btn)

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
	lang_btn.add_item("Русский (RU)", 2)
	lang_btn.item_selected.connect(_on_setting_changed)
	lang_hbox.add_child(lang_btn)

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

	root_vbox.add_child(HSeparator.new())


	# 5b. Save Profile Export / Import
	var save_hdr := Label.new()
	save_hdr.text = "Save Profile Backup (Export / Import):"
	save_hdr.add_theme_font_size_override("font_size", 13)
	save_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	root_vbox.add_child(save_hdr)

	var save_btn_row := HBoxContainer.new()
	save_btn_row.add_theme_constant_override("separation", 10)
	root_vbox.add_child(save_btn_row)

	var export_btn := Button.new()
	export_btn.text = "Export Save..."
	export_btn.custom_minimum_size = Vector2(160, 34)
	export_btn.pressed.connect(_on_export_save_pressed)
	save_btn_row.add_child(export_btn)

	var import_btn := Button.new()
	import_btn.text = "Import Save..."
	import_btn.custom_minimum_size = Vector2(160, 34)
	import_btn.pressed.connect(_on_import_save_pressed)
	save_btn_row.add_child(import_btn)

	save_status_lbl = Label.new()
	save_status_lbl.text = ""
	save_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_status_lbl.add_theme_font_size_override("font_size", 12)
	save_btn_row.add_child(save_status_lbl)

	export_dialog = FileDialog.new()
	export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	export_dialog.filters = PackedStringArray(["*.json ; Clowder Save Profile"])
	export_dialog.current_file = "clowder_profile_export.json"
	export_dialog.file_selected.connect(_on_export_file_selected)
	add_child(export_dialog)

	import_dialog = FileDialog.new()
	import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	import_dialog.filters = PackedStringArray(["*.json ; Clowder Save Profile"])
	import_dialog.file_selected.connect(_on_import_file_selected)
	add_child(import_dialog)

	import_confirm_dialog = ConfirmationDialog.new()
	import_confirm_dialog.title = "Confirm Save Import"
	import_confirm_dialog.confirmed.connect(_on_import_confirmed)
	add_child(import_confirm_dialog)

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
	_loading_ui = true
	var s: Dictionary = save_mgr.data.get("settings", {})

	auto_start_check.button_pressed = bool(s.get("auto_start", false))

	match str(s.get("screen_shake", "low")):
		"off": shake_btn.selected = 0
		"low": shake_btn.selected = 1
		"full": shake_btn.selected = 2

	flash_check.button_pressed = bool(s.get("reduce_flashing", s.get("vfx_reduced", false)))

	var ui_pct := PresentationAccessibility.clamp_ui_scale(int(s.get("ui_scale", s.get("text_scale", 100))))
	var best_idx := 2
	for i in range(text_scale_btn.item_count):
		if text_scale_btn.get_item_id(i) == ui_pct:
			best_idx = i
			break
	text_scale_btn.selected = best_idx

	var cbm := PresentationAccessibility.normalize_colorblind_mode(str(s.get("colorblind_mode", "none")))
	colorblind_btn.selected = PresentationAccessibility.VALID_COLORBLIND_MODES.find(cbm)
	high_contrast_check.button_pressed = bool(s.get("high_contrast_path", false))
	var gpl := PresentationGamepadInput.normalize_layout(str(s.get("gamepad_layout", "auto")))
	gamepad_layout_btn.selected = PresentationGamepadInput.VALID_LAYOUTS.find(gpl)
	_refresh_keybind_buttons()
	_refresh_gamepad_buttons()

	audio_slider.value = float(s.get("audio_master_volume", s.get("audio_volume", 0.8)))
	music_slider.value = float(s.get("audio_music_volume", 0.65))
	sfx_slider.value = float(s.get("audio_sfx_volume", 0.85))
	master_mute_check.button_pressed = bool(s.get("audio_master_muted", false))
	music_mute_check.button_pressed = bool(s.get("audio_music_muted", false))
	sfx_mute_check.button_pressed = bool(s.get("audio_sfx_muted", false))

	var ep := str(s.get("event_preview_id", ""))
	if event_preview_btn != null:
		event_preview_btn.selected = 1 if ep == "new_year_lantern_festival" else 0
	var l = str(s.get("language", "en"))
	lang_btn.selected = 2 if l == "ru" else (1 if l == "uk" else 0)
	_loading_ui = false

func _on_setting_changed(_val = null) -> void:
	if save_mgr == null or _loading_ui:
		return
	var s: Dictionary = save_mgr.data.get("settings", {})

	s["auto_start"] = auto_start_check.button_pressed

	var shake_options = ["off", "low", "full"]
	s["screen_shake"] = shake_options[shake_btn.selected]

	s["vfx_reduced"] = flash_check.button_pressed
	s["reduce_flashing"] = flash_check.button_pressed

	var chosen_scale := text_scale_btn.get_item_id(text_scale_btn.selected)
	s["ui_scale"] = PresentationAccessibility.clamp_ui_scale(chosen_scale)
	s["text_scale"] = s["ui_scale"]
	s["colorblind_mode"] = PresentationAccessibility.VALID_COLORBLIND_MODES[clampi(colorblind_btn.selected, 0, 3)]
	s["high_contrast_path"] = high_contrast_check.button_pressed
	s["gamepad_layout"] = PresentationGamepadInput.VALID_LAYOUTS[clampi(gamepad_layout_btn.selected, 0, 2)]
	_refresh_gamepad_buttons()

	s["audio_master_volume"] = audio_slider.value
	s["audio_volume"] = audio_slider.value
	s["audio_music_volume"] = music_slider.value
	s["audio_sfx_volume"] = sfx_slider.value
	s["audio_master_muted"] = master_mute_check.button_pressed
	s["audio_music_muted"] = music_mute_check.button_pressed
	s["audio_sfx_muted"] = sfx_mute_check.button_pressed

	if event_preview_btn != null:
		s["event_preview_id"] = "new_year_lantern_festival" if event_preview_btn.selected == 1 else ""
	s["language"] = "ru" if lang_btn.selected == 2 else ("uk" if lang_btn.selected == 1 else "en")

	save_mgr.data["settings"] = s
	save_mgr.save_profile()
	settings_changed.emit()

func is_listening_for_keybind() -> bool:
	return (not listening_action.is_empty()) or (not listening_gamepad_action.is_empty())

func _begin_rebind(action: String) -> void:
	listening_action = action
	_refresh_keybind_buttons()

func _on_reset_keybindings() -> void:
	if save_mgr == null:
		return
	listening_action = ""
	var defaults := PresentationAccessibility.default_keybindings()
	PresentationAccessibility.apply_keybindings(defaults)
	save_mgr.data["settings"]["keybindings"] = defaults
	save_mgr.save_profile()
	_refresh_keybind_buttons()
	settings_changed.emit()

func _refresh_keybind_buttons() -> void:
	if save_mgr == null:
		return
	var saved_kb: Dictionary = save_mgr.data.get("settings", {}).get("keybindings", {})
	var merged := PresentationAccessibility.merge_keybindings(saved_kb)
	for act in keybind_buttons.keys():
		var btn: Button = keybind_buttons[act]
		if act == listening_action:
			btn.text = "Press key..."
		else:
			btn.text = PresentationAccessibility.keycode_label(int(merged.get(act, 0)))


func _begin_gamepad_rebind(action: String) -> void:
	listening_action = ""
	listening_gamepad_action = action
	_refresh_keybind_buttons()
	_refresh_gamepad_buttons()

func _on_reset_gamepad_bindings() -> void:
	if save_mgr == null:
		return
	listening_gamepad_action = ""
	var defaults := PresentationGamepadInput.default_gamepad_bindings()
	PresentationGamepadInput.apply_gamepad_bindings(defaults)
	save_mgr.data["settings"]["gamepad_bindings"] = defaults
	save_mgr.save_profile()
	_refresh_gamepad_buttons()
	settings_changed.emit()

func _refresh_gamepad_buttons() -> void:
	if save_mgr == null:
		return
	var s: Dictionary = save_mgr.data.get("settings", {})
	var saved_gp: Dictionary = s.get("gamepad_bindings", {})
	var merged := PresentationGamepadInput.merge_gamepad_bindings(saved_gp)
	var lay := PresentationGamepadInput.normalize_layout(str(s.get("gamepad_layout", "auto")))
	var disp_lay := "xbox" if lay == "auto" else lay
	for act in gamepad_buttons.keys():
		var btn: Button = gamepad_buttons[act]
		if act == listening_gamepad_action:
			btn.text = "Press btn..."
		else:
			btn.text = PresentationGamepadInput.button_label(int(merged.get(act, 0)), disp_lay)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not listening_gamepad_action.is_empty():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			listening_gamepad_action = ""
			_refresh_gamepad_buttons()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadButton and event.pressed:
			var saved_gp: Dictionary = save_mgr.data.get("settings", {}).get("gamepad_bindings", {})
			var updated_gp := PresentationGamepadInput.rebind_action(saved_gp, listening_gamepad_action, event.button_index)
			save_mgr.data["settings"]["gamepad_bindings"] = updated_gp
			save_mgr.save_profile()
			listening_gamepad_action = ""
			_refresh_gamepad_buttons()
			settings_changed.emit()
			get_viewport().set_input_as_handled()
			return
	if listening_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			listening_action = ""
			_refresh_keybind_buttons()
			get_viewport().set_input_as_handled()
			return
		var saved_kb: Dictionary = save_mgr.data.get("settings", {}).get("keybindings", {})
		var updated := PresentationAccessibility.rebind_action(saved_kb, listening_action, event.keycode)
		save_mgr.data["settings"]["keybindings"] = updated
		save_mgr.save_profile()
		listening_action = ""
		_refresh_keybind_buttons()
		settings_changed.emit()
		get_viewport().set_input_as_handled()

func _on_export_save_pressed() -> void:
	if export_dialog != null:
		export_dialog.popup_centered_ratio(0.6)

func _on_export_file_selected(path: String) -> void:
	var res := SimSaveTransfer.export_profile(save_mgr, path)
	if save_status_lbl != null:
		if bool(res.get("ok", false)):
			save_status_lbl.text = "Exported save to %s" % path.get_file()
		else:
			save_status_lbl.text = "Export failed: %s" % str(res.get("reason", "error"))

func _on_import_save_pressed() -> void:
	if import_dialog != null:
		import_dialog.popup_centered_ratio(0.6)

func _on_import_file_selected(path: String) -> void:
	var check := SimSaveTransfer.inspect_import_file(save_mgr, path)
	if not bool(check.get("ok", false)):
		if save_status_lbl != null:
			save_status_lbl.text = "Invalid save (%s). Profile untouched." % str(check.get("reason", "error"))
		return
	_pending_import_path = path
	var sm: Dictionary = check.get("summary", {})
	if import_confirm_dialog != null:
		import_confirm_dialog.dialog_text = "Import Level %d profile (%d Fishcoin, %d Golden Bones)?\nYour current save will be backed up first." % [
			int(sm.get("level", 1)), int(sm.get("fishcoin", 0)), int(sm.get("golden_bones", 0))
		]
		import_confirm_dialog.popup_centered()

func _on_import_confirmed() -> void:
	if _pending_import_path.is_empty():
		return
	var res := SimSaveTransfer.commit_import_file(save_mgr, _pending_import_path, true)
	_pending_import_path = ""
	if bool(res.get("ok", false)):
		_load_current_settings()
		settings_changed.emit()
		if save_status_lbl != null:
			save_status_lbl.text = "Save imported successfully!"
	elif save_status_lbl != null:
		save_status_lbl.text = "Import failed: %s" % str(res.get("reason", "error"))
