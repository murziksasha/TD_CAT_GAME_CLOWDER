class_name MapConstructorModal
extends Control

const MenuMotion = preload("res://presentation/menu_motion.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")
const SimCustomMapIO = preload("res://sim/custom_map_io.gd")

signal closed

const BAND_TARGETS := {"B": 1200.0, "B+": 1250.0, "I": 1100.0, "A": 1000.0, "E": 900.0}
const TOOL_PATH := 0
const TOOL_WATER := 1
const TOOL_PERCH := 2
const TOOL_SMALL := 3
const TOOL_MEDIUM := 4
const TOOL_LARGE := 5

var localization = null
var points: Array[Vector2] = [
	Vector2(40, 100), Vector2(640, 100), Vector2(640, 400), Vector2(340, 400)
]
var water := Vector2(800, 200)
var water_r := 60.0
var has_water := true
var perches: Array[Vector2] = [Vector2(300, 80), Vector2(620, 250)]
var obstacles: Array = []
var band := "B"
var tool := TOOL_PATH
var official_ids: Dictionary = {}
var saved_id := ""
var saved_clean := false
var dragging := false
var drag_point := -1
var drag_perch := -1
var drag_obstacle := -1

var name_edit: LineEdit
var uk_edit: LineEdit
var lesson_edit: LineEdit
var band_btn: OptionButton
var status_lbl: Label
var length_lbl: Label
var save_btn: Button
var publish_btn: Button
var confirm: ConfirmationDialog
var canvas_origin := Vector2(300, 8)

func setup(p_localization) -> void:
	localization = p_localization
	_seed_obstacles()
	_snapshot_official_ids()
	_build_ui()
	_refresh_status()

func _seed_obstacles() -> void:
	obstacles = [
		{"tag": "small", "cost": 50, "style": "crates", "base": {"x": 1050.0, "y": 540.0, "width": 52.0, "height": 40.0}},
		{"tag": "medium", "cost": 100, "style": "baskets", "base": {"x": 920.0, "y": 80.0, "width": 68.0, "height": 52.0}},
		{"tag": "large", "cost": 150, "style": "debris", "base": {"x": 920.0, "y": 600.0, "width": 86.0, "height": 64.0}},
	]

func _snapshot_official_ids() -> void:
	official_ids.clear()
	var dir := DirAccess.open("res://content/maps")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/maps/%s" % file_name))
			if parsed is Dictionary and str(parsed.get("family", "")) != "player":
				official_ids[str(parsed.get("id", file_name.trim_suffix(".json")))] = true
		file_name = dir.get_next()
	dir.list_dir_end()

func _tx(key: String, fallback: String) -> String:
	if localization != null:
		return localization.text(key, fallback)
	return fallback

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var side := PanelContainer.new()
	side.anchor_left = 0.0
	side.anchor_top = 0.0
	side.anchor_bottom = 1.0
	side.offset_left = 8.0
	side.offset_top = 8.0
	side.offset_right = 300.0
	side.offset_bottom = -8.0
	side.add_theme_stylebox_override("panel", WoodTheme.panel_style())
	add_child(side)

	var host := Control.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(host)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 4.0
	scroll.offset_top = 4.0
	scroll.offset_right = -4.0
	scroll.offset_bottom = -214.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = true
	host.add_child(scroll)

	var footer := VBoxContainer.new()
	footer.anchor_left = 0.0
	footer.anchor_right = 1.0
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_left = 4.0
	footer.offset_right = -4.0
	footer.offset_top = -208.0
	footer.offset_bottom = -4.0
	footer.add_theme_constant_override("separation", 4)
	host.add_child(footer)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)

	var title := Label.new()
	title.text = _tx("ui.map_builder", "Build an Alley")
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	box.add_child(title)

	name_edit = _field(box, _tx("ui.map_name", "Name"))
	uk_edit = _field(box, _tx("ui.map_name_uk", "Ukrainian name"))
	lesson_edit = _field(box, _tx("ui.map_lesson", "Lesson"))
	name_edit.text_changed.connect(func(_t): _mark_dirty())
	uk_edit.text_changed.connect(func(_t): _mark_dirty())
	lesson_edit.text_changed.connect(func(_t): _mark_dirty())

	band_btn = OptionButton.new()
	for key in ["B", "B+", "I", "A", "E"]:
		band_btn.add_item(key)
	band_btn.item_selected.connect(_on_band_selected)
	box.add_child(band_btn)

	length_lbl = Label.new()
	length_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(length_lbl)

	_tool_button(box, _tx("ui.map_path", "Path"), TOOL_PATH)
	_tool_button(box, _tx("ui.map_water", "Water"), TOOL_WATER)
	_tool_button(box, _tx("ui.map_perch", "Perch"), TOOL_PERCH)
	_tool_button(box, _tx("ui.map_clutter_small", "Small clutter"), TOOL_SMALL)
	_tool_button(box, _tx("ui.map_clutter_medium", "Medium clutter"), TOOL_MEDIUM)
	_tool_button(box, _tx("ui.map_clutter_large", "Large clutter"), TOOL_LARGE)

	var undo_btn := Button.new()
	undo_btn.text = _tx("ui.map_undo", "Undo point")
	undo_btn.pressed.connect(_undo_point)
	box.add_child(undo_btn)

	var fit_btn := Button.new()
	fit_btn.text = _tx("ui.map_fit", "Fit length")
	fit_btn.pressed.connect(_fit_length)
	box.add_child(fit_btn)

	status_lbl = Label.new()
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.custom_minimum_size = Vector2(250, 48)
	status_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	footer.add_child(status_lbl)

	save_btn = Button.new()
	save_btn.text = _tx("ui.map_save", "Save")
	save_btn.pressed.connect(_save)
	footer.add_child(save_btn)

	publish_btn = Button.new()
	publish_btn.text = _tx("ui.map_publish", "Publish")
	publish_btn.pressed.connect(_ask_publish)
	footer.add_child(publish_btn)

	var back_btn := Button.new()
	back_btn.text = _tx("ui.map_back", "Back")
	back_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	footer.add_child(back_btn)

	confirm = ConfirmationDialog.new()
	confirm.confirmed.connect(_publish)
	add_child(confirm)

