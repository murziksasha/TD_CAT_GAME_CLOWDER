class_name CommanderHud
extends Control

signal toggle_requested(enabled: bool)
signal input_sampled(move_x: int, move_y: int, attack: bool, dash: bool, ability_slot: int)

var commander_enabled: bool = false
var touch_mode: bool = false
var _toggle_btn: Button = null
var _status_lbl: Label = null
var _stick_vec: Vector2 = Vector2.ZERO
var _pending_attack: bool = false
var _pending_dash: bool = false
var _pending_ability: int = 0
var _touch_box: HBoxContainer = null


func setup(p_touch_mode: bool = false) -> void:
	touch_mode = p_touch_mode or DisplayServer.is_touchscreen_available()
	_build_ui()


func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 12
	offset_top = -128
	offset_right = 340
	offset_bottom = -12

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_toggle_btn = Button.new()
	_toggle_btn.text = "Commander: OFF"
	_toggle_btn.pressed.connect(func():
		commander_enabled = not commander_enabled
		_toggle_btn.text = "Commander: ON" if commander_enabled else "Commander: OFF"
		toggle_requested.emit(commander_enabled)
	)
	top.add_child(_toggle_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "AI Control"
	top.add_child(_status_lbl)

	_touch_box = HBoxContainer.new()
	_touch_box.visible = touch_mode
	_touch_box.add_theme_constant_override("separation", 6)
	vb.add_child(_touch_box)

	for pair in [["L", Vector2(-1, 0)], ["U", Vector2(0, -1)], ["D", Vector2(0, 1)], ["R", Vector2(1, 0)]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(36, 36)
		var v: Vector2 = pair[1]
		b.button_down.connect(func(): _stick_vec = v)
		b.button_up.connect(func(): _stick_vec = Vector2.ZERO)
		_touch_box.add_child(b)

	var atk := Button.new()
	atk.text = "ATK"
	atk.pressed.connect(func(): _pending_attack = true)
	_touch_box.add_child(atk)

	var dsh := Button.new()
	dsh.text = "DASH"
	dsh.pressed.connect(func(): _pending_dash = true)
	_touch_box.add_child(dsh)


func poll_and_emit(commander: SimCommander) -> void:
	if commander != null and _status_lbl != null:
		if not commander.enabled:
			_status_lbl.text = "AI Control"
		elif commander.ai_control_active:
			_status_lbl.text = "AI Takeover (Idle)"
		else:
			_status_lbl.text = "Dash: %.1fs" % (float(commander.dash_cd_ticks) / 30.0)
	if not commander_enabled:
		return
	var vx: float = _stick_vec.x
	var vy: float = _stick_vec.y
	if Input.is_key_pressed(KEY_A):
		vx -= 1.0
	if Input.is_key_pressed(KEY_D):
		vx += 1.0
	if Input.is_key_pressed(KEY_W):
		vy -= 1.0
	if Input.is_key_pressed(KEY_S):
		vy += 1.0
	var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(jx) > 0.2:
		vx = jx
	if absf(jy) > 0.2:
		vy = jy
	var mx: int = clampi(int(round(vx * 100.0)), -100, 100)
	var my: int = clampi(int(round(vy * 100.0)), -100, 100)
	var atk := _pending_attack or Input.is_key_pressed(KEY_J) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var dsh := _pending_dash or Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_B)
	var ab := _pending_ability
	_pending_attack = false
	_pending_dash = false
	_pending_ability = 0
	if mx != 0 or my != 0 or atk or dsh or ab > 0:
		input_sampled.emit(mx, my, atk, dsh, ab)
