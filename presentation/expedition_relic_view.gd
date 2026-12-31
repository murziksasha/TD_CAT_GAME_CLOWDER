class_name ExpeditionRelicView
extends Button

## A relic icon (painted 64x64 Round 6 art, or a code-drawn fallback) shown as a
## focusable button so gamepad and touch users can read its tooltip too.

const Round6Art = preload("res://presentation/round6_art.gd")

var relic_id: String = ""
var icon_rect: TextureRect = null
var name_lbl: Label = null
var desc_lbl: Label = null
var price_lbl: Label = null
var _target: float = 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(st, empty)


## opts: name, desc, price_text, icon_size, show_text (choice layout), disabled
func setup(p_relic_id: String, opts: Dictionary = {}) -> void:
	relic_id = p_relic_id
	var icon_size := float(opts.get("icon_size", 40.0))
	var show_text := bool(opts.get("show_text", false))
	if icon_rect == null:
		icon_rect = TextureRect.new()
		icon_rect.name = "Icon"
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_rect)
		name_lbl = _lbl("Name", 13)
		add_child(name_lbl)
		desc_lbl = _lbl("Desc", 11)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(desc_lbl)
		price_lbl = _lbl("Price", 11)
		add_child(price_lbl)
		mouse_entered.connect(func(): _set_target(1.1))
		mouse_exited.connect(func(): _set_target(1.1 if has_focus() else 1.0))
		focus_entered.connect(func(): _set_target(1.1))
		focus_exited.connect(func(): _set_target(1.1 if is_hovered() else 1.0))
	icon_rect.texture = Round6Art.relic_texture(relic_id)
	var nm := str(opts.get("name", relic_id))
	var ds := str(opts.get("desc", ""))
	tooltip_text = nm if ds.is_empty() else "%s\n%s" % [nm, ds]
	if show_text:
		custom_minimum_size = Vector2(icon_size + 190.0, maxf(icon_size + 8.0, 64.0))
		icon_rect.position = Vector2(4, 4)
		icon_rect.size = Vector2(icon_size, icon_size)
		name_lbl.visible = true
		desc_lbl.visible = true
		name_lbl.text = nm
		desc_lbl.text = ds
		name_lbl.position = Vector2(icon_size + 12.0, 2)
		name_lbl.size = Vector2(180, 18)
		desc_lbl.position = Vector2(icon_size + 12.0, 20)
		desc_lbl.size = Vector2(180, 40)
		price_lbl.text = str(opts.get("price_text", ""))
		price_lbl.visible = not price_lbl.text.is_empty()
		price_lbl.position = Vector2(icon_size + 12.0, 58)
		price_lbl.size = Vector2(180, 16)
		if price_lbl.visible:
			custom_minimum_size.y = maxf(custom_minimum_size.y, 78.0)
	else:
		custom_minimum_size = Vector2(icon_size + 6.0, icon_size + 6.0)
		icon_rect.position = Vector2(3, 3)
		icon_rect.size = Vector2(icon_size, icon_size)
		name_lbl.visible = false
		desc_lbl.visible = false
		price_lbl.visible = false
	size = custom_minimum_size
	pivot_offset = custom_minimum_size * 0.5
	disabled = bool(opts.get("disabled", false))
	modulate = Color(0.6, 0.6, 0.6) if disabled else Color.WHITE


func _lbl(n: String, fs: int) -> Label:
	var l := Label.new()
	l.name = n
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color(0.97, 0.92, 0.82))
	return l


func _set_target(v: float) -> void:
	_target = v
	set_process(true)


func _process(delta: float) -> void:
	if absf(scale.x - _target) < 0.002:
		scale = Vector2.ONE * _target
		set_process(false)
		return
	scale = Vector2.ONE * lerpf(scale.x, _target, clampf(delta * 14.0, 0.0, 1.0))


func _draw() -> void:
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.85, 0.35, 0.95), false, 2.0)