func _field(parent: Node, label_text: String) -> LineEdit:
	var label := Label.new()
	label.text = label_text
	parent.add_child(label)
	var edit := LineEdit.new()
	parent.add_child(edit)
	return edit

func _tool_button(parent: Node, label_text: String, which: int) -> void:
	var button := Button.new()
	button.text = label_text
	button.pressed.connect(func() -> void:
		tool = which
	)
	parent.add_child(button)

func _on_band_selected(index: int) -> void:
	band = band_btn.get_item_text(index)
	_mark_dirty()

func _mark_dirty() -> void:
	saved_clean = false
	_refresh_status()
	queue_redraw()

func _undo_point() -> void:
	if points.size() > 2:
		points.remove_at(points.size() - 1)
		_mark_dirty()

func _fit_length() -> void:
	if points.size() < 2:
		return
	var target: float = float(BAND_TARGETS[band])
	for _step in range(8):
		var length := _route_length()
		if absf(length - target) <= target * 0.02:
			break
		var last := points.size() - 1
		var prev: Vector2 = points[last - 1]
		var step := points[last] - prev
		var dir := Vector2.RIGHT if step.length() < 1.0 else step.normalized()
		var next: Vector2 = points[last] + dir * (target - length)
		next.x = clampf(next.x, 30.0, 1250.0)
		next.y = clampf(next.y, 30.0, 690.0)
		points[last] = next
	_mark_dirty()

func _route_length() -> float:
	var total := 0.0
	for i in range(points.size() - 1):
		total += points[i].distance_to(points[i + 1])
	return total

func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	var t := 0.0
	if denom > 0.0:
		t = clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _clear_of_route(point: Vector2) -> bool:
	for i in range(points.size() - 1):
		if _segment_distance(point, points[i], points[i + 1]) < 40.0:
			return false
	return true

func _clear_of_water(point: Vector2) -> bool:
	if not has_water:
		return true
	return point.distance_to(water) >= water_r + 24.0

func _clear_of_rect(point: Vector2, base: Dictionary) -> bool:
	var x := float(base["x"])
	var y := float(base["y"])
	var w := float(base["width"])
	var h := float(base["height"])
	return not (x - 24.0 <= point.x and point.x <= x + w + 24.0 and y - 24.0 <= point.y and point.y <= y + h + 24.0)

