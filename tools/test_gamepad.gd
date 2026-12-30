# Headless GDScript Test for Round 5 Item 1: Gamepad Support, Rebinding, Prompts & Modal Focus
extends SceneTree

const PresentationGamepadInput = preload("res://presentation/gamepad_input.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")

var _failed: bool = false
func _fail(msg: String) -> void:
	_failed = true
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	# 1. Layout detection (Xbox vs PlayStation)
	if PresentationGamepadInput.detect_layout_from_name("DualSense Wireless Controller") != "playstation":
		_fail("Expected DualSense to detect playstation layout")
	if PresentationGamepadInput.detect_layout_from_name("Sony DualShock 4") != "playstation":
		_fail("Expected DualShock 4 to detect playstation layout")
	if PresentationGamepadInput.detect_layout_from_name("Xbox Series X Controller") != "xbox":
		_fail("Expected Xbox controller to detect xbox layout")

	# 2. Default bindings & InputMap application
	var defaults := PresentationGamepadInput.default_gamepad_bindings()
	if defaults.size() != PresentationGamepadInput.GAMEPAD_ACTION_ORDER.size():
		_fail("Default gamepad bindings count mismatch")
	var applied := PresentationGamepadInput.apply_gamepad_bindings(defaults)
	for act in PresentationGamepadInput.GAMEPAD_ACTION_ORDER:
		if not InputMap.has_action(act):
			_fail("InputMap missing gamepad action: " + act)
		var evs := InputMap.action_get_events(act)
		if evs.is_empty():
			_fail("InputMap action has no events: " + act)

	# 3. Conflict-swapping rebind
	var orig_confirm := int(applied["clowder_gp_confirm"])
	var orig_upgrade := int(applied["clowder_gp_upgrade"])
	var rebound := PresentationGamepadInput.rebind_action(applied, "clowder_gp_confirm", orig_upgrade)
	if int(rebound["clowder_gp_confirm"]) != orig_upgrade:
		_fail("Rebind confirm did not update to upgrade button")
	if int(rebound["clowder_gp_upgrade"]) != orig_confirm:
		_fail("Rebind conflict swap did not move old confirm button to upgrade")

	# 4. Dynamic prompts switching between keyboard, Xbox, and PlayStation
	var kb_prompt := PresentationGamepadInput.prompt_for_action("clowder_gp_start_wave", "keyboard", "xbox", {}, defaults)
	var xb_prompt := PresentationGamepadInput.prompt_for_action("clowder_gp_confirm", "gamepad", "xbox", {}, defaults)
	var ps_prompt := PresentationGamepadInput.prompt_for_action("clowder_gp_confirm", "gamepad", "playstation", {}, defaults)
	if kb_prompt != "[Space]":
		_fail("Expected keyboard start_wave prompt [Space], got " + kb_prompt)
	if xb_prompt != "[A]":
		_fail("Expected Xbox confirm prompt [A], got " + xb_prompt)
	if ps_prompt != "[Cross]":
		_fail("Expected PlayStation confirm prompt [Cross], got " + ps_prompt)

	# 5. Virtual cursor movement, clamping, grid snap, and radial selector
	var gp := PresentationGamepadInput.new()
	gp.cursor_pos = Vector2(105.0, 113.0)
	gp.snap_step = 32.0
	gp.snap_to_grid()
	if int(round(gp.cursor_pos.x)) % 32 != 0 or int(round(gp.cursor_pos.y)) % 32 != 0:
		_fail("Grid snap failed: " + str(gp.cursor_pos))
	gp.move_analog(Vector2(1.0, 0.0), 10.0)
	if gp.cursor_pos.x > gp.arena_rect.position.x + gp.arena_rect.size.x + 0.01:
		_fail("Cursor exceeded arena right bound")
	var cats: Array[String] = ["pip", "nibs", "pudding", "biscuit"]
	gp.open_radial(cats, "pip")
	var next_cat := gp.cycle_cat(1)
	if next_cat != "nibs":
		_fail("Expected cycle_cat(1) -> nibs, got " + next_cat)
	var stick_cat := gp.select_radial_from_stick(Vector2(1.0, 0.0))
	if stick_cat != "nibs":
		_fail("Expected stick right -> nibs, got " + stick_cat)
	if gp.close_radial() != "nibs" or gp.radial_open:
		_fail("close_radial failed")

	# 6. Modal focus navigation helper
	var panel := PanelContainer.new()
	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	var b1 := Button.new()
	var b2 := Button.new()
	var b3 := Button.new()
	b3.disabled = true
	var b4 := Button.new()
	vbox.add_child(b1)
	vbox.add_child(b2)
	vbox.add_child(b3)
	vbox.add_child(b4)
	root.add_child(panel)
	var first := PresentationGamepadInput.setup_modal_focus(panel)
	if first != b1:
		_fail("Expected first focusable control to be b1")
	if b1.focus_mode != Control.FOCUS_ALL or b2.focus_mode != Control.FOCUS_ALL or b4.focus_mode != Control.FOCUS_ALL:
		_fail("Expected FOCUS_ALL on enabled buttons")
	var collected := PresentationGamepadInput.collect_focusable_controls(panel)
	if collected.size() != 3 or collected[0] != b1 or collected[1] != b2 or collected[2] != b4:
		_fail("Expected 3 enabled focusable buttons skipping disabled b3, got %d" % collected.size())
	if b1.is_inside_tree():
		if b1.focus_neighbor_bottom != b1.get_path_to(b2) or b4.focus_neighbor_bottom != b4.get_path_to(b1):
			_fail("Expected wrap-around focus neighbors skipping disabled button")
	panel.queue_free()

	# 7. Save manager persistence of gamepad settings
	var tmp_save := "/tmp/clowder_test_gamepad_save.json"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(tmp_save)
	var sm := SimSaveManager.new()
	sm.save_path_override = tmp_save
	sm.load_profile()
	sm.data["settings"]["gamepad_layout"] = "playstation"
	sm.data["settings"]["gamepad_bindings"] = rebound
	sm.save_profile()
	var sm2 := SimSaveManager.new()
	sm2.save_path_override = tmp_save
	sm2.load_profile()
	if str(sm2.data["settings"].get("gamepad_layout", "")) != "playstation":
		_fail("Gamepad layout did not persist")
	if int(sm2.data["settings"].get("gamepad_bindings", {}).get("clowder_gp_confirm", -1)) != orig_upgrade:
		_fail("Gamepad rebind did not persist")
	DirAccess.remove_absolute(tmp_save)

	if _failed:
		quit(1)
		return
	print("[PASS] Gamepad input, Xbox/PlayStation prompts, rebinding, cursor snap, radial & modal focus verified.")
	quit(0)
