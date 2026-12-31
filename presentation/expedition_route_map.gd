class_name ExpeditionRouteMap
extends Control

## Visual branching route map for Expeditions. Draws the run's map_rows /
## map_nodes (with their "next" links) as painted node medallions connected by
## paths. Rows run top (row 1) to bottom (final boss). Node states:
##   current   - the node the run is on (pulsing glow)
##   visited   - cleared nodes on the route taken (check mark, slightly dim)
##   available - valid next nodes (bright, gold ring, clickable / focusable)
##   locked    - everything else (dimmed, not clickable)
## Only available nodes can be travelled to; the sim's get_available_nodes()
## decides which those are. Each node is a focusable Button with a tooltip.

signal node_chosen(node_id: String)

const Round6Art = preload("res://presentation/round6_art.gd")

const NODE_SIZE: float = 46.0
const ROW_H: float = 62.0
const TOP_PAD: float = 30.0
const SIDE_PAD: float = 40.0

var expedition = null
var localization = null
var node_buttons: Dictionary = {} # node_id -> Button
var node_states: Dictionary = {} # node_id -> String
var node_centers: Dictionary = {} # node_id -> Vector2
var _time: float = 0.0
var _scroll: ScrollContainer = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _t(key: String, fallback: String) -> String:
	return localization.text(key, fallback) if localization != null else fallback


func set_scroll(sc: ScrollContainer) -> void:
	_scroll = sc


func rebuild(p_expedition, p_loc, width: float) -> void:
	expedition = p_expedition
	localization = p_loc
	for c in get_children():
		remove_child(c)
		c.queue_free()
	node_buttons.clear()
	node_states.clear()
	node_centers.clear()
	if expedition == null or expedition.map_rows.is_empty():
		custom_minimum_size = Vector2(width, 80)
		return
	var rows: int = expedition.map_rows.size()
	custom_minimum_size = Vector2(width, TOP_PAD + ROW_H * rows + 10.0)
	size = custom_minimum_size
	var avail: Array = expedition.get_available_nodes()
	var visited: Array = expedition.visited_nodes
	for r in range(rows):
		var row: Array = expedition.map_rows[r]
		var n := row.size()
		for i in range(n):
			var nid := str(row[i])
			var node: Dictionary = expedition.map_nodes[nid]
			var cx := SIDE_PAD + (width - SIDE_PAD * 2.0) * (float(i) + 1.0) / (float(n) + 1.0)
			# small deterministic jitter so lanes don't look like a rigid grid
			if n > 1:
				cx += float((nid.hash() % 9) - 4)
			var cy := TOP_PAD + ROW_H * float(r) + NODE_SIZE * 0.5
			node_centers[nid] = Vector2(cx, cy)
			var state := "locked"
			if nid == str(expedition.current_node_id) and expedition.current_row >= 0:
				state = "current"
			elif nid in visited or bool(node.get("cleared", false)):
				state = "visited"
			elif nid in avail:
				state = "available"
			node_states[nid] = state
			var b := Button.new()
			b.name = "Node_" + nid
			b.flat = true
			b.position = Vector2(cx - NODE_SIZE * 0.5, cy - NODE_SIZE * 0.5)
			b.size = Vector2(NODE_SIZE, NODE_SIZE)
			b.custom_minimum_size = b.size
			var empty := StyleBoxEmpty.new()
			for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
				b.add_theme_stylebox_override(st, empty)
			b.icon = Round6Art.node_icon(str(node.get("type", "fight")))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = tooltip_for(nid)
			b.focus_mode = Control.FOCUS_ALL if state == "available" else Control.FOCUS_NONE
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if state == "available" else Control.CURSOR_ARROW
			match state:
				"available":
					b.modulate = Color.WHITE
				"current":
					b.modulate = Color(1.05, 1.0, 0.9)
				"visited":
					b.modulate = Color(0.78, 0.78, 0.78, 0.95)
				_:
					b.modulate = Color(0.5, 0.5, 0.52, 0.8)
			b.set_meta("node_id", nid)
			b.set_meta("state", state)
			var captured := nid
			b.pressed.connect(func():
				if str(node_states.get(captured, "")) == "available":
					node_chosen.emit(captured)
			)
			add_child(b)
			node_buttons[nid] = b
	queue_redraw()
	call_deferred("scroll_to_current")