func _errors() -> PackedStringArray:
	var found := PackedStringArray()
	var slug := _slug(name_edit.text if name_edit != null else "")
	if slug == "":
		found.append("Name needs a letter.")
	elif official_ids.has(slug):
		found.append(_tx("ui.map_official", "That name belongs to an alley already in the game."))
	var lesson := lesson_edit.text.strip_edges() if lesson_edit != null else ""
	if lesson == "":
		found.append("Lesson is empty.")
	if points.size() < 2:
		found.append("Path needs at least two points.")
		return found
	var length := _route_length()
	var target: float = float(BAND_TARGETS[band])
	if absf(length - target) > target * 0.05:
		found.append("Length %.0f is outside %s (%.0f, plus or minus 5%%)." % [length, band, target])
	var costs: Array = []
	var ids := {}
	for obstacle in obstacles:
		costs.append(int(obstacle["cost"]))
		ids[str(obstacle["tag"])] = true
		var base: Dictionary = obstacle["base"]
		var pad := Vector2(float(base["x"]) + float(base["width"]) * 0.5, float(base["y"]) + float(base["height"]) * 0.5)
		if not _clear_of_route(pad) or not _clear_of_water(pad):
			found.append("%s clutter sits on the path or the water." % str(obstacle["tag"]))
	costs.sort()
	if costs != [50, 100, 150] or ids.size() != 3:
		found.append("Needs the three clutter pads.")
	var witnesses := 0
	var spots: Array[Vector2] = []
	for x in range(30, 1250, 48):
		for y in range(30, 700, 48):
			var point := Vector2(x, y)
			var clear := _clear_of_route(point) and _clear_of_water(point)
			if clear:
				for obstacle in obstacles:
					if not _clear_of_rect(point, obstacle["base"]):
						clear = false
						break
			if not clear:
				continue
			var spaced := true
			for other in spots:
				if point.distance_to(other) < 48.0:
					spaced = false
					break
			if spaced:
				spots.append(point)
				witnesses += 1
	if witnesses < 8:
		found.append("Fewer than eight clear spots for cats.")
	return found

func _refresh_status() -> void:
	if length_lbl == null:
		return
	var length := _route_length()
	var target: float = float(BAND_TARGETS[band])
	length_lbl.text = _tx("ui.map_length", "Length %d / %d") % [int(round(length)), int(target)]
	var found := _errors()
	if found.is_empty():
		status_lbl.text = "Ready to save."
		status_lbl.add_theme_color_override("font_color", Color(0.7, 0.9, 0.55))
	else:
		status_lbl.text = "\n".join(found.slice(0, 3))
		status_lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
	save_btn.disabled = not found.is_empty()
	publish_btn.disabled = not saved_clean

func _slug(raw: String) -> String:
	var out := ""
	var pending := false
	for i in raw.length():
		var ch := raw.substr(i, 1).to_lower()
		var ok := (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		if ok:
			if pending and out != "":
				out += "_"
			out += ch
			pending = false
		else:
			pending = true
	if out == "" or out[0] < "a" or out[0] > "z":
		return ""
	return out

func _view_scale() -> float:
	var area := Vector2(maxf(size.x - canvas_origin.x - 16.0, 1.0), maxf(size.y - 16.0, 1.0))
	return minf(area.x / 1280.0, area.y / 720.0)

func _map_origin() -> Vector2:
	var spare := size.y - 720.0 * _view_scale()
	return Vector2(canvas_origin.x, maxf(0.0, spare * 0.5))

func _to_screen(point: Vector2) -> Vector2:
	return _map_origin() + point * _view_scale()

func _to_map(local: Vector2) -> Vector2:
	return (local - _map_origin()) / _view_scale()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.16, 0.1))
	var sc := _view_scale()
	draw_rect(Rect2(_map_origin(), Vector2(1280, 720) * sc), Color(0.34, 0.46, 0.28))
	if points.size() >= 2:
		for i in range(points.size() - 1):
			draw_line(_to_screen(points[i]), _to_screen(points[i + 1]), Color(0.45, 0.36, 0.28), maxf(8.0, 40.0 * sc))
			draw_line(_to_screen(points[i]), _to_screen(points[i + 1]), Color(0.62, 0.52, 0.4), maxf(4.0, 18.0 * sc))
	for point in points:
		draw_circle(_to_screen(point), 7.0, Color(1.0, 0.84, 0.4))
	if has_water:
		draw_circle(_to_screen(water), water_r * sc, Color(0.25, 0.48, 0.66, 0.9))
	for perch in perches:
		draw_circle(_to_screen(perch), 8.0, Color(0.55, 0.38, 0.22))
	for obstacle in obstacles:
		var base: Dictionary = obstacle["base"]
		var top_left := _to_screen(Vector2(float(base["x"]), float(base["y"])))
		draw_rect(Rect2(top_left, Vector2(float(base["width"]), float(base["height"])) * sc), Color(0.42, 0.28, 0.16, 0.95))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var mp := _to_map(button.position)
		if mp.x < 0.0 or mp.y < 0.0 or mp.x > 1280.0 or mp.y > 720.0:
			return
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press(mp)
			else:
				dragging = false
			accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			_right(mp)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		_drag(_to_map((event as InputEventMouseMotion).position))
		accept_event()

