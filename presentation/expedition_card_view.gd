class_name ExpeditionCardView
extends Button

## A painted expedition card: the Round 6 frame for its type (cat / spell /
## building), art in the upper window (cat portrait or icon) and name, cost and
## a short effect text in the lower panel. The whole card is a focusable Button,
## so gamepad focus, keyboard and touch all work. Hover and focus scale it up.

const Round6Art = preload("res://presentation/round6_art.gd")

const BASE_SIZE: Vector2 = Vector2(128, 176)
## Frame regions in 128x176 source pixels.
const ART_RECT: Rect2 = Rect2(15, 14, 98, 96)
const PANEL_RECT: Rect2 = Rect2(15, 123, 98, 40)
const HOVER_SCALE: float = 1.07

var card_id: String = ""
var card_type: String = "cat"
var frame_rect: TextureRect = null
var art_rect: TextureRect = null
var name_lbl: Label = null
var cost_lbl: Label = null
var desc_lbl: RichTextLabel = null
var badge_lbl: Label = null
var cost_badge: Label = null
var kibble_badge: Label = null
var energy_icon: TextureRect = null
var kibble_icon: TextureRect = null
var energy_cost: int = -1
var kibble_cost: int = -1
var card_name: String = ""

var _scale_target: float = 1.0
var _display_scale: float = 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(st, empty)


## card_def: entry from cards.json. opts: name, desc, cost_text, badge, upgraded,
## display_scale, disabled, tooltip.
func setup(p_card_id: String, card_def: Dictionary, opts: Dictionary = {}) -> void:
	card_id = p_card_id
	card_type = str(card_def.get("type", "cat"))
	_display_scale = float(opts.get("display_scale", 1.0))
	custom_minimum_size = BASE_SIZE * _display_scale
	size = custom_minimum_size
	pivot_offset = custom_minimum_size * 0.5

	if frame_rect == null:
		_build_children()

	frame_rect.texture = Round6Art.card_frame(card_type)
	art_rect.texture = Round6Art.card_art(card_def)

	var dark_panel := card_type == "spell"
	var text_col := Color(0.98, 0.93, 0.82) if dark_panel else Color(0.24, 0.14, 0.07)
	var desc_col := Color(0.93, 0.86, 0.74) if dark_panel else Color(0.32, 0.2, 0.1)

	name_lbl.text = str(opts.get("name", p_card_id))
	name_lbl.add_theme_color_override("font_color", text_col)
	cost_lbl.text = str(opts.get("cost_text", ""))
	cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if dark_panel else Color(0.45, 0.22, 0.05))
	desc_lbl.set_meta("desc_col", desc_col)
	desc_lbl.set_meta("name_col", text_col)
	desc_lbl.set_meta("desc", str(opts.get("desc", "")))
	badge_lbl.text = str(opts.get("badge", ""))
	badge_lbl.visible = not badge_lbl.text.is_empty()
	card_name = str(opts.get("card_name", name_lbl.text))
	energy_cost = int(opts.get("energy_cost", -1))
	kibble_cost = int(opts.get("kibble_cost", -1))
	if energy_cost >= 0:
		cost_badge.text = str(energy_cost)
	else:
		cost_badge.text = str(opts.get("energy_badge", ""))
	cost_badge.visible = not cost_badge.text.is_empty()
	cost_badge.add_theme_color_override("font_color", Color(0.8, 0.92, 1.0))
	if kibble_cost >= 0:
		kibble_badge.text = str(kibble_cost) if kibble_cost > 0 else ""
	else:
		kibble_badge.text = str(opts.get("kibble_badge", ""))
	kibble_badge.visible = not kibble_badge.text.is_empty()
	kibble_badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	energy_icon.visible = cost_badge.visible
	kibble_icon.visible = kibble_badge.visible
	cost_badge.tooltip_text = str(opts.get("energy_tooltip", ""))
	energy_icon.tooltip_text = cost_badge.tooltip_text
	kibble_badge.tooltip_text = str(opts.get("kibble_tooltip", ""))
	kibble_icon.tooltip_text = kibble_badge.tooltip_text
	_fit_name()
	tooltip_text = str(opts.get("tooltip", "%s\n%s" % [name_lbl.text, desc_lbl.text]))
	disabled = bool(opts.get("disabled", false))
	modulate = Color(0.62, 0.62, 0.62, 1.0) if disabled else Color.WHITE
	_layout()


