class_name DeckLayoutProfile
extends RefCounted

const PROFILE_AUTO: String = "auto"
const PROFILE_DESKTOP: String = "desktop"
const PROFILE_STEAM_DECK: String = "steam_deck"
const PROFILE_HANDHELD_COMPACT: String = "handheld_compact"

const VALID_PROFILES: Array[String] = [PROFILE_AUTO, PROFILE_DESKTOP, PROFILE_STEAM_DECK, PROFILE_HANDHELD_COMPACT]
const VALID_FPS_CAPS: Array[int] = [0, 30, 60]


static func detect_profile(viewport_size: Vector2i, override_mode: String = PROFILE_AUTO) -> String:
	if override_mode != PROFILE_AUTO and override_mode in VALID_PROFILES:
		return override_mode
	var w: int = maxi(1, viewport_size.x)
	var h: int = maxi(1, viewport_size.y)
	var aspect: float = float(w) / float(h)
	# Exact Steam Deck 1280x800 or 16:10 handheld/compact display (aspect ~1.60, height <= 900)
	if (w == 1280 and h == 800) or (aspect >= 1.55 and aspect <= 1.65 and h <= 900):
		return PROFILE_STEAM_DECK
	if h <= 720 and w <= 1280:
		return PROFILE_HANDHELD_COMPACT
	return PROFILE_DESKTOP


static func get_metrics(profile: String) -> Dictionary:
	match profile:
		PROFILE_STEAM_DECK:
			return {
				"profile": PROFILE_STEAM_DECK,
				"font_scale": 1.25,
				"min_button_height": 48,
				"hud_margin": 14,
				"bottom_bar_height": 96,
				"steam_input_prompts": true,
				"prompts": {
					"confirm": "A",
					"cancel": "B",
					"undo": "X",
					"upgrade": "Y",
					"speed": "RB",
					"pause": "Menu",
					"photo": "L4"
				}
			}
		PROFILE_HANDHELD_COMPACT:
			return {
				"profile": PROFILE_HANDHELD_COMPACT,
				"font_scale": 1.18,
				"min_button_height": 44,
				"hud_margin": 10,
				"bottom_bar_height": 88,
				"steam_input_prompts": true,
				"prompts": {
					"confirm": "A",
					"cancel": "B",
					"undo": "X",
					"upgrade": "Y",
					"speed": "RB",
					"pause": "Menu",
					"photo": "L4"
				}
			}
		_:
			return {
				"profile": PROFILE_DESKTOP,
				"font_scale": 1.0,
				"min_button_height": 34,
				"hud_margin": 10,
				"bottom_bar_height": 76,
				"steam_input_prompts": false,
				"prompts": {
					"confirm": "Click",
					"cancel": "Esc",
					"undo": "Ctrl+Z",
					"upgrade": "U",
					"speed": "Space",
					"pause": "P",
					"photo": "F12"
				}
			}


static func default_power_settings() -> Dictionary:
	return {
		"layout_profile": PROFILE_AUTO,
		"pause_on_focus_loss": true,
		"fps_cap": 60,
		"battery_saver": false
	}


static func compute_effective_fps_cap(settings: Dictionary) -> int:
	if bool(settings.get("battery_saver", false)):
		return 30
	var cap := int(settings.get("fps_cap", 60))
	return cap if cap in VALID_FPS_CAPS else 60


static func apply_power_settings(settings: Dictionary) -> int:
	var eff_fps := compute_effective_fps_cap(settings)
	Engine.max_fps = eff_fps
	return eff_fps
