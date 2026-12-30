# Clowder: Alley Siege - Gamepad Input, Virtual Cursor, Radial Menu & UI Focus Helpers
# Supports Xbox and PlayStation layouts via Godot joypad events, dynamic keyboard/gamepad prompts,
# grid-snapping placement cursor, radial cat selector, rebinding, and full modal focus navigation.
class_name PresentationGamepadInput
extends RefCounted

const PresentationAccessibility = preload("res://presentation/accessibility.gd")

const VALID_LAYOUTS: Array[String] = ["auto", "xbox", "playstation"]

const GAMEPAD_ACTION_ORDER: Array[String] = [
	"clowder_gp_confirm",
	"clowder_gp_cancel",
	"clowder_gp_upgrade",
	"clowder_gp_target",
	"clowder_gp_sell",
	"clowder_gp_radial",
	"clowder_gp_prev_cat",
	"clowder_gp_next_cat",
	"clowder_gp_start_wave",
	"clowder_gp_speed",
	"clowder_gp_hero_1",
	"clowder_gp_hero_2",
	"clowder_gp_trick",
	"clowder_gp_pause"
]

var last_device: String = "keyboard" # "keyboard" | "gamepad"
var layout_preference: String = "auto" # "auto" | "xbox" | "playstation"
var detected_layout: String = "xbox"
var active_joy_device: int = 0

var cursor_pos: Vector2 = Vector2(480.0, 320.0)
var cursor_speed: float = 420.0
var grid_snap: bool = true
var snap_step: float = 32.0
var arena_rect: Rect2 = Rect2(28.0, 76.0, 920.0, 512.0)

var radial_open: bool = false
var radial_index: int = 0
var radial_cats: Array[String] = ["pip", "nibs", "pudding", "biscuit", "sable", "nim", "goldie", "miso"]

static func default_gamepad_bindings() -> Dictionary:
	return {
		"clowder_gp_confirm": JOY_BUTTON_A,
		"clowder_gp_cancel": JOY_BUTTON_B,
		"clowder_gp_upgrade": JOY_BUTTON_X,
		"clowder_gp_target": JOY_BUTTON_Y,
		"clowder_gp_sell": JOY_BUTTON_DPAD_DOWN,
		"clowder_gp_radial": JOY_BUTTON_DPAD_UP,
		"clowder_gp_prev_cat": JOY_BUTTON_LEFT_SHOULDER,
		"clowder_gp_next_cat": JOY_BUTTON_RIGHT_SHOULDER,
		"clowder_gp_start_wave": JOY_BUTTON_BACK,
		"clowder_gp_speed": JOY_BUTTON_DPAD_RIGHT,
		"clowder_gp_hero_1": JOY_BUTTON_LEFT_STICK,
		"clowder_gp_hero_2": JOY_BUTTON_RIGHT_STICK,
		"clowder_gp_trick": JOY_BUTTON_DPAD_LEFT,
		"clowder_gp_pause": JOY_BUTTON_START
	}

static func normalize_layout(layout: String) -> String:
	var l := layout.to_lower()
	return l if l in VALID_LAYOUTS else "auto"

static func detect_layout_from_name(joy_name: String) -> String:
	var lower := joy_name.to_lower()
	if lower.contains("dualshock") or lower.contains("dualsense") or lower.contains("playstation") or lower.contains("ps4") or lower.contains("ps5") or lower.contains("sony"):
		return "playstation"
	return "xbox"

func effective_layout() -> String:
	if layout_preference == "xbox" or layout_preference == "playstation":
		return layout_preference
	return detected_layout

func note_input_event(event: InputEvent) -> bool:
	var prev := last_device
	if event is InputEventJoypadButton and event.pressed:
		last_device = "gamepad"
		active_joy_device = event.device
		detected_layout = detect_layout_from_name(Input.get_joy_name(event.device))
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		last_device = "gamepad"
		active_joy_device = event.device
		detected_layout = detect_layout_from_name(Input.get_joy_name(event.device))
	elif event is InputEventKey and event.pressed:
		last_device = "keyboard"
	elif event is InputEventMouseButton and event.pressed:
		last_device = "keyboard"
	return prev != last_device

