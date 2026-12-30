# Clowder: Alley Siege - Accessibility Helpers
# Colorblind palettes (deuteranopia/protanopia/tritanopia), immunity icons/patterns,
# UI scaling (80-150%), and InputMap keybinding persistence.
class_name PresentationAccessibility
extends RefCounted

const VALID_COLORBLIND_MODES: Array[String] = ["none", "deuteranopia", "protanopia", "tritanopia"]

const DEFAULT_COAT_COLORS: Dictionary = {
	"rust": Color("d85b4a"),
	"slate": Color("5f7c9e"),
	"moss": Color("6da35c"),
	"grain": Color("e2b949"),
	"sugar": Color("e57eb5"),
	"soot": Color("47434a"),
	"frost": Color("9ad8f0"),
	"ink": Color("7d5bc2"),
	"iron": Color("89929c"),
	"marble": Color("c9d0d6"),
	"prism": Color("f39c12"),
	"porcelain": Color("f5ece0")
}

# Colorblind-safe high-separation coat palettes (Okabe-Ito / Tol inspired)
const COLORBLIND_PALETTES: Dictionary = {
	"none": DEFAULT_COAT_COLORS,
	"deuteranopia": {
		"rust": Color("d55e00"),      # Vermilion
		"slate": Color("0072b2"),     # Deep blue
		"moss": Color("56b4e9"),      # Sky blue
		"grain": Color("f0e442"),     # Bright yellow
		"sugar": Color("cc79a7"),     # Reddish purple
		"soot": Color("2b2b2b"),      # Charcoal
		"frost": Color("b8e6ff"),     # Ice pale blue
		"ink": Color("332288"),       # Indigo
		"iron": Color("888888"),      # Neutral steel
		"marble": Color("dddddd"),    # Light grey
		"prism": Color("e69f00"),     # Orange-amber
		"porcelain": Color("fff8e7")  # Warm ivory
	},
	"protanopia": {
		"rust": Color("e69f00"),      # Amber-orange
		"slate": Color("0072b2"),     # Strong blue
		"moss": Color("56b4e9"),      # Cyan-sky
		"grain": Color("f0e442"),     # Vivid yellow
		"sugar": Color("aa4499"),     # Magenta-plum
		"soot": Color("262626"),      # Dark charcoal
		"frost": Color("cceeff"),     # Pale ice
		"ink": Color("332288"),       # Deep indigo
		"iron": Color("8e9499"),      # Cool steel
		"marble": Color("d9dfe3"),    # Bright stone
		"prism": Color("ddaa33"),     # Gold
		"porcelain": Color("fff6e5")  # Cream
	},
	"tritanopia": {
		"rust": Color("d93829"),      # Vivid red
		"slate": Color("007788"),     # Deep teal
		"moss": Color("119977"),      # Emerald teal
		"grain": Color("ff99aa"),     # Soft rose
		"sugar": Color("cc3377"),     # Berry pink
		"soot": Color("2b282b"),      # Charcoal
		"frost": Color("99dddd"),     # Aqua ice
		"ink": Color("662244"),       # Plum
		"iron": Color("7d878c"),      # Slate steel
		"marble": Color("dcdcdc"),    # Light grey
		"prism": Color("ff6644"),     # Coral
		"porcelain": Color("fff5ee")  # Seashell
	}
}

# Immunity icon/pattern metadata so immunity is never conveyed by color alone
const IMMUNITY_PATTERNS: Dictionary = {
	"iron": {"symbol": "Fe", "pattern": "crosshatch", "immune_to": "claw"},
	"soot": {"symbol": "NoB", "pattern": "diagonal", "immune_to": "blast"},
	"frost": {"symbol": "Ice", "pattern": "dots", "immune_to": "frost"},
	"ink": {"symbol": "Ink", "pattern": "diamond", "immune_to": "magic"},
	"prism": {"symbol": "Pri", "pattern": "double_ring", "immune_to": "multi"},
	"marble": {"symbol": "Stn", "pattern": "square", "immune_to": "pierce"}
}

const ACTION_ORDER: Array[String] = [
	"clowder_start_wave",
	"clowder_speed_1",
	"clowder_speed_2",
	"clowder_speed_3",
	"clowder_cat_1",
	"clowder_cat_2",
	"clowder_cat_3",
	"clowder_cat_4",
	"clowder_upgrade",
	"clowder_sell",
	"clowder_hero_1",
	"clowder_hero_2"
]

static func default_keybindings() -> Dictionary:
	return {
		"clowder_start_wave": KEY_SPACE,
		"clowder_speed_1": KEY_1,
		"clowder_speed_2": KEY_2,
		"clowder_speed_3": KEY_3,
		"clowder_cat_1": KEY_Z,
		"clowder_cat_2": KEY_X,
		"clowder_cat_3": KEY_C,
		"clowder_cat_4": KEY_V,
		"clowder_upgrade": KEY_U,
		"clowder_sell": KEY_BACKSPACE,
		"clowder_hero_1": KEY_Q,
		"clowder_hero_2": KEY_E
	}

