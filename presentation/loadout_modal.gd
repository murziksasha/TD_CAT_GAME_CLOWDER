class_name LoadoutModal
extends PanelContainer

const SimConstants = preload("res://sim/constants.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

signal start_match(map_id: String, mode: int, hero_id: String, tricks: Array[String], modifier_id: String)
signal back_pressed

const HEROES := [
	{"id": "mittens", "name": "Mittens", "role": "Alley Scout • Speed & Crit"},
	{"id": "duchess", "name": "Duchess", "role": "Satin Diva • Range & Charm"},
	{"id": "baron", "name": "Baron Salt", "role": "Harbor Captain • Heavy Bite"},
	{"id": "pebble", "name": "Sister Pebble", "role": "Cloister • Ward & Bless"},
	{"id": "clover", "name": "Captain Clover", "role": "Lantern Scout • Acid & Tonic"}
]

var save_mgr: SimSaveManager
var cat_sprites: Dictionary = {}
var localization: ClowderLocalization
var tricks_catalog: Dictionary = {}
var map_id: String = "sunny_gutter"
var mode: int = SimConstants.GameMode.SUNNY
var modifier_id: String = ""
var selected_hero_id: String = "mittens"
var selected_tricks: Array[String] = []

var header_lbl: Label
var modifier_lbl: Label
var hero_buttons: Dictionary = {}
var trick_buttons: Array[Button] = []
var trick_button_ids: Array[String] = []
var tricks_grid: GridContainer
var tricks_note_lbl: Label
var insights_lbl: Label
var insights_btn: Button
var strikethrough_overlay_tricks: ColorRect
var strikethrough_overlay_insights: ColorRect

func setup(p_save_mgr: SimSaveManager, p_cat_sprites: Dictionary, p_localization: ClowderLocalization = null) -> void:
	save_mgr = p_save_mgr
	cat_sprites = p_cat_sprites
	localization = p_localization
	_load_tricks_catalog()
	_build_ui()

func _load_tricks_catalog() -> void:
	if FileAccess.file_exists("res://content/tricks.json"):
		var f := FileAccess.open("res://content/tricks.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				tricks_catalog = parsed.get("tricks", {})

func open_for(p_map_id: String, p_mode: int, p_modifier: String = "") -> void:
	map_id = p_map_id
	mode = p_mode
	modifier_id = p_modifier
	visible = true
	refresh()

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
	custom_minimum_size = Vector2(780, 540)
	offset_left = 250.0
	offset_top = 90.0
	offset_right = 1030.0
	offset_bottom = 630.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	header_lbl = Label.new()
	header_lbl.text = "Loadout"
	header_lbl.add_theme_font_size_override("font_size", 20)
	header_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(header_lbl)

	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.pressed.connect(func():
		visible = false
		back_pressed.emit()
	)
	top.add_child(back_btn)

	modifier_lbl = Label.new()
	modifier_lbl.add_theme_font_size_override("font_size", 14)
	modifier_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.40))
	modifier_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(modifier_lbl)

	vbox.add_child(HSeparator.new())

	var hero_heading := Label.new()
	hero_heading.text = "Hero Commander"
	hero_heading.add_theme_font_size_override("font_size", 15)
	vbox.add_child(hero_heading)

	var hero_hbox := HBoxContainer.new()
	hero_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(hero_hbox)

	for h in HEROES:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(165, 92)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hv := VBoxContainer.new()
		hv.set_anchors_preset(Control.PRESET_FULL_RECT)
		hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hv.alignment = BoxContainer.ALIGNMENT_CENTER
		btn.add_child(hv)

		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(44, 44)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture = _get_icon(cat_sprites.get(h["id"]))
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hv.add_child(pic)

		var nl := Label.new()
		nl.text = h["name"]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 13)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hv.add_child(nl)

		var rl := Label.new()
		rl.text = h["role"]
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.add_theme_font_size_override("font_size", 10)
		rl.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hv.add_child(rl)

		btn.pressed.connect(func():
			selected_hero_id = h["id"]
			refresh()
		)
		hero_hbox.add_child(btn)
		hero_buttons[h["id"]] = btn

	vbox.add_child(HSeparator.new())

	# All 8 Tricks gated by ownership & level
	var tricks_panel := Control.new()
	tricks_panel.custom_minimum_size = Vector2(0, 125)
	vbox.add_child(tricks_panel)

	var tv := VBoxContainer.new()
	tv.set_anchors_preset(Control.PRESET_FULL_RECT)
	tv.add_theme_constant_override("separation", 6)
	tricks_panel.add_child(tv)

	var tricks_heading := Label.new()
	tricks_heading.text = "Tricks (All 8 from Shop — Gated by Ownership & Level)"
	tricks_heading.add_theme_font_size_override("font_size", 15)
	tv.add_child(tricks_heading)

	tricks_grid = GridContainer.new()
	tricks_grid.columns = 4
	tricks_grid.add_theme_constant_override("h_separation", 8)
	tricks_grid.add_theme_constant_override("v_separation", 6)
	tv.add_child(tricks_grid)

	var t_keys := tricks_catalog.keys()
	t_keys.sort()
	for tid in t_keys:
		var t_def: Dictionary = tricks_catalog[tid]
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(160, 34)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.text = str(t_def.get("name", tid))
		tb.pressed.connect(func(): _toggle_trick(tid))
		tricks_grid.add_child(tb)
		trick_buttons.append(tb)
		trick_button_ids.append(tid)

	tricks_note_lbl = Label.new()
	tricks_note_lbl.add_theme_font_size_override("font_size", 12)
	tricks_note_lbl.add_theme_color_override("font_color", Color(0.85, 0.80, 0.70))
	tv.add_child(tricks_note_lbl)

	strikethrough_overlay_tricks = ColorRect.new()
	strikethrough_overlay_tricks.color = Color(0.85, 0.22, 0.18, 0.30)
	strikethrough_overlay_tricks.set_anchors_preset(Control.PRESET_FULL_RECT)
	strikethrough_overlay_tricks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strikethrough_overlay_tricks.visible = false
	tricks_panel.add_child(strikethrough_overlay_tricks)

	# Insights summary
	var ins_panel := Control.new()
	ins_panel.custom_minimum_size = Vector2(0, 42)
	vbox.add_child(ins_panel)

	var ih := HBoxContainer.new()
	ih.set_anchors_preset(Control.PRESET_FULL_RECT)
	ins_panel.add_child(ih)

	insights_lbl = Label.new()
	insights_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ih.add_child(insights_lbl)
	insights_btn = Button.new()
	insights_btn.text = "Insights"
	insights_btn.custom_minimum_size = Vector2(110, 32)
	ih.add_child(insights_btn)

	strikethrough_overlay_insights = ColorRect.new()
	strikethrough_overlay_insights.color = Color(0.85, 0.22, 0.18, 0.30)
	strikethrough_overlay_insights.set_anchors_preset(Control.PRESET_FULL_RECT)
	strikethrough_overlay_insights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strikethrough_overlay_insights.visible = false
	ins_panel.add_child(strikethrough_overlay_insights)

	# Start Match button
	var start_btn := Button.new()
	start_btn.text = "Start Match"
	start_btn.custom_minimum_size = Vector2(0, 44)
	start_btn.add_theme_color_override("font_color", Color(0.45, 0.98, 0.52))
	start_btn.pressed.connect(func():
		visible = false
		var out_tricks: Array[String] = []
		if mode != SimConstants.GameMode.BARE_PAW:
			for tid in selected_tricks:
				out_tricks.append(tid)
		start_match.emit(map_id, mode, selected_hero_id, out_tricks, modifier_id)
	)
	vbox.add_child(start_btn)

