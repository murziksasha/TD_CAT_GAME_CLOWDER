class_name MapSelectModal
extends PanelContainer

const SimConstants = preload("res://sim/constants.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

signal map_mode_selected(map_id: String, mode: int, modifier_id: String)
signal coop_map_selected(map_id: String, mode: int, modifier_id: String)
signal story_pressed
signal closed

const MEDAL_MODES := [
	{"key": "sunny", "label": "S", "name": "Sunny", "col": Color(0.95, 0.78, 0.30)},
	{"key": "sprint", "label": "SP", "name": "Sprint", "col": Color(0.42, 0.92, 0.62)},
	{"key": "alley", "label": "A", "name": "Alley", "col": Color(0.86, 0.58, 0.28)},
	{"key": "night", "label": "N", "name": "Night", "col": Color(0.45, 0.72, 0.88)},
	{"key": "last_whisker", "label": "LW", "name": "Last Whisker", "col": Color(0.92, 0.38, 0.32)},
	{"key": "bare_paw", "label": "BP", "name": "Bare Paw", "col": Color(0.96, 0.92, 0.75)}
]

const MODIFIER_COLORS := {
	"alternate_warrens": Color(0.62, 0.78, 0.45),
	"full_nets": Color(0.95, 0.62, 0.28),
	"short_leash": Color(0.72, 0.55, 0.86)
}

var save_mgr: SimSaveManager
var localization: ClowderLocalization
var selected_mode: int = SimConstants.GameMode.SUNNY
var selected_modifier: String = ""
var selected_chapter: String = ""
var mode_buttons: Dictionary = {}
var modifier_buttons: Dictionary = {}
var chapter_buttons: Dictionary = {}
var modifier_catalog: Dictionary = {}
var cards_grid: GridContainer
var chapter_hbox: HBoxContainer
var title_lbl: Label

func setup(p_save_mgr: SimSaveManager, p_localization: ClowderLocalization = null) -> void:
	save_mgr = p_save_mgr
	localization = p_localization
	modifier_catalog = _load_modifiers()
	_build_ui()
	refresh()

func _load_modifiers() -> Dictionary:
	var file := FileAccess.open("res://content/modifiers.json", FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}

func _tx(key: String, fallback: String) -> String:
	if localization != null:
		return localization.text(key, fallback)
	return fallback

func _band_rank(band: String) -> int:
	match band:
		"B": return 0
		"B+": return 1
		"I": return 2
		"A": return 3
		"E": return 4
		_: return 9

func _maps_from_disk() -> Array:
	var maps: Array = []
	var dir := DirAccess.open("res://content/maps")
	if dir == null:
		return maps
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/maps/%s" % file_name))
			if parsed is Dictionary:
				var map_id := str(parsed.get("id", file_name.trim_suffix(".json")))
				var band := str(parsed.get("band", "B"))
				var ward := str(parsed.get("ward", "Alley Ward"))
				maps.append({
					"id": map_id,
					"name": _tx("map.%s" % map_id, str(parsed.get("name", map_id))),
					"band": band,
					"ward": ward,
					"sort": _band_rank(band),
				})
		file_name = dir.get_next()
	dir.list_dir_end()
	maps.sort_custom(func(a, b):
		if int(a["sort"]) == int(b["sort"]):
			return str(a["id"]) < str(b["id"])
		return int(a["sort"]) < int(b["sort"])
	)
	return maps

static func group_maps_into_chapters(maps: Array) -> Dictionary:
	var chapters: Dictionary = {}
	var order: Array[String] = []
	for m in maps:
		var ward := str(m.get("ward", "Alley Ward"))
		if not chapters.has(ward):
			chapters[ward] = []
			order.append(ward)
		(chapters[ward] as Array).append(m)
	# Mark last map of each chapter as the chapter's Boss Map
	var boss_map_ids: Dictionary = {}
	for w in order:
		var list: Array = chapters[w]
		if not list.is_empty():
			boss_map_ids[str(list[list.size() - 1]["id"])] = true
	return {"order": order, "chapters": chapters, "boss_maps": boss_map_ids}

func _build_ui() -> void:
	custom_minimum_size = Vector2(980, 600)
	offset_left = 150.0
	offset_top = 60.0
	offset_right = 1130.0
	offset_bottom = 660.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	title_lbl = Label.new()
	title_lbl.text = "Select Alley & Mode"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var story_btn := Button.new()
	story_btn.text = _tx("story.btn", "Story")
	story_btn.pressed.connect(func():
		visible = false
		story_pressed.emit()
	)
	header.add_child(story_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	var mode_hbox := HBoxContainer.new()
	mode_hbox.add_theme_constant_override("separation", 5)
	root_vbox.add_child(mode_hbox)

	var mode_lbl := Label.new()
	mode_lbl.text = "Mode:"
	mode_lbl.add_theme_font_size_override("font_size", 14)
	mode_hbox.add_child(mode_lbl)

	var modes := [
		{"id": SimConstants.GameMode.SUNNY, "name": "Sunny"},
		{"id": SimConstants.GameMode.SPRINT, "name": "Sprint"},
		{"id": SimConstants.GameMode.ALLEY, "name": "Alley"},
		{"id": SimConstants.GameMode.NIGHT, "name": "Night"},
		{"id": SimConstants.GameMode.LAST_WHISKER, "name": "Last Whisker"},
		{"id": SimConstants.GameMode.BARE_PAW, "name": "Bare Paw"},
		{"id": 5, "name": "Testing Lab"},
		{"id": 6, "name": "Alley Crawl"}
	]
	for m in modes:
		var mb := Button.new()
		mb.text = m["name"]
		mb.custom_minimum_size = Vector2(82, 30)
		mb.pressed.connect(func():
			selected_mode = int(m["id"])
			_refresh_mode_buttons()
			refresh()
		)
		mode_hbox.add_child(mb)
		mode_buttons[int(m["id"])] = mb

	var modifier_hbox := HBoxContainer.new()
	modifier_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(modifier_hbox)
	var modifier_lbl := Label.new()
	modifier_lbl.text = "Modifier:"
	modifier_lbl.add_theme_font_size_override("font_size", 14)
	modifier_hbox.add_child(modifier_lbl)
	var off_btn := Button.new()
	off_btn.custom_minimum_size = Vector2(68, 30)
	off_btn.pressed.connect(func():
		selected_modifier = ""
		_refresh_modifier_buttons()
	)
	modifier_hbox.add_child(off_btn)
	modifier_buttons[""] = off_btn
	for modifier_id in modifier_catalog.keys():
		var mb_mod := Button.new()
		mb_mod.custom_minimum_size = Vector2(115, 30)
		mb_mod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb_mod.set_meta("modifier_id", str(modifier_id))
		mb_mod.pressed.connect(_on_modifier_pressed.bind(mb_mod))
		modifier_hbox.add_child(mb_mod)
		modifier_buttons[str(modifier_id)] = mb_mod
	_refresh_modifier_buttons()

	# Chapter filter bar (grouped by ward)
	chapter_hbox = HBoxContainer.new()
	chapter_hbox.add_theme_constant_override("separation", 5)
	root_vbox.add_child(chapter_hbox)

	root_vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	cards_grid = GridContainer.new()
	cards_grid.columns = 4
	cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_grid.add_theme_constant_override("h_separation", 10)
	cards_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(cards_grid)

	_refresh_mode_buttons()

func _refresh_mode_buttons() -> void:
	for mid in mode_buttons.keys():
		var b: Button = mode_buttons[mid]
		var active: bool = (int(mid) == selected_mode)
		b.add_theme_stylebox_override("normal", WoodTheme.button_style(
			Color(1.0, 0.88, 0.42) if active else Color(0.75, 0.56, 0.25),
			Color(0.56, 0.34, 0.14) if active else Color(0.28, 0.16, 0.08)
		))
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48) if active else Color(0.88, 0.82, 0.72))