func _nearest_point(mp: Vector2) -> int:
	var best := -1
	var best_d := 18.0
	for i in range(points.size()):
		var dist := points[i].distance_to(mp)
		if dist < best_d:
			best = i
			best_d = dist
	return best

func _press(mp: Vector2) -> void:
	dragging = true
	drag_point = -1
	drag_perch = -1
	drag_obstacle = -1
	if tool == TOOL_PATH:
		drag_point = _nearest_point(mp)
		if drag_point < 0:
			points.append(mp)
			drag_point = points.size() - 1
			_mark_dirty()
	elif tool == TOOL_WATER:
		water = mp
		has_water = true
		_mark_dirty()
	elif tool == TOOL_PERCH:
		drag_perch = _nearest_perch(mp)
		if drag_perch < 0:
			perches.append(mp)
			drag_perch = perches.size() - 1
			_mark_dirty()
	elif tool >= TOOL_SMALL:
		drag_obstacle = tool - TOOL_SMALL
		_move_obstacle(drag_obstacle, mp)
		_mark_dirty()

func _drag(mp: Vector2) -> void:
	mp.x = clampf(mp.x, 0.0, 1280.0)
	mp.y = clampf(mp.y, 0.0, 720.0)
	if drag_point >= 0 and drag_point < points.size():
		points[drag_point] = mp
	elif tool == TOOL_WATER:
		water = mp
	elif drag_perch >= 0 and drag_perch < perches.size():
		perches[drag_perch] = mp
	elif drag_obstacle >= 0:
		_move_obstacle(drag_obstacle, mp)
	_mark_dirty()

func _right(mp: Vector2) -> void:
	if tool == TOOL_PATH:
		var index := _nearest_point(mp)
		if index >= 0 and points.size() > 2:
			points.remove_at(index)
			_mark_dirty()
	elif tool == TOOL_PERCH:
		var index := _nearest_perch(mp)
		if index >= 0:
			perches.remove_at(index)
			_mark_dirty()
	elif tool == TOOL_WATER:
		has_water = false
		_mark_dirty()

func _nearest_perch(mp: Vector2) -> int:
	var best := -1
	var best_d := 20.0
	for i in range(perches.size()):
		var dist := perches[i].distance_to(mp)
		if dist < best_d:
			best = i
			best_d = dist
	return best

func _move_obstacle(index: int, mp: Vector2) -> void:
	if index < 0 or index >= obstacles.size():
		return
	var base: Dictionary = obstacles[index]["base"]
	base["x"] = clampf(mp.x - float(base["width"]) * 0.5, 0.0, 1280.0)
	base["y"] = clampf(mp.y - float(base["height"]) * 0.5, 0.0, 720.0)

func _payload() -> Dictionary:
	var id := _slug(name_edit.text)
	var pts: Array = []
	for point in points:
		pts.append({"x": snappedf(point.x, 0.01), "y": snappedf(point.y, 0.01)})
	var obs_out: Array = []
	for obstacle in obstacles:
		var base: Dictionary = obstacle["base"]
		obs_out.append({
			"id": "%s_%s" % [id, obstacle["tag"]],
			"base": {
				"x": snappedf(float(base["x"]), 0.01),
				"y": snappedf(float(base["y"]), 0.01),
				"width": float(base["width"]),
				"height": float(base["height"]),
			},
			"style": obstacle["style"],
			"cost": int(obstacle["cost"]),
		})
	var perch_out: Array = []
	for perch in perches:
		perch_out.append({"x": snappedf(perch.x, 0.01), "y": snappedf(perch.y, 0.01), "radius": 30})
	var water_out: Array = []
	if has_water:
		water_out.append({"x": snappedf(water.x, 0.01), "y": snappedf(water.y, 0.01), "radius": water_r})
	var en_name := name_edit.text.strip_edges()
	var uk_name := uk_edit.text.strip_edges()
	if uk_name == "":
		uk_name = en_name
	return {
		"overwrite": true,
		"en_name": en_name,
		"uk_name": uk_name,
		"map": {
			"id": id,
			"name": en_name,
			"map_revision": 2,
			"ward": "custom",
			"band": band,
			"difficulty": "beginner",
			"shape": "custom",
			"path_width": 40,
			"path_length": _route_length(),
			"family": "player",
			"lesson": lesson_edit.text.strip_edges(),
			"paths": [{"id": "main", "points": pts}],
			"placement_zones": {
				"land": [{"x": 0, "y": 0, "width": 1280, "height": 720}],
				"water": water_out,
				"perches": perch_out,
			},
			"sight_blockers": [],
			"obstacles": obs_out,
		},
	}

