# Clowder: Alley Siege - Story Campaign Archive & Replay Modal
class_name StoryModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimStoryCampaign = preload("res://sim/story_campaign.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

signal scene_selected(scene_dict: Dictionary)
signal closed

var save_mgr: SimSaveManager
var story_mgr: SimStoryCampaign
var localization: ClowderLocalization
var list_vbox: VBoxContainer
var progress_lbl: Label

func setup(p_save_mgr: SimSaveManager, p_story_mgr: SimStoryCampaign, p_localization: ClowderLocalization = null) -> void:
	save_mgr = p_save_mgr
	story_mgr = p_story_mgr
	localization = p_localization
	_build_ui()
	refresh()

func _tx(key: String, fallback: String) -> String:
	if localization != null and not key.is_empty():
		return localization.text(key, fallback)
	return fallback

func _build_ui() -> void:
	custom_minimum_size = Vector2(780, 560)
	offset_left = 250.0
	offset_top = 80.0
	offset_right = 1030.0
	offset_bottom = 640.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)

	var title := Label.new()
	title.text = _tx("story.modal_title", "Story Campaign — Defense of the Alley")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)

	progress_lbl = Label.new()
	progress_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 0.68))
	header.add_child(progress_lbl)

	var close_btn := Button.new()
	close_btn.text = _tx("ui.close", "Close")
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(list_vbox)

func refresh() -> void:
	if list_vbox == null or story_mgr == null:
		return
	for c in list_vbox.get_children():
		c.queue_free()

	var summary := story_mgr.get_completion_summary(save_mgr)
	progress_lbl.text = _tx("story.progress_fmt", "Chapters: {ch}/{ch_tot}  |  Scenes: {sc}/{sc_tot}").replace("{ch}", str(summary["completed_chapters"])).replace("{ch_tot}", str(summary["total_chapters"])).replace("{sc}", str(summary["seen"])).replace("{sc_tot}", str(summary["total_scenes"]))

	for ch in story_mgr.get_chapters():
		if not (ch is Dictionary):
			continue
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", WoodTheme.card_style(story_mgr.is_chapter_completed(str(ch.get("id", "")), save_mgr)))
		list_vbox.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var top := HBoxContainer.new()
		cv.add_child(top)

		var ch_title := Label.new()
		ch_title.text = _tx(str(ch.get("title_key", "")), str(ch.get("title_fallback", "Chapter")))
		ch_title.add_theme_font_size_override("font_size", 17)
		ch_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
		ch_title.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(ch_title)

		var done := story_mgr.is_chapter_completed(str(ch.get("id", "")), save_mgr)
		var status_lbl := Label.new()
		status_lbl.text = _tx("story.completed", "Completed") if done else _tx("story.in_progress", "In Progress")
		status_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if done else Color(0.85, 0.78, 0.65))
		top.add_child(status_lbl)

		var sub := Label.new()
		sub.text = _tx(str(ch.get("subtitle_key", "")), str(ch.get("subtitle_fallback", "")))
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", Color(0.85, 0.80, 0.72))
		cv.add_child(sub)

		var u_cat := str(ch.get("unlock_cat", ""))
		var u_hero := str(ch.get("unlock_hero", ""))
		if not u_cat.is_empty() or not u_hero.is_empty():
			var rew := Label.new()
			var target_name := u_cat.capitalize() if not u_cat.is_empty() else u_hero.capitalize()
			rew.text = _tx("story.unlock_reward", "Campaign Unlock: {name}").replace("{name}", target_name)
			rew.add_theme_font_size_override("font_size", 12)
			rew.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
			cv.add_child(rew)

		var scenes_row := HBoxContainer.new()
		scenes_row.add_theme_constant_override("separation", 8)
		cv.add_child(scenes_row)

		for sc in ch.get("scenes", []):
			if not (sc is Dictionary):
				continue
			var sid := str(sc.get("id", ""))
			var seen := story_mgr.is_scene_seen(sid, save_mgr)
			var btn := Button.new()
			var label_txt := _tx(str(sc.get("title_key", "")), str(sc.get("title_fallback", sid)))
			btn.text = ("[OK] " if seen else "") + label_txt
			var sc_copy: Dictionary = sc.duplicate(true)
			btn.pressed.connect(func():
				visible = false
				scene_selected.emit(sc_copy)
			)
			scenes_row.add_child(btn)
