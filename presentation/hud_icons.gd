class_name HudIcon
extends Control

const _HEART_TEX := "res://presentation/art/ui/icon_heart.png"
const _BOWL_TEX := "res://presentation/art/ui/icon_bowl.png"

@export_enum("heart", "bowl", "level") var kind: String = "heart"
var level_value: int = 1
var _heart_tex: Texture2D
var _bowl_tex: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heart_tex = _try_tex(_HEART_TEX)
	_bowl_tex = _try_tex(_BOWL_TEX)
	if kind == "level":
		custom_minimum_size = Vector2(44, 24)
	else:
		custom_minimum_size = Vector2(22, 20)

func _try_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res = load(path)
	if res is Texture2D:
		return res
	return null

func set_level(val: int) -> void:
	level_value = val
	queue_redraw()

func _draw_fitted(tex: Texture2D) -> void:
	var tex_size := tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	var fitted := minf(size.x / tex_size.x, size.y / tex_size.y)
	var draw_size := tex_size * fitted
	draw_texture_rect(tex, Rect2((size - draw_size) * 0.5, draw_size), false)

func _draw() -> void:
	if kind == "heart" and _heart_tex != null:
		_draw_fitted(_heart_tex)
		return
	if kind == "bowl" and _bowl_tex != null:
		_draw_fitted(_bowl_tex)
		return
	var c := size * 0.5
	match kind:
		"heart":
			# Code-drawn warm terracotta/coral heart. Used when the PNG is missing.
			var r := minf(size.x, size.y) * 0.25
			var fill := Color(0.95, 0.32, 0.28)
			var hi := Color(1.0, 0.65, 0.58)
			var rim := Color(0.32, 0.10, 0.08)
			var left_c := c + Vector2(-r * 0.85, -r * 0.4)
			var right_c := c + Vector2(r * 0.85, -r * 0.4)
			var tip := c + Vector2(0, r * 1.9)
			var poly := PackedVector2Array([
				left_c + Vector2(-r * 0.95, 0.0),
				left_c + Vector2(0.0, -r * 0.85),
				c + Vector2(0.0, -r * 0.1),
				right_c + Vector2(0.0, -r * 0.85),
				right_c + Vector2(r * 0.95, 0.0),
				tip
			])
			draw_circle(left_c, r, rim)
			draw_circle(right_c, r, rim)
			draw_colored_polygon(poly, fill)
			draw_circle(left_c, r * 0.88, fill)
			draw_circle(right_c, r * 0.88, fill)
			draw_circle(left_c + Vector2(-r * 0.2, -r * 0.25), r * 0.28, hi)
		"bowl":
			# Code-drawn brass-rimmed kibble bowl with golden kibble mound
			var w := minf(size.x, 22.0) * 0.44
			var h := minf(size.y, 20.0) * 0.34
			# Kibble nuggets mound
			var kibble_col := Color(0.96, 0.78, 0.30)
			var kibble_dark := Color(0.76, 0.52, 0.16)
			draw_circle(c + Vector2(-w * 0.35, -h * 0.35), 2.8, kibble_dark)
			draw_circle(c + Vector2(w * 0.32, -h * 0.35), 2.8, kibble_dark)
			draw_circle(c + Vector2(0, -h * 0.6), 3.1, kibble_col)
			draw_circle(c + Vector2(-w * 0.18, -h * 0.25), 2.4, kibble_col)
			draw_circle(c + Vector2(w * 0.18, -h * 0.25), 2.4, kibble_col)
			# Bowl body
			var bowl := PackedVector2Array([
				c + Vector2(-w, -h * 0.1),
				c + Vector2(w, -h * 0.1),
				c + Vector2(w * 0.72, h * 1.15),
				c + Vector2(-w * 0.72, h * 1.15)
			])
			draw_colored_polygon(bowl, Color(0.76, 0.34, 0.18))
			draw_line(c + Vector2(-w, -h * 0.1), c + Vector2(w, -h * 0.1), Color(0.95, 0.78, 0.36), 2.2)
		"level":
			# Code-drawn brass level medallion
			var rect := Rect2(Vector2.ZERO, size)
			draw_rect(rect, Color(0.26, 0.16, 0.08, 0.95), true)
			draw_rect(rect, Color(0.93, 0.72, 0.32), false, 1.5)
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.72), "LV %d" % level_value, HORIZONTAL_ALIGNMENT_CENTER, int(size.x), 12, Color(1.0, 0.90, 0.40))