static func normalize_colorblind_mode(mode: String) -> String:
	var m := mode.to_lower()
	return m if m in VALID_COLORBLIND_MODES else "none"

static func get_coat_color(coat_id: String, mode: String = "none") -> Color:
	var m := normalize_colorblind_mode(mode)
	var pal: Dictionary = COLORBLIND_PALETTES.get(m, DEFAULT_COAT_COLORS)
	return pal.get(coat_id.to_lower(), Color("d85b4a"))

static func get_immunity_pattern(coat_id: String) -> Dictionary:
	return IMMUNITY_PATTERNS.get(coat_id.to_lower(), {})

static func clamp_ui_scale(pct: int) -> int:
	return clampi(pct, 80, 150)

static func ui_scale_factor(pct: int) -> float:
	return float(clamp_ui_scale(pct)) / 100.0

static func draw_immunity_pattern(canvas: CanvasItem, pos: Vector2, coat_id: String, radius: float, colorblind_mode: String = "none") -> void:
	var info := get_immunity_pattern(coat_id)
	if info.is_empty():
		return
	var col := get_coat_color(coat_id, colorblind_mode)
	var outline := Color(0.08, 0.08, 0.10, 0.90) if colorblind_mode != "none" else Color(0.15, 0.12, 0.10, 0.72)
	var fg := Color(1.0, 1.0, 1.0, 0.92) if colorblind_mode != "none" else Color(col.lightened(0.45), 0.85)
	var pat := str(info.get("pattern", ""))
	var r := maxf(radius, 8.0)

	match pat:
		"crosshatch":
			# Iron: metallic crosshatch X + shield rim
			canvas.draw_arc(pos, r + 2.0, 0.0, TAU, 16, outline, 2.5)
			canvas.draw_line(pos + Vector2(-5, -5), pos + Vector2(5, 5), fg, 1.6)
			canvas.draw_line(pos + Vector2(5, -5), pos + Vector2(-5, 5), fg, 1.6)
		"diagonal":
			# Soot: triple diagonal slash bars
			canvas.draw_line(pos + Vector2(-6, 4), pos + Vector2(2, -4), fg, 1.5)
			canvas.draw_line(pos + Vector2(-2, 6), pos + Vector2(6, -2), fg, 1.5)
		"dots":
			# Frost: 6-point snowflake / dotted ring
			for k in range(6):
				var ang := float(k) * TAU / 6.0
				canvas.draw_circle(pos + Vector2(cos(ang), sin(ang)) * (r + 1.5), 1.8, fg)
		"diamond":
			# Ink: crisp diamond sigil above mouse
			var dc := pos + Vector2(0, -r - 3.0)
			var pts := PackedVector2Array([
				dc + Vector2(0, -5), dc + Vector2(5, 0), dc + Vector2(0, 5), dc + Vector2(-5, 0)
			])
			canvas.draw_colored_polygon(pts, fg)
			canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), outline, 1.2)
		"double_ring":
			# Prism: concentric double ring
			canvas.draw_arc(pos, r + 1.0, 0.0, TAU, 16, fg, 1.5)
			canvas.draw_arc(pos, r + 4.0, 0.0, TAU, 16, outline, 1.5)
		"square":
			# Marble: stone square bracket
			var rect := Rect2(pos - Vector2(r * 0.7, r * 0.7), Vector2(r * 1.4, r * 1.4))
			canvas.draw_rect(rect, outline, false, 2.2)
			canvas.draw_rect(rect.grow(-1.0), fg, false, 1.2)

static func merge_keybindings(saved: Dictionary) -> Dictionary:
	var out := default_keybindings()
	for action in out.keys():
		if saved.has(action):
			var kc := int(saved[action])
			if kc > 0:
				out[action] = kc
	return out

static func apply_keybindings(saved: Dictionary) -> Dictionary:
	var merged := merge_keybindings(saved)
	for action in merged.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var ev := InputEventKey.new()
		ev.keycode = int(merged[action])
		ev.physical_keycode = int(merged[action])
		InputMap.action_add_event(action, ev)
	return merged

static func rebind_action(saved: Dictionary, action: String, new_keycode: int) -> Dictionary:
	var merged := merge_keybindings(saved)
	if not merged.has(action) or new_keycode <= 0:
		return merged
	var prev_key := int(merged[action])
	# If another action already uses new_keycode, swap keys so no action is left unbound
	for other in merged.keys():
		if other != action and int(merged[other]) == new_keycode:
			merged[other] = prev_key
			break
	merged[action] = new_keycode
	apply_keybindings(merged)
	return merged

static func keycode_label(keycode: int) -> String:
	var s := OS.get_keycode_string(keycode)
	return s if not s.is_empty() else "Key %d" % keycode
