extends SceneTree

const TouchInputHelper = preload("res://presentation/touch_input.gd")

func _fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	var th := TouchInputHelper.new()

	# Desktop vs touch hit target sizing
	th.is_touch_device = false
	if not is_equal_approx(th.get_hit_radius(20.0), 20.0):
		_fail("Desktop hit radius should remain 20.0")
	th.is_touch_device = true
	if th.get_hit_radius(20.0) < 28.0:
		_fail("Touch hit radius should enlarge to >= 28.0, got %f" % th.get_hit_radius(20.0))

	# Tap gesture (< 0.45s, < 14px movement)
	th.on_touch_down(0, Vector2(300, 200), 1.0)
	var up := th.on_touch_up(0, Vector2(304, 203), 1.15)
	if str(up.get("gesture", "")) != "tap":
		_fail("Expected tap gesture, got " + str(up))

	# Long-press gesture (>= 0.45s without dragging)
	th.on_touch_down(0, Vector2(400, 250), 2.0)
	if str(th.poll_long_press(2.2).get("gesture", "")) != "none":
		_fail("Long-press should not trigger at 0.2s")
	var lp := th.poll_long_press(2.5)
	if str(lp.get("gesture", "")) != "long_press":
		_fail("Expected long_press at 0.5s, got " + str(lp))
	var up2 := th.on_touch_up(0, Vector2(400, 250), 2.6)
	if str(up2.get("gesture", "")) != "none":
		_fail("Release after long-press must not emit tap")

	# Pinch-to-zoom & clamped pan
	th.on_touch_down(0, Vector2(200, 200), 3.0)
	th.on_touch_down(1, Vector2(300, 200), 3.05) # initial dist 100
	var pinch := th.on_touch_drag(1, Vector2(350, 200), Vector2(50, 0), Vector2(1280, 720), Vector2(1280, 720))
	if str(pinch.get("gesture", "")) != "pinch" or th.camera_zoom <= 1.2:
		_fail("Pinch zoom failed: " + str(pinch))
	th.on_touch_up(1, Vector2(350, 200), 3.2)
	th.on_touch_up(0, Vector2(200, 200), 3.2)

	# Single-finger pan when zoomed in
	th.on_touch_down(0, Vector2(500, 300), 4.0)
	var pan := th.on_touch_drag(0, Vector2(540, 320), Vector2(40, 20), Vector2(1280, 720), Vector2(1280, 720))
	if str(pan.get("gesture", "")) != "pan":
		_fail("Expected pan when zoomed in, got " + str(pan))
	th.on_touch_up(0, Vector2(540, 320), 4.1)

	print("[PASS] Touch input gestures (tap, long-press, pinch-zoom, clamped pan, enlarged hit targets) verified.")
	quit(0)
