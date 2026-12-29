# Clowder: Alley Siege - Touch Gesture, Camera Zoom/Pan & Hit-Target Helper
class_name TouchInputHelper
extends RefCounted

const LONG_PRESS_SEC: float = 0.45
const TAP_DRAG_THRESHOLD: float = 14.0
const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 2.2

var is_touch_device: bool = false
var active_touches: Dictionary = {} # finger_index -> Vector2
var press_start_pos: Vector2 = Vector2.ZERO
var press_start_sec: float = 0.0
var primary_finger: int = -1
var moved_beyond_tap: bool = false
var long_press_fired: bool = false
var last_pinch_dist: float = 0.0

var camera_zoom: float = 1.0
var camera_offset: Vector2 = Vector2.ZERO

func _init() -> void:
	is_touch_device = DisplayServer.is_touchscreen_available()

func get_hit_radius(base_radius: float) -> float:
	if is_touch_device:
		return maxf(28.0, base_radius * 1.45)
	return base_radius

func on_touch_down(index: int, pos: Vector2, now_sec: float) -> Dictionary:
	is_touch_device = true
	active_touches[index] = pos
	if active_touches.size() == 1:
		primary_finger = index
		press_start_pos = pos
		press_start_sec = now_sec
		moved_beyond_tap = false
		long_press_fired = false
		last_pinch_dist = 0.0
	elif active_touches.size() == 2:
		moved_beyond_tap = true
		var keys := active_touches.keys()
		last_pinch_dist = (active_touches[keys[0]] as Vector2).distance_to(active_touches[keys[1]] as Vector2)
	return {"gesture": "down", "fingers": active_touches.size()}

func on_touch_drag(index: int, pos: Vector2, rel: Vector2, viewport_size: Vector2, map_size: Vector2) -> Dictionary:
	is_touch_device = true
	active_touches[index] = pos
	if active_touches.size() >= 2:
		var keys := active_touches.keys()
		var dist := (active_touches[keys[0]] as Vector2).distance_to(active_touches[keys[1]] as Vector2)
		if last_pinch_dist > 1.0 and dist > 1.0:
			var ratio := dist / last_pinch_dist
			camera_zoom = clampf(camera_zoom * ratio, MIN_ZOOM, MAX_ZOOM)
			_clamp_camera(viewport_size, map_size)
		last_pinch_dist = dist
		moved_beyond_tap = true
		return {"gesture": "pinch", "zoom": camera_zoom}

	if index == primary_finger and pos.distance_to(press_start_pos) > TAP_DRAG_THRESHOLD:
		moved_beyond_tap = true
		if camera_zoom > 1.01 or map_size.x > viewport_size.x or map_size.y > viewport_size.y:
			camera_offset += rel
			_clamp_camera(viewport_size, map_size)
			return {"gesture": "pan", "offset": camera_offset}
	return {"gesture": "drag"}

func on_touch_up(index: int, pos: Vector2, now_sec: float) -> Dictionary:
	active_touches.erase(index)
	if active_touches.size() < 2:
		last_pinch_dist = 0.0
	var out := {"gesture": "none", "pos": pos}
	if index == primary_finger:
		if not moved_beyond_tap and not long_press_fired and (now_sec - press_start_sec) < LONG_PRESS_SEC:
			out = {"gesture": "tap", "pos": pos}
		primary_finger = -1
		long_press_fired = false
	return out

func poll_long_press(now_sec: float) -> Dictionary:
	if primary_finger >= 0 and active_touches.size() == 1 and not moved_beyond_tap and not long_press_fired:
		if (now_sec - press_start_sec) >= LONG_PRESS_SEC:
			long_press_fired = true
			return {"gesture": "long_press", "pos": press_start_pos}
	return {"gesture": "none"}

func _clamp_camera(viewport_size: Vector2, map_size: Vector2) -> void:
	var scaled_w := map_size.x * camera_zoom
	var scaled_h := map_size.y * camera_zoom
	var max_pan_x := maxf(0.0, (scaled_w - viewport_size.x) * 0.5)
	var max_pan_y := maxf(0.0, (scaled_h - viewport_size.y) * 0.5)
	camera_offset.x = clampf(camera_offset.x, -max_pan_x, max_pan_x)
	camera_offset.y = clampf(camera_offset.y, -max_pan_y, max_pan_y)