func _on_modifier_pressed(button: Button) -> void:
	selected_modifier = str(button.get_meta("modifier_id", ""))
	_refresh_modifier_buttons()

func _on_play_pressed(map_id: String) -> void:
	visible = false
	var chosen := "" if (selected_mode == 5 or selected_mode == 6) else selected_modifier
	map_mode_selected.emit(map_id, selected_mode, chosen)

func _refresh_modifier_buttons() -> void:
	for modifier_id in modifier_buttons.keys():
		var button: Button = modifier_buttons[modifier_id]
		var active := str(modifier_id) == selected_modifier
		button.add_theme_stylebox_override("normal", WoodTheme.button_style(
			Color(1.0, 0.88, 0.42) if active else Color(0.75, 0.56, 0.25),
			Color(0.56, 0.34, 0.14) if active else Color(0.28, 0.16, 0.08)
		))
		button.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48) if active else Color(0.88, 0.82, 0.72))
		if str(modifier_id) == "":
			button.text = _tx("modifier.off", "Off")
			button.tooltip_text = ""
		else:
			var rule: Dictionary = modifier_catalog.get(modifier_id, {})
			button.text = _tx(str(rule.get("locale_key", "")), str(modifier_id))
			button.tooltip_text = _tx(str(rule.get("rule_locale_key", "")), "")

func refresh_language() -> void:
	_refresh_modifier_buttons()
	refresh()

