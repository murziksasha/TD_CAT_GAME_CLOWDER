class_name CatYardBoard
extends Control

## Visual 6x4 Cat Yard: warm grass and cobble tiles drawn in code, painted
## building sprites placed in their cells and drawn back-to-front (by row), a
## placement ghost tinted green/red for valid/invalid tiles, and a collectible
## offline-production pile. Each cell is a transparent focusable Button, so
## gamepad focus, keyboard and touch work.

signal cell_pressed(gx: int, gy: int)
signal cell_hovered(gx: int, gy: int)
signal pile_pressed

const Round6Art = preload("res://presentation/round6_art.gd")

const CELL: Vector2 = Vector2(104, 84)

var grid_w: int = 6
var grid_h: int = 4
var placements: Array = []
var selected_building: String = ""
var placing: bool = true
var hover_cell: Vector2i = Vector2i(-1, -1)
var focus_cell: Vector2i = Vector2i(-1, -1)
var pending_fishcoin: int = 0
var can_afford: bool = true
var level_text: String = "Lv.%d"

var cells: Array = [] # Button per cell, row-major
var pile_btn: Button = null
var _sprites: Array = [] # TextureRect per placement, in draw order
var _ghost: TextureRect = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func setup(w: int, h: int) -> void:
	grid_w = w
	grid_h = h
	custom_minimum_size = Vector2(CELL.x * grid_w + 16, CELL.y * grid_h + 16)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	cells.clear()
	for gy in range(grid_h):
		for gx in range(grid_w):
			var b := Button.new()
			b.name = "Cell_%d_%d" % [gx, gy]
			b.flat = true
			b.focus_mode = Control.FOCUS_ALL
			b.position = _cell_origin(gx, gy)
			b.size = CELL
			var empty := StyleBoxEmpty.new()
			for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
				b.add_theme_stylebox_override(st, empty)
			var x := gx
			var y := gy
			b.pressed.connect(func(): cell_pressed.emit(x, y))
			b.mouse_entered.connect(func():
				hover_cell = Vector2i(x, y)
				cell_hovered.emit(x, y)
				queue_redraw()
			)
			b.mouse_exited.connect(func():
				if hover_cell == Vector2i(x, y):
					hover_cell = Vector2i(-1, -1)
				queue_redraw()
			)
			b.focus_entered.connect(func():
				focus_cell = Vector2i(x, y)
				queue_redraw()
			)
			b.focus_exited.connect(func():
				if focus_cell == Vector2i(x, y):
					focus_cell = Vector2i(-1, -1)
				queue_redraw()
			)
			add_child(b)
			cells.append(b)
	_ghost = TextureRect.new()
	_ghost.name = "Ghost"
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.visible = false
	add_child(_ghost)
	pile_btn = Button.new()
	pile_btn.name = "OfflinePile"
	pile_btn.flat = true
	pile_btn.focus_mode = Control.FOCUS_ALL
	var pe := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		pile_btn.add_theme_stylebox_override(st, pe)
	pile_btn.pressed.connect(func(): pile_pressed.emit())
	pile_btn.visible = false
	add_child(pile_btn)
	_layout_pile()


func _cell_origin(gx: int, gy: int) -> Vector2:
	return Vector2(8 + gx * CELL.x, 8 + gy * CELL.y)


func get_cell_button(gx: int, gy: int) -> Button:
	var idx := gy * grid_w + gx
	if idx < 0 or idx >= cells.size():
		return null
	return cells[idx]


func is_occupied(gx: int, gy: int) -> bool:
	for p in placements:
		if int(p.get("x", -1)) == gx and int(p.get("y", -1)) == gy:
			return true
	return false


func set_state(p_placements: Array, p_selected: String, p_placing: bool, p_pending: int, p_afford: bool) -> void:
	placements = p_placements
	selected_building = p_selected
	placing = p_placing
	pending_fishcoin = p_pending
	can_afford = p_afford
	_rebuild_sprites()
	_update_ghost()
	_layout_pile()
	queue_redraw()


func get_building_sprites() -> Array:
	return _sprites


func _rebuild_sprites() -> void:
	for s in _sprites:
		remove_child(s)
		s.queue_free()
	_sprites.clear()
	var ordered := placements.duplicate()
	# Back-to-front: smaller y (further back) first, then x.
	ordered.sort_custom(func(a, b):
		if int(a.get("y", 0)) != int(b.get("y", 0)):
			return int(a.get("y", 0)) < int(b.get("y", 0))
		return int(a.get("x", 0)) < int(b.get("x", 0))
	)
	for p in ordered:
		var gx := int(p.get("x", 0))
		var gy := int(p.get("y", 0))
		var bid := str(p.get("id", ""))
		var spr := TextureRect.new()
		spr.name = "Building_%d_%d" % [gx, gy]
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spr.texture = Round6Art.building_texture(bid)
		spr.set_meta("building_id", bid)
		spr.set_meta("cell", Vector2i(gx, gy))
		spr.set_meta("fallback", not Round6Art.has_building_art(bid))
		var o := _cell_origin(gx, gy)
		var lvl := int(p.get("level", 1))
		var sz := 78.0 + 4.0 * float(lvl - 1)
		spr.size = Vector2(sz, sz)
		spr.position = Vector2(o.x + (CELL.x - sz) * 0.5, o.y + CELL.y - sz - 4.0)
		add_child(spr)
		# Keep sprites beneath the cell buttons so clicks reach the buttons.
		move_child(spr, 0)
		_sprites.append(spr)
	# Restore back-to-front order among sprites (index 0 = furthest back).
	for i in range(_sprites.size()):
		move_child(_sprites[i], i)
	if _ghost != null:
		move_child(_ghost, _sprites.size())
	if pile_btn != null:
		move_child(pile_btn, get_child_count() - 1)


