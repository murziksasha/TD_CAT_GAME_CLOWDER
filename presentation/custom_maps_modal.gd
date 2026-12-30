# Clowder: Alley Siege - Custom Maps Browser & Share Code Importer
class_name CustomMapsModal
extends PanelContainer

const SimCustomMapIO = preload("res://sim/custom_map_io.gd")
const SimLeaderboardManager = preload("res://sim/leaderboard_manager.gd")

signal closed
signal play_custom_map(map_dict: Dictionary)

var map_io: SimCustomMapIO = SimCustomMapIO.new()
var lead_mgr: SimLeaderboardManager = null
var list_vbox: VBoxContainer = null
var code_edit: LineEdit = null
var status_lbl: Label = null

func setup(p_lead_mgr: SimLeaderboardManager) -> void:
	lead_mgr = p_lead_mgr
	_build_ui()
	refresh()

func _build_ui() -> void:
	custom_minimum_size = Vector2(680, 480)
	offset_left = 300.0
	offset_top = 110.0
	offset_right = 980.0
	offset_bottom = 590.0

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	add_child(root_vbox)

	var hdr := HBoxContainer.new()
	root_vbox.add_child(hdr)
	var title := Label.new()
	title.text = "Custom Maps Browser"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# Import share code bar
	var imp_row := HBoxContainer.new()
	imp_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(imp_row)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "Paste CLOWDERMAP1:... share code here"
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_row.add_child(code_edit)
	var imp_btn := Button.new()
	imp_btn.text = "Import Code"
	imp_btn.pressed.connect(_on_import_code)
	imp_row.add_child(imp_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)

	status_lbl = Label.new()
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Color(0.7, 0.95, 0.75))
	root_vbox.add_child(status_lbl)

func refresh() -> void:
	for ch in list_vbox.get_children():
		ch.queue_free()
	var maps := map_io.list_custom_maps()
	if maps.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No custom maps imported yet. Build one in Map Editor or paste a share code above!"
		list_vbox.add_child(empty_lbl)
		return
	for m in maps:
		var mid := str(m.get("id", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var best_str := ""
		if lead_mgr != null:
			var top := lead_mgr.get_top_100("custom_" + mid)
			if not top.is_empty():
				best_str = " · Best: %d" % int(top[0].get("score", 0))
		var lbl := Label.new()
		lbl.text = "%s (%s) — %.0fpx%s" % [str(m.get("name", mid)), str(m.get("band", "B")), float(m.get("_path_length", 0.0)), best_str]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var play_btn := Button.new()
		play_btn.text = "Play"
		play_btn.pressed.connect(func():
			visible = false
			play_custom_map.emit(m)
		)
		row.add_child(play_btn)

		var copy_btn := Button.new()
		copy_btn.text = "Copy Code"
		copy_btn.pressed.connect(func():
			var res := SimCustomMapIO.export_to_share_code(m)
			if bool(res.get("ok", false)):
				DisplayServer.clipboard_set(str(res["code"]))
				status_lbl.text = "Copied share code for %s!" % str(m.get("name", mid))
		)
		row.add_child(copy_btn)

		var del_btn := Button.new()
		del_btn.text = "Delete"
		del_btn.pressed.connect(func():
			map_io.delete_custom_map(mid)
			refresh()
		)
		row.add_child(del_btn)
		list_vbox.add_child(row)

func _on_import_code() -> void:
	var txt := code_edit.text.strip_edges()
	var res := SimCustomMapIO.import_from_share_code(txt)
	if not bool(res.get("ok", false)):
		status_lbl.text = "Import rejected: %s" % str(res.get("reason", "INVALID"))
		return
	var saved := map_io.save_custom_map(res["map"])
	if bool(saved.get("ok", false)):
		code_edit.text = ""
		status_lbl.text = "Imported custom map '%s'!" % str(res["map"].get("name", ""))
		refresh()
	else:
		status_lbl.text = "Save failed: %s" % str(saved.get("reason", "ERROR"))