func _build_children() -> void:
	frame_rect = _mk_tex("Frame")
	add_child(frame_rect)
	art_rect = _mk_tex("Art")
	add_child(art_rect)
	name_lbl = _mk_label("Name", 11)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(name_lbl)
	cost_lbl = _mk_label("Cost", 9)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.clip_text = true
	cost_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(cost_lbl)
	desc_lbl = RichTextLabel.new()
	desc_lbl.name = "Desc"
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.bbcode_enabled = true
	desc_lbl.scroll_active = false
	desc_lbl.fit_content = false
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_child(desc_lbl)
	cost_badge = _mk_badge("CostBadge")
	add_child(cost_badge)
	kibble_badge = _mk_badge("KibbleBadge")
	add_child(kibble_badge)
	energy_icon = _mk_tex("EnergyIcon")
	energy_icon.texture = Round6Art.energy_icon()
	energy_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(energy_icon)
	kibble_icon = _mk_tex("KibbleIcon")
	kibble_icon.texture = Round6Art.kibble_icon()
	kibble_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(kibble_icon)
	badge_lbl = _mk_label("Badge", 12)
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6))
	badge_lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.05))
	badge_lbl.add_theme_constant_override("outline_size", 4)
	add_child(badge_lbl)

	mouse_entered.connect(func(): _set_target(HOVER_SCALE))
	mouse_exited.connect(func(): _set_target(HOVER_SCALE if has_focus() else 1.0))
	focus_entered.connect(func(): _set_target(HOVER_SCALE))
	focus_exited.connect(func(): _set_target(HOVER_SCALE if is_hovered() else 1.0))
	resized.connect(_layout)


func _mk_tex(n: String) -> TextureRect:
	var t := TextureRect.new()
	t.name = n
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _mk_badge(n: String) -> Label:
	var l := _mk_label(n, 10)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.1, 0.06, 0.82)
	sb.border_color = Color(0.95, 0.78, 0.4, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	l.add_theme_stylebox_override("normal", sb)
	return l


func _mk_label(n: String, fs: int) -> Label:
	var l := Label.new()
	l.name = n
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fs)
	return l


func _layout() -> void:
	if frame_rect == null:
		return
	var s := _display_scale
	frame_rect.position = Vector2.ZERO
	frame_rect.size = BASE_SIZE * s
	art_rect.position = ART_RECT.position * s
	art_rect.size = ART_RECT.size * s
	# Portraits are tall (168x245): keep aspect and crop to the window.
	art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_rect.clip_contents = true
	var px := PANEL_RECT.position.x * s
	var pw := PANEL_RECT.size.x * s
	name_lbl.visible = false
	desc_lbl.position = Vector2(px - 2 * s, 113 * s)
	desc_lbl.size = Vector2(pw + 4 * s, 52 * s)
	desc_lbl.clip_contents = true
	cost_lbl.visible = false
	badge_lbl.position = Vector2(ART_RECT.position.x * s, (ART_RECT.end.y - 18) * s)
	badge_lbl.size = Vector2(ART_RECT.size.x * s, 16 * s)
	var bs := maxf(0.85, s)
	# Energy badge (top-left): lightning/paw icon + plain number.
	var top := ART_RECT.position.y * s + 2
	var isz := 12.0 * bs
	cost_badge.position = Vector2(ART_RECT.position.x * s + 2, top)
	cost_badge.size = Vector2(30 * bs, 16 * bs)
	cost_badge.add_theme_font_size_override("font_size", int(round(10 * bs)))
	cost_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	energy_icon.position = Vector2(cost_badge.position.x + 2 * bs, top + (16 * bs - isz) * 0.5)
	energy_icon.size = Vector2(isz, isz)
	# Kibble badge (top-right): kibble bowl icon + plain number (never a "K" suffix).
	var kw := 42.0 * bs
	kibble_badge.position = Vector2(ART_RECT.end.x * s - kw - 2, top)
	kibble_badge.size = Vector2(kw, 16 * bs)
	kibble_badge.add_theme_font_size_override("font_size", int(round(10 * bs)))
	kibble_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kibble_icon.position = Vector2(kibble_badge.position.x + 2 * bs, top + (16 * bs - isz) * 0.5)
	kibble_icon.size = Vector2(isz, isz)
	for b in [cost_badge, kibble_badge]:
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal")
		sb.content_margin_right = 4 * bs
	_fit_name()
	var fs := maxf(1.0, s)
	cost_lbl.add_theme_font_size_override("font_size", int(round(9 * fs)))