static func merge_gamepad_bindings(saved: Dictionary) -> Dictionary:
	var merged := default_gamepad_bindings()
	for act in GAMEPAD_ACTION_ORDER:
		if saved.has(act):
			var btn := int(saved[act])
			if btn >= 0 and btn < JOY_BUTTON_MAX:
				merged[act] = btn
	return merged

static func apply_gamepad_bindings(saved: Dictionary) -> Dictionary:
	var merged := merge_gamepad_bindings(saved)
	for act in GAMEPAD_ACTION_ORDER:
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		for existing in InputMap.action_get_events(act):
			if existing is InputEventJoypadButton:
				InputMap.action_erase_event(act, existing)
		var ev := InputEventJoypadButton.new()
		ev.button_index = int(merged[act]) as JoyButton
		InputMap.action_add_event(act, ev)
	return merged

static func rebind_action(saved: Dictionary, action: String, new_button: int) -> Dictionary:
	var merged := merge_gamepad_bindings(saved)
	if not (action in GAMEPAD_ACTION_ORDER) or new_button < 0 or new_button >= JOY_BUTTON_MAX:
		return merged
	var old_btn := int(merged.get(action, -1))
	for other in GAMEPAD_ACTION_ORDER:
		if other != action and int(merged.get(other, -1)) == new_button:
			merged[other] = old_btn
	merged[action] = new_button
	return apply_gamepad_bindings(merged)

static func button_label(button_idx: int, layout: String = "xbox") -> String:
	var ps := layout.to_lower() == "playstation"
	match button_idx:
		JOY_BUTTON_A: return "Cross" if ps else "A"
		JOY_BUTTON_B: return "Circle" if ps else "B"
		JOY_BUTTON_X: return "Square" if ps else "X"
		JOY_BUTTON_Y: return "Triangle" if ps else "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "L1" if ps else "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "R1" if ps else "RB"
		JOY_BUTTON_BACK: return "Share" if ps else "View"
		JOY_BUTTON_START: return "Options" if ps else "Menu"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_DPAD_UP: return "D-Up"
		JOY_BUTTON_DPAD_DOWN: return "D-Down"
		JOY_BUTTON_DPAD_LEFT: return "D-Left"
		JOY_BUTTON_DPAD_RIGHT: return "D-Right"
		_: return "Btn%d" % button_idx

static func button_glyph_color(button_idx: int, layout: String = "xbox") -> Color:
	var ps := layout.to_lower() == "playstation"
	match button_idx:
		JOY_BUTTON_A: return Color(0.45, 0.72, 1.0) if ps else Color(0.32, 0.85, 0.42)
		JOY_BUTTON_B: return Color(1.0, 0.45, 0.48) if ps else Color(0.95, 0.35, 0.35)
		JOY_BUTTON_X: return Color(0.95, 0.55, 0.85) if ps else Color(0.32, 0.65, 1.0)
		JOY_BUTTON_Y: return Color(0.38, 0.88, 0.65) if ps else Color(1.0, 0.82, 0.28)
		_: return Color(0.86, 0.88, 0.94)

static func prompt_for_action(
	action: String,
	device: String,
	layout: String = "xbox",
	keybindings: Dictionary = {},
	gp_bindings: Dictionary = {}
) -> String:
	var gp_merged := merge_gamepad_bindings(gp_bindings)
	var kb_merged := PresentationAccessibility.merge_keybindings(keybindings)
	if device == "gamepad":
		if gp_merged.has(action):
			return "[%s]" % button_label(int(gp_merged[action]), layout)
		var mapped := _kb_to_gp_action(action)
		if gp_merged.has(mapped):
			return "[%s]" % button_label(int(gp_merged[mapped]), layout)
		return "[A]"
	else:
		var kb_act := _gp_to_kb_action(action)
		if kb_merged.has(kb_act):
			return "[%s]" % PresentationAccessibility.keycode_label(int(kb_merged[kb_act]))
		match action:
			"clowder_gp_confirm": return "[LMB]"
			"clowder_gp_cancel": return "[RMB]"
			"clowder_gp_target": return "[Tab]"
			"clowder_gp_pause": return "[Esc]"
			_: return "[Key]"

