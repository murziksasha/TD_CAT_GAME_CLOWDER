# Clowder: Alley Siege - Lifetime Stats & Bar Charts Modal
class_name StatsModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimStatsTracker = preload("res://sim/stats_tracker.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

signal closed

class BarChartControl extends Control:
	var title: String = ""
	var items: Array[Dictionary] = []
	var bar_color: Color = Color(0.95, 0.72, 0.28)

	func set_data(p_title: String, p_items: Array[Dictionary], p_color: Color) -> void:
		title = p_title
		items = p_items
		bar_color = p_color
		custom_minimum_size = Vector2(320, maxf(90.0, 34.0 + float(maxi(1, items.size())) * 24.0))
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.11, 0.09, 0.85), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.42, 0.28, 0.7), false, 1.5)
		draw_string(font, Vector2(10, 20), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.88, 0.48))
		if items.is_empty():
			draw_string(font, Vector2(10, 48), "No data yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.72, 0.68, 0.62))
			return
		var max_val := 1
		for it in items:
			max_val = maxi(max_val, int(it.get("value", 0)))
		var y := 32.0
		var label_w := 108.0
		var bar_max_w := maxf(60.0, size.x - label_w - 76.0)
		for it in items:
			var lbl := str(it.get("label", it.get("key", ""))).capitalize()
			var val := int(it.get("value", 0))
			var ratio := clampf(float(val) / float(max_val), 0.02, 1.0)
			draw_string(font, Vector2(10, y + 13), lbl.left(14), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.88, 0.82))
			var bw := bar_max_w * ratio
			draw_rect(Rect2(Vector2(label_w, y + 2), Vector2(bar_max_w, 14)), Color(0.22, 0.18, 0.14, 0.9), true)
			draw_rect(Rect2(Vector2(label_w, y + 2), Vector2(bw, 14)), bar_color, true)
			draw_string(font, Vector2(label_w + bar_max_w + 8, y + 13), str(val), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.94, 0.84))
			y += 24.0

var save_mgr: SimSaveManager
var localization: ClowderLocalization
var kpi_lbl: Label
var chart_wins: BarChartControl
var chart_cats: BarChartControl
var chart_mice: BarChartControl

func setup(p_save_mgr: SimSaveManager, p_localization: ClowderLocalization = null) -> void:
	save_mgr = p_save_mgr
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
	title.text = _tx("stats.title", "Lifetime Stats & Records")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = _tx("ui.close", "Close")
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	kpi_lbl = Label.new()
	kpi_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kpi_lbl.add_theme_font_size_override("font_size", 15)
	kpi_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80))
	root.add_child(kpi_lbl)

	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(scroll)

	var charts_box := VBoxContainer.new()
	charts_box.size_flags_horizontal = SIZE_EXPAND_FILL
	charts_box.add_theme_constant_override("separation", 10)
	scroll.add_child(charts_box)

	chart_wins = BarChartControl.new()
	charts_box.add_child(chart_wins)

	chart_cats = BarChartControl.new()
	charts_box.add_child(chart_cats)

	chart_mice = BarChartControl.new()
	charts_box.add_child(chart_mice)

func refresh() -> void:
	if save_mgr == null or kpi_lbl == null:
		return
	var st: Dictionary = save_mgr.data.get("lifetime_stats", SimStatsTracker.default_stats())
	var fav := SimStatsTracker.get_favorite_cat(save_mgr)
	var matches := int(st.get("matches_played", 0))
	var wins := int(st.get("total_wins", 0))
	var endless := int(st.get("best_endless_round", 0))
	var kibble := int(st.get("total_kibble_earned", 0))
	var streak_cur := int(st.get("play_streak_current", 0))
	var streak_best := int(st.get("play_streak_best", 0))

	kpi_lbl.text = "Matches: %d   |   Wins: %d   |   Favorite Cat: %s
Best Endless Round: %d   |   Total Kibble Earned: %d   |   Play Streak: %d (Best: %d)" % [
		matches, wins, fav.capitalize(), endless, kibble, streak_cur, streak_best
	]

	var win_items: Array[Dictionary] = []
	var wbd: Dictionary = st.get("wins_by_difficulty", {})
	for k in ["sunny", "sprint", "alley", "night", "last_whisker", "bare_paw"]:
		win_items.append({"key": k, "label": k.replace("_", " ").capitalize(), "value": int(wbd.get(k, 0))})
	chart_wins.set_data(_tx("stats.wins_chart", "Wins by Difficulty"), win_items, Color(0.45, 0.88, 0.52))

	var cat_items := SimStatsTracker.get_top_entries(st.get("damage_by_cat", {}), 6)
	chart_cats.set_data(_tx("stats.cats_chart", "Top Damage by Cat"), cat_items, Color(0.95, 0.68, 0.28))

	var mice_items := SimStatsTracker.get_top_entries(st.get("mice_popped_by_type", {}), 6)
	chart_mice.set_data(_tx("stats.mice_chart", "Mice Popped by Type"), mice_items, Color(0.55, 0.78, 0.96))