## Shrink the name font until it fits the panel width (min 8px).
func _fit_name() -> void:
	if name_lbl == null or card_name.is_empty():
		return
	var font := name_lbl.get_theme_font("font")
	var base := maxi(9, int(round(11 * maxf(1.0, _display_scale))))
	var avail := name_lbl.size.x - 2.0
	var fs := base
	while fs > 8 and font.get_string_size(card_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 1
	if desc_lbl == null or not desc_lbl.has_meta("desc"):
		return
	var nfs := fs
	var dfs := maxi(8, int(round(9 * maxf(1.0, _display_scale))))
	var ncol: Color = desc_lbl.get_meta("name_col")
	var dcol: Color = desc_lbl.get_meta("desc_col")
	desc_lbl.add_theme_font_size_override("normal_font_size", dfs)
	desc_lbl.add_theme_font_size_override("bold_font_size", nfs)
	desc_lbl.add_theme_constant_override("line_separation", -2)
	desc_lbl.text = "[center][font_size=%d][color=#%s][b]%s[/b][/color][/font_size]\n[color=#%s]%s[/color][/center]" % [
		nfs, ncol.to_html(false), card_name, dcol.to_html(false), str(desc_lbl.get_meta("desc"))
	]
	_fit_desc(nfs, dfs, ncol, dcol)
	# RichTextLabel content height can lag one layout pass; re-check deferred.
	call_deferred("_refit_desc", nfs, dfs, ncol, dcol)


func _set_target(v: float) -> void:
	_scale_target = v
	set_process(true)


func _process(delta: float) -> void:
	var cur := scale.x
	if absf(cur - _scale_target) < 0.002:
		scale = Vector2.ONE * _scale_target
		set_process(false)
		return
	var nv := lerpf(cur, _scale_target, clampf(delta * 14.0, 0.0, 1.0))
	scale = Vector2.ONE * nv


func _draw() -> void:
	if has_focus():
		var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		draw_rect(r, Color(1.0, 0.85, 0.35, 0.95), false, 3.0)


func _refit_desc(nfs: int, dfs: int, ncol: Color, dcol: Color) -> void:
	if desc_lbl == null or not is_instance_valid(desc_lbl):
		return
	_fit_desc(nfs, dfs, ncol, dcol)


## Shrink the description font until name + description fit the lower panel
## (about 3 description lines at most). Uses the laid-out content height.
func _fit_desc(nfs: int, dfs: int, ncol: Color, dcol: Color) -> void:
	if desc_lbl.size.y <= 0.0:
		return
	var limit := desc_lbl.size.y
	var fs := dfs
	while fs > 5 and desc_lbl.get_content_height() > limit + 1.0:
		fs -= 1
		desc_lbl.add_theme_font_size_override("normal_font_size", fs)
		desc_lbl.text = "[center][font_size=%d][color=#%s][b]%s[/b][/color][/font_size]\n[font_size=%d][color=#%s]%s[/color][/font_size][/center]" % [
			nfs, ncol.to_html(false), card_name, fs, dcol.to_html(false), str(desc_lbl.get_meta("desc"))
		]