func _python() -> String:
	for candidate in ["python", "py"]:
		if OS.execute(candidate, PackedStringArray(["--version"]), [], true) == 0:
			return candidate
	return ""

func _save() -> void:
	if not _errors().is_empty():
		_refresh_status()
		return
	var python := _python()
	if python == "":
		status_lbl.text = _tx("ui.map_write_fail", "Python was not found, so the alley could not be written into the project.")
		return
	var payload := _payload()
	var id := str(payload["map"]["id"])
	if official_ids.has(id):
		status_lbl.text = _tx("ui.map_official", "That name belongs to an alley already in the game.")
		return
	var pending := OS.get_user_data_dir().path_join("pending_map.json")
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		status_lbl.text = _tx("ui.map_write_fail", "Could not write the alley.")
		return
	file.store_string(JSON.stringify(payload))
	file.close()
	var script := ProjectSettings.globalize_path("res://tools/save_custom_map.py")
	var output: Array = []
	var code := OS.execute(python, PackedStringArray([script, pending]), output, true)
	var text := ""
	for line in output:
		text += str(line)
	if code != 0:
		status_lbl.text = text.strip_edges() if text.strip_edges() != "" else _tx("ui.map_write_fail", "Could not write the alley.")
		saved_clean = false
	else:
		saved_id = id
		saved_clean = true
		status_lbl.text = _tx("ui.map_saved", "Saved. It is in the alley list. Publish sends it to GitHub.")
		status_lbl.add_theme_color_override("font_color", Color(0.7, 0.9, 0.55))
	publish_btn.disabled = not saved_clean

func _ask_publish() -> void:
	if not saved_clean or saved_id == "":
		status_lbl.text = _tx("ui.map_publish_need_save", "Save the alley first.")
		return
	var day := Time.get_date_string_from_system()
	var pattern := _tx("ui.map_publish_ask", "Open a pull request into new_maps on branch %s?")
	confirm.dialog_text = pattern % ("%s-%s" % [saved_id, day])
	confirm.popup_centered()

func _publish() -> void:
	var python := _python()
	if python == "":
		status_lbl.text = _tx("ui.map_write_fail", "Python was not found, so the alley could not be written into the project.")
		return
	status_lbl.text = "Publishing..."
	await get_tree().process_frame
	var script := ProjectSettings.globalize_path("res://tools/publish_map.py")
	var output: Array = []
	var code := OS.execute(python, PackedStringArray([script, saved_id]), output, true)
	var text := ""
	for line in output:
		text += str(line)
	text = text.strip_edges()
	if code != 0:
		status_lbl.text = text if text != "" else "Publish failed."
		status_lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
	else:
		status_lbl.text = text
		status_lbl.add_theme_color_override("font_color", Color(0.7, 0.9, 0.55))

func export_share_code_to_clipboard() -> String:
	var payload := _payload()
	var map_d: Dictionary = payload.get("map", {})
	var res := SimCustomMapIO.export_to_share_code(map_d)
	if bool(res.get("ok", false)):
		DisplayServer.clipboard_set(str(res["code"]))
		if status_lbl != null:
			status_lbl.text = "Copied CLOWDERMAP1 share code to clipboard!"
		return str(res["code"])
	if status_lbl != null:
		status_lbl.text = "Export failed: %s" % str(res.get("reason", "INVALID"))
	return ""

func save_as_clowdermap() -> Dictionary:
	var payload := _payload()
	var map_d: Dictionary = payload.get("map", {})
	var io := SimCustomMapIO.new()
	var res := io.save_custom_map(map_d)
	if status_lbl != null:
		status_lbl.text = "Saved .clowdermap to Custom Maps!" if bool(res.get("ok", false)) else ("Save failed: %s" % str(res.get("reason", "INVALID")))
	return res