static func _kb_to_gp_action(kb_action: String) -> String:
	match kb_action:
		"clowder_start_wave": return "clowder_gp_start_wave"
		"clowder_upgrade": return "clowder_gp_upgrade"
		"clowder_sell": return "clowder_gp_sell"
		"clowder_hero_1": return "clowder_gp_hero_1"
		"clowder_hero_2": return "clowder_gp_hero_2"
		"clowder_speed_1", "clowder_speed_2", "clowder_speed_3": return "clowder_gp_speed"
		_: return kb_action

static func _gp_to_kb_action(gp_action: String) -> String:
	match gp_action:
		"clowder_gp_start_wave": return "clowder_start_wave"
		"clowder_gp_upgrade": return "clowder_upgrade"
		"clowder_gp_sell": return "clowder_sell"
		"clowder_gp_hero_1": return "clowder_hero_1"
		"clowder_gp_hero_2": return "clowder_hero_2"
		"clowder_gp_speed": return "clowder_speed_2"
		_: return gp_action

func clamp_cursor() -> void:
	cursor_pos.x = clampf(cursor_pos.x, arena_rect.position.x, arena_rect.position.x + arena_rect.size.x)
	cursor_pos.y = clampf(cursor_pos.y, arena_rect.position.y, arena_rect.position.y + arena_rect.size.y)

func snap_to_grid() -> Vector2:
	if not grid_snap or snap_step <= 1.0:
		return cursor_pos
	cursor_pos.x = roundf(cursor_pos.x / snap_step) * snap_step
	cursor_pos.y = roundf(cursor_pos.y / snap_step) * snap_step
	clamp_cursor()
	return cursor_pos

func move_analog(axis_vec: Vector2, dt: float) -> Vector2:
	if axis_vec.length() < 0.18:
		return cursor_pos
	cursor_pos += axis_vec * cursor_speed * maxf(0.0, dt)
	clamp_cursor()
	return cursor_pos

func step_dpad(dir_vec: Vector2) -> Vector2:
	if dir_vec.length_squared() < 0.01:
		return cursor_pos
	var step := snap_step if snap_step > 1.0 else 32.0
	cursor_pos += dir_vec.normalized() * step
	if grid_snap:
		snap_to_grid()
	else:
		clamp_cursor()
	return cursor_pos

func open_radial(cats: Array[String], current_cat: String = "") -> void:
	if not cats.is_empty():
		radial_cats = cats.duplicate()
	radial_open = true
	if current_cat != "":
		var idx := radial_cats.find(current_cat)
		if idx >= 0:
			radial_index = idx
	radial_index = clampi(radial_index, 0, maxi(0, radial_cats.size() - 1))

func close_radial() -> String:
	radial_open = false
	if radial_cats.is_empty():
		return ""
	return radial_cats[clampi(radial_index, 0, radial_cats.size() - 1)]

func cycle_cat(delta: int) -> String:
	if radial_cats.is_empty():
		return ""
	radial_index = posmod(radial_index + delta, radial_cats.size())
	return radial_cats[radial_index]

func select_radial_from_stick(stick: Vector2) -> String:
	if radial_cats.is_empty() or stick.length() < 0.35:
		return ""
	var angle := wrapf(atan2(stick.y, stick.x) + PI * 0.5, 0.0, TAU)
	var sector := TAU / float(radial_cats.size())
	radial_index = clampi(int(floor(angle / sector)), 0, radial_cats.size() - 1)
	return radial_cats[radial_index]