func refresh() -> void:
	if cards_grid == null:
		return
	for child in cards_grid.get_children():
		cards_grid.remove_child(child)
		child.free()

	var all_maps := _maps_from_disk()
	var grouped := group_maps_into_chapters(all_maps)
	var ward_order: Array = grouped["order"]
	var boss_maps: Dictionary = grouped["boss_maps"]

	# Rebuild chapter filter buttons once
	if chapter_hbox != null and chapter_hbox.get_child_count() == 0:
		var ch_lbl := Label.new()
		ch_lbl.text = "Chapter:"
		ch_lbl.add_theme_font_size_override("font_size", 13)
		chapter_hbox.add_child(ch_lbl)
		var all_btn := Button.new()
		all_btn.text = "All"
		all_btn.custom_minimum_size = Vector2(54, 26)
		all_btn.pressed.connect(func():
			selected_chapter = ""
			refresh()
		)
		chapter_hbox.add_child(all_btn)
		chapter_buttons[""] = all_btn
		for i in range(ward_order.size()):
			var w := str(ward_order[i])
			var cb := Button.new()
			cb.text = "Ch.%d" % (i + 1)
			cb.tooltip_text = w
			cb.custom_minimum_size = Vector2(56, 26)
			cb.pressed.connect(func():
				selected_chapter = w
				refresh()
			)
			chapter_hbox.add_child(cb)
			chapter_buttons[w] = cb

	var medals_all: Dictionary = save_mgr.data.get("medals", {}) if save_mgr != null else {}
	var total_stars := save_mgr.get_total_stars() if save_mgr != null else 0
	if title_lbl != null:
		title_lbl.text = "Select Alley & Mode  (★ %d / %d)" % [total_stars, all_maps.size() * 3]

	for m in all_maps:
		var ward := str(m.get("ward", ""))
		if selected_chapter != "" and ward != selected_chapter:
			continue
		var map_id: String = m["id"]
		var map_medals: Dictionary = medals_all.get(map_id, {})
		var stars := save_mgr.get_map_stars(map_id) if save_mgr != null else 0
		var is_boss := bool(boss_maps.get(map_id, false))
		var playable := true
		if save_mgr != null and selected_mode != 5:
			playable = save_mgr.is_map_playable(map_id)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(215, 134)
		card.add_theme_stylebox_override("panel", WoodTheme.card_style(is_boss))
		cards_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var top_row := HBoxContainer.new()
		cv.add_child(top_row)

		var name_lbl := Label.new()
		name_lbl.text = m["name"]
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_row.add_child(name_lbl)

		var band_lbl := Label.new()
		band_lbl.text = ("%s ★BOSS" % m["band"]) if is_boss else m["band"]
		band_lbl.add_theme_font_size_override("font_size", 11)
		band_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.35) if is_boss else Color(0.95, 0.78, 0.40))
		top_row.add_child(band_lbl)

		var ward_idx := ward_order.find(ward) + 1
		var sub_row := HBoxContainer.new()
		cv.add_child(sub_row)

		var ch_tag := Label.new()
		ch_tag.text = "Ch.%d %s" % [ward_idx, ward]
		ch_tag.add_theme_font_size_override("font_size", 10)
		ch_tag.add_theme_color_override("font_color", Color(0.76, 0.72, 0.64))
		ch_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_row.add_child(ch_tag)

		var star_lbl := Label.new()
		var s_str := ""
		for si in range(3):
			s_str += "★" if si < stars else "☆"
		star_lbl.text = s_str
		star_lbl.add_theme_font_size_override("font_size", 12)
		star_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if stars > 0 else Color(0.50, 0.45, 0.38))
		sub_row.add_child(star_lbl)

		# Medal row
		var medal_row := HBoxContainer.new()
		medal_row.add_theme_constant_override("separation", 5)
		cv.add_child(medal_row)

		for md in MEDAL_MODES:
			var earned := bool(map_medals.get(md["key"], false))
			var pip := Label.new()
			pip.text = "●" if earned else "○"
			pip.add_theme_font_size_override("font_size", 13)
			pip.add_theme_color_override("font_color", md["col"] if earned else Color(0.45, 0.38, 0.32))
			pip.tooltip_text = "%s: %s" % [md["name"], "Earned" if earned else "Unearned"]
			medal_row.add_child(pip)

		for modifier_id in modifier_catalog.keys():
			var earned_mod := bool(map_medals.get(modifier_id, false))
			var mod_pip := Label.new()
			mod_pip.text = "●" if earned_mod else "○"
			mod_pip.add_theme_font_size_override("font_size", 13)
			var mod_col: Color = MODIFIER_COLORS.get(modifier_id, Color(0.86, 0.76, 0.55))
			mod_pip.add_theme_color_override("font_color", mod_col if earned_mod else Color(0.45, 0.38, 0.32))
			var rule: Dictionary = modifier_catalog.get(modifier_id, {})
			var mod_name := _tx(str(rule.get("locale_key", "")), str(modifier_id))
			mod_pip.tooltip_text = "%s: %s" % [mod_name, _tx("modifier.earned", "Earned") if earned_mod else _tx("modifier.unearned", "Unearned")]
			medal_row.add_child(mod_pip)

		var play_btn := Button.new()
		play_btn.text = "Play" if playable else "Locked"
		play_btn.disabled = not playable
		play_btn.custom_minimum_size = Vector2(0, 26)
		play_btn.pressed.connect(_on_play_pressed.bind(map_id))
		cv.add_child(play_btn)

func _get_selected_modifier() -> String:
	return selected_modifier if "selected_modifier" in self else ""