func _cursor_cell() -> Vector2i:
	if hover_cell.x >= 0:
		return hover_cell
	return focus_cell


func _update_ghost() -> void:
	if _ghost == null:
		return
	var c := _cursor_cell()
	if not placing or selected_building.is_empty() or c.x < 0 or is_occupied(c.x, c.y):
		_ghost.visible = false
		return
	_ghost.texture = Round6Art.building_texture(selected_building)
	var valid := can_afford and c.x < grid_w and c.y < grid_h
	_ghost.modulate = Color(0.55, 1.0, 0.55, 0.7) if valid else Color(1.0, 0.4, 0.35, 0.7)
	var o := _cell_origin(c.x, c.y)
	_ghost.size = Vector2(78, 78)
	_ghost.position = Vector2(o.x + (CELL.x - 78) * 0.5, o.y + CELL.y - 82.0)
	_ghost.visible = true


func _layout_pile() -> void:
	if pile_btn == null:
		return
	pile_btn.visible = pending_fishcoin > 0
	pile_btn.text = ""
	var o := _cell_origin(grid_w - 1, grid_h - 1)
	pile_btn.position = Vector2(o.x + CELL.x - 50, o.y + CELL.y - 46)
	pile_btn.size = Vector2(58, 50)


func _process(_delta: float) -> void:
	# Track focus moving between cells via gamepad / keyboard.
	var vp := get_viewport()
	if vp == null:
		return
	var f := vp.gui_get_focus_owner()
	if f != null and f in cells:
		var idx := cells.find(f)
		var c := Vector2i(idx % grid_w, idx / grid_w)
		if c != focus_cell:
			focus_cell = c
			_update_ghost()
			queue_redraw()
	if _ghost != null:
		var was := _ghost.visible
		_update_ghost()
		if was != _ghost.visible:
			queue_redraw()


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, custom_minimum_size)
	# Warm grass base with a wooden fence border.
	draw_rect(full, Color(0.36, 0.25, 0.15), true)
	draw_rect(full.grow(-5), Color(0.47, 0.64, 0.31), true)
	for gy in range(grid_h):
		for gx in range(grid_w):
			var o := _cell_origin(gx, gy)
			var r := Rect2(o + Vector2(2, 2), CELL - Vector2(4, 4))
			var cobble := (gx + gy) % 2 == 1
			if cobble:
				draw_rect(r, Color(0.72, 0.64, 0.52), true)
				# cobble stones
				for sy in range(3):
					for sx in range(4):
						var cx := r.position.x + 8 + sx * 24 + (12 if sy % 2 == 1 else 0)
						var cy := r.position.y + 10 + sy * 24
						if cx < r.end.x - 6:
							draw_circle(Vector2(cx, cy), 8.0, Color(0.64, 0.56, 0.45))
							draw_circle(Vector2(cx - 1.5, cy - 1.5), 5.5, Color(0.78, 0.71, 0.6))
			else:
				draw_rect(r, Color(0.52, 0.69, 0.34), true)
				for k in range(5):
					var px := r.position.x + 12 + k * 19
					var py := r.position.y + 18 + ((gx * 7 + gy * 3 + k * 11) % 40)
					draw_line(Vector2(px, py), Vector2(px + 2, py - 6), Color(0.42, 0.58, 0.27), 1.5)
			draw_rect(r, Color(0.3, 0.22, 0.13, 0.35), false, 1.0)
	# Level badges under buildings
	var font := get_theme_default_font()
	for p in placements:
		var gx := int(p.get("x", 0))
		var gy := int(p.get("y", 0))
		var o := _cell_origin(gx, gy)
		var badge := Rect2(o + Vector2(CELL.x - 40, CELL.y - 20), Vector2(34, 15))
		draw_rect(badge, Color(0.2, 0.13, 0.08, 0.8), true)
		draw_string(font, badge.position + Vector2(3, 12), level_text % int(p.get("level", 1)), HORIZONTAL_ALIGNMENT_CENTER, 28, 11, Color(1.0, 0.9, 0.6))
	# Cursor highlight
	var c := _cursor_cell()
	if c.x >= 0:
		var o := _cell_origin(c.x, c.y)
		var col := Color(1.0, 0.86, 0.4, 0.95)
		if placing and not is_occupied(c.x, c.y):
			col = Color(0.5, 1.0, 0.5, 0.95) if can_afford else Color(1.0, 0.4, 0.35, 0.95)
		draw_rect(Rect2(o + Vector2(2, 2), CELL - Vector2(4, 4)), col, false, 3.0)
	# Offline production pile
	if pending_fishcoin > 0 and pile_btn != null:
		var pc := pile_btn.position + Vector2(26, 32)
		draw_circle(pc + Vector2(0, 8), 22, Color(0.15, 0.1, 0.05, 0.35))
		for coin in [Vector2(-10, 6), Vector2(8, 7), Vector2(-1, 3), Vector2(-6, -3), Vector2(5, -2), Vector2(0, -9)]:
			draw_circle(pc + coin, 8.0, Color(0.62, 0.66, 0.72))
			draw_circle(pc + coin + Vector2(-1, -1), 5.5, Color(0.86, 0.9, 0.95))
		var txt := "+%d" % pending_fishcoin
		draw_string(font, pc + Vector2(-26, -20), txt, HORIZONTAL_ALIGNMENT_CENTER, 52, 13, Color(1.0, 0.95, 0.7))
		if pile_btn.has_focus():
			draw_rect(Rect2(pile_btn.position, pile_btn.size), Color(1.0, 0.86, 0.4), false, 2.0)