static func draw_prompt_badge(canvas: CanvasItem, pos: Vector2, label: String, button_idx: int = -1, layout: String = "xbox") -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var col := button_glyph_color(button_idx, layout) if button_idx >= 0 else Color(0.92, 0.88, 0.72)
	var w := maxf(26.0, float(label.length()) * 8.0 + 12.0)
	var rect := Rect2(pos, Vector2(w, 22.0))
	canvas.draw_rect(rect, Color(0.10, 0.11, 0.15, 0.88), true)
	canvas.draw_rect(rect, col, false, 1.5)
	canvas.draw_string(font, pos + Vector2(6.0, 15.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)

func draw_cursor_and_radial(canvas: CanvasItem, owner_color: Color = Color(0.2, 0.85, 0.95), tag: String = "P1") -> void:
	var c := cursor_pos
	canvas.draw_arc(c, 16.0, 0.0, TAU, 24, owner_color, 2.5, true)
	canvas.draw_line(c + Vector2(-22, 0), c + Vector2(-8, 0), owner_color, 2.0)
	canvas.draw_line(c + Vector2(8, 0), c + Vector2(22, 0), owner_color, 2.0)
	canvas.draw_line(c + Vector2(0, -22), c + Vector2(0, -8), owner_color, 2.0)
	canvas.draw_line(c + Vector2(0, 8), c + Vector2(0, 22), owner_color, 2.0)
	var font := ThemeDB.fallback_font
	if font != null:
		canvas.draw_string(font, c + Vector2(18, -14), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, owner_color)
	if radial_open and not radial_cats.is_empty():
		var r := 82.0
		canvas.draw_circle(c, r + 14.0, Color(0.08, 0.09, 0.12, 0.86))
		canvas.draw_arc(c, r + 14.0, 0.0, TAU, 36, Color(0.95, 0.82, 0.35, 0.9), 2.0, true)
		var count := radial_cats.size()
		for i in range(count):
			var ang := -PI * 0.5 + (TAU * float(i) / float(count))
			var p := c + Vector2(cos(ang), sin(ang)) * r * 0.68
			var is_sel := (i == radial_index)
			canvas.draw_circle(p, 20.0 if is_sel else 15.0, Color(0.95, 0.78, 0.25, 0.95) if is_sel else Color(0.20, 0.24, 0.30, 0.92))
			if font != null:
				var cname := str(radial_cats[i]).left(4).capitalize()
				canvas.draw_string(font, p + Vector2(-14, 4), cname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.08, 0.08, 0.10) if is_sel else Color(0.92, 0.92, 0.95))

static func collect_focusable_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	if root == null:
		return out
	_collect_focusable_recursive(root, out)
	return out

static func _collect_focusable_recursive(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control:
			if not child.visible:
				continue
			var eligible := (child is BaseButton) or (child is Range) or (child is LineEdit) or (child is ItemList)
			if eligible:
				if child is BaseButton and child.disabled:
					pass
				else:
					child.focus_mode = Control.FOCUS_ALL
					out.append(child)
		_collect_focusable_recursive(child, out)

static func setup_modal_focus(root: Control) -> Control:
	if root == null:
		return null
	var controls := collect_focusable_controls(root)
	if controls.is_empty():
		return null
	var n := controls.size()
	for i in range(n):
		var cur := controls[i]
		var prev := controls[(i - 1 + n) % n]
		var nxt := controls[(i + 1) % n]
		if cur.is_inside_tree() and prev.is_inside_tree() and nxt.is_inside_tree():
			cur.focus_neighbor_top = cur.get_path_to(prev)
			cur.focus_neighbor_bottom = cur.get_path_to(nxt)
			cur.focus_previous = cur.get_path_to(prev)
			cur.focus_next = cur.get_path_to(nxt)
	if controls[0].is_inside_tree():
		controls[0].grab_focus()
	return controls[0]