func tooltip_for(nid: String) -> String:
	var node: Dictionary = expedition.map_nodes.get(nid, {})
	var ntype := str(node.get("type", "fight"))
	var type_name := _t("exp.node." + ntype, ntype.capitalize())
	var type_desc := _t("exp.node." + ntype + ".desc", "")
	var state := str(node_states.get(nid, "locked"))
	var state_name := _t("exp.node_state." + state, state.capitalize())
	var lines := [type_name]
	if not type_desc.is_empty():
		lines.append(type_desc)
	lines.append("%s %d · %s %d" % [_t("exp.act", "Act"), int(node.get("act", 1)), _t("exp.row", "Row"), int(node.get("row", 0)) + 1])
	if ntype in ["fight", "elite", "boss"]:
		lines.append("%s: %d" % [_t("exp.waves", "Waves"), int(node.get("waves", 0))])
	lines.append(state_name)
	return "\n".join(lines)


func scroll_to_current() -> void:
	if _scroll == null or expedition == null:
		return
	var target := ""
	if expedition.current_row >= 0 and node_centers.has(str(expedition.current_node_id)):
		target = str(expedition.current_node_id)
	else:
		var avail: Array = expedition.get_available_nodes()
		if not avail.is_empty():
			target = str(avail[0])
	if target.is_empty() or not node_centers.has(target):
		_scroll.scroll_vertical = 0
		return
	var cy: float = node_centers[target].y
	_scroll.scroll_vertical = int(maxf(0.0, cy - _scroll.size.y * 0.45))


func focus_first_available() -> void:
	for nid in node_buttons:
		if str(node_states[nid]) == "available":
			(node_buttons[nid] as Button).grab_focus()
			return


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if expedition == null:
		return
	# parchment backdrop
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.15, 0.1, 0.55), true)
	var font := get_theme_default_font()
	# act labels
	var rows: int = expedition.map_rows.size()
	var per_act: int = maxi(1, int(expedition.ROWS_PER_ACT))
	for r in range(rows):
		if r % per_act == 0:
			var y := TOP_PAD + ROW_H * float(r) - 8.0
			draw_string(font, Vector2(6, y + 4), "%s %d" % [_t("exp.act", "Act"), int(r / per_act) + 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.82, 0.55, 0.9))
			if r > 0:
				draw_line(Vector2(4, y - 6), Vector2(size.x - 4, y - 6), Color(0.74, 0.56, 0.34, 0.35), 1.0)
	# connecting paths
	for nid in node_centers:
		var node: Dictionary = expedition.map_nodes[nid]
		var a: Vector2 = node_centers[nid]
		for nxt in node.get("next", []):
			var tid := str(nxt)
			if not node_centers.has(tid):
				continue
			var b: Vector2 = node_centers[tid]
			var sa := str(node_states.get(nid, "locked"))
			var sb := str(node_states.get(tid, "locked"))
			var col := Color(0.55, 0.45, 0.32, 0.45)
			var w := 3.0
			var travelled := sa in ["visited", "current"] and sb in ["visited", "current"]
			if travelled:
				col = Color(0.95, 0.78, 0.4, 0.95)
				w = 4.0
			elif sb == "available" and (sa == "current" or expedition.current_row < 0):
				col = Color(1.0, 0.88, 0.5, 0.9)
				w = 3.5
			var mid := (a + b) * 0.5
			var pts := PackedVector2Array()
			for k in range(13):
				var t := float(k) / 12.0
				var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
				pts.append(p)
			draw_polyline(pts, Color(0.08, 0.05, 0.03, 0.6), w + 2.0, true)
			draw_polyline(pts, col, w, true)
	# state rings and glows under the icons
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	for nid in node_centers:
		var c: Vector2 = node_centers[nid]
		var st := str(node_states[nid])
		var rad := NODE_SIZE * 0.5 + 3.0
		match st:
			"current":
				draw_circle(c, rad + 6.0 + 3.0 * pulse, Color(1.0, 0.85, 0.35, 0.18 + 0.14 * pulse))
				draw_arc(c, rad + 2.0, 0, TAU, 40, Color(1.0, 0.86, 0.4, 0.95), 3.0, true)
			"available":
				draw_circle(c, rad + 4.0 + 2.0 * pulse, Color(0.6, 1.0, 0.6, 0.12 + 0.1 * pulse))
				draw_arc(c, rad + 1.0, 0, TAU, 40, Color(0.62, 0.95, 0.55, 0.95), 2.5, true)
			"visited":
				draw_arc(c, rad, 0, TAU, 40, Color(0.7, 0.62, 0.45, 0.7), 2.0, true)
				# check mark
				var p0 := c + Vector2(rad - 12, rad - 8)
				draw_line(p0, p0 + Vector2(4, 4), Color(0.6, 0.95, 0.5), 2.5, true)
				draw_line(p0 + Vector2(4, 4), p0 + Vector2(11, -6), Color(0.6, 0.95, 0.5), 2.5, true)
	# focus ring
	var f := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if f != null and f.get_parent() == self:
		draw_rect(Rect2(f.position - Vector2(3, 3), f.size + Vector2(6, 6)), Color(1.0, 0.9, 0.5), false, 2.0)