func _max_trick_slots() -> int:
	if save_mgr == null:
		return 3
	return maxi(1, int(save_mgr.data.get("trick_slots", 0))) if int(save_mgr.data.get("trick_slots", 0)) > 0 else 2

func _toggle_trick(tid: String) -> void:
	if mode == SimConstants.GameMode.BARE_PAW:
		return
	if selected_tricks.has(tid):
		selected_tricks.erase(tid)
	else:
		var cap := _max_trick_slots()
		if selected_tricks.size() >= cap:
			selected_tricks.pop_front()
		selected_tricks.append(tid)
	refresh()

func refresh() -> void:
	var mode_names := {
		SimConstants.GameMode.SUNNY: "Sunny",
		SimConstants.GameMode.SPRINT: "Sprint (18R)",
		SimConstants.GameMode.ALLEY: "Alley",
		SimConstants.GameMode.NIGHT: "Night",
		SimConstants.GameMode.LAST_WHISKER: "Last Whisker",
		SimConstants.GameMode.BARE_PAW: "Bare Paw"
	}
	header_lbl.text = "Loadout — %s (%s)" % [map_id.replace("_", " ").capitalize(), mode_names.get(mode, "Alley")]
	modifier_lbl.text = ("Active Modifier: " + modifier_id.replace("_", " ").capitalize()) if not modifier_id.is_empty() else ""

	var unlocked_heroes: Array = save_mgr.data.get("unlocked_heroes", ["mittens"]) if save_mgr != null else ["mittens"]
	for hid in hero_buttons.keys():
		var btn: Button = hero_buttons[hid]
		var unlocked: bool = unlocked_heroes.has(hid) or hid == "mittens"
		btn.disabled = not unlocked
		btn.modulate = Color(1.0, 0.94, 0.65) if hid == selected_hero_id else (Color.WHITE if unlocked else Color(0.55, 0.55, 0.55))

	var is_bare_paw := (mode == SimConstants.GameMode.BARE_PAW)
	strikethrough_overlay_tricks.visible = is_bare_paw
	strikethrough_overlay_insights.visible = is_bare_paw
	if insights_btn != null:
		insights_btn.disabled = is_bare_paw

	var acc_lvl := int(save_mgr.data.get("account", {}).get("level", 1)) if save_mgr != null else 1
	var owned_count := 0
	for idx in range(trick_buttons.size()):
		var tid: String = trick_button_ids[idx]
		var tb: Button = trick_buttons[idx]
		var t_def: Dictionary = tricks_catalog.get(tid, {})
		var t_name := str(t_def.get("name", tid))
		var min_lvl := int(t_def.get("min_level", 1))
		var owned := save_mgr.is_item_owned(tid) if save_mgr != null else false
		var level_ok := acc_lvl >= min_lvl
		if owned:
			owned_count += 1
		var usable := (not is_bare_paw) and owned and level_ok
		tb.disabled = not usable
		if selected_tricks.has(tid) and not usable:
			selected_tricks.erase(tid)
		if selected_tricks.has(tid):
			tb.text = "✓ " + t_name
			tb.modulate = Color(0.55, 0.98, 0.62)
		elif not owned:
			tb.text = t_name + " (Shop)"
			tb.modulate = Color(0.62, 0.62, 0.62)
		elif not level_ok:
			tb.text = "%s (Lv%d)" % [t_name, min_lvl]
			tb.modulate = Color(0.75, 0.62, 0.55)
		else:
			tb.text = t_name
			tb.modulate = Color.WHITE

	if is_bare_paw:
		tricks_note_lbl.text = "Bare Paw disables all Tricks, Insights, Continues, and Selling."
	else:
		tricks_note_lbl.text = "Equipped: %d / %d slots  |  Owned Tricks: %d / %d" % [
			selected_tricks.size(), _max_trick_slots(), owned_count, trick_buttons.size()
		]

	var ins_count := (save_mgr.data.get("account", {}).get("insight_purchases", []) as Array).size() if save_mgr != null else 0
	insights_lbl.text = "Insights: Disabled in Bare Paw" if is_bare_paw else ("Active Insights: %d perk(s)" % ins_count)
