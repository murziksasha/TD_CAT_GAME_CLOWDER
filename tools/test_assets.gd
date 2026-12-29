# Headless Asset Loading Verification Suite for Clowder: Alley Siege
extends SceneTree

var _failed: int = 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		printerr("[FAIL] ", msg)
		_failed += 1
	else:
		print("[PASS] ", msg)

func _init() -> void:
	print("=== Asset Loading Suite ===")

	# 1. Honey portrait & 10-frame animated sprite sheet
	var honey_portrait = load("res://presentation/art/cats/honey.png")
	_assert(honey_portrait is Texture2D, "honey.png loads as Texture2D")
	if honey_portrait is Texture2D:
		var psize: Vector2 = honey_portrait.get_size()
		_assert(int(psize.x) == 168 and int(psize.y) == 245, "honey.png dimensions are 168x245 (got %dx%d)" % [int(psize.x), int(psize.y)])

	var honey_sheet = load("res://presentation/art/cats/honey_sheet.png")
	_assert(honey_sheet is Texture2D, "honey_sheet.png loads as Texture2D")
	if honey_sheet is Texture2D:
		var ssize: Vector2 = honey_sheet.get_size()
		var frames: int = int(ssize.x) / maxi(1, int(ssize.y))
		_assert(int(ssize.x) == 1280 and int(ssize.y) == 128 and frames == 10, "honey_sheet.png is 1280x128 with 10 frames (got %dx%d, %d frames)" % [int(ssize.x), int(ssize.y), frames])

	# 1b. Round 4 cats & hero portraits + 10-frame animated sprite sheets
	for r4_id in ["cinder", "vesper", "clover"]:
		var p_tex = load("res://presentation/art/cats/%s.png" % r4_id)
		_assert(p_tex is Texture2D and int(p_tex.get_size().x) == 168 and int(p_tex.get_size().y) == 245, "%s.png portrait is 168x245" % r4_id)
		var s_tex = load("res://presentation/art/cats/%s_sheet.png" % r4_id)
		_assert(s_tex is Texture2D and int(s_tex.get_size().x) == 1280 and int(s_tex.get_size().y) == 128, "%s_sheet.png is 1280x128 (10 frames)" % r4_id)

	# 2. Cosmetic raster sprites
	var expected_cosmetics := [
		"hat_crown_yarn", "hat_crown_milestone", "hat_tricorne", "hat_royal_beret",
		"hat_wizard_astral", "hat_winter_beanie", "hat_lantern_cap", "hat_floral_diadem",
		"pip_red_collar", "nibs_striped_scarf",
		"base_velvet_cushion", "base_marble_plinth", "base_golden_lotus",
		"pip_golden_dandy", "duchess_bazaar_empress", "baron_storm_captain",
		"pebble_zen_keeper", "sable_velvet_phantom", "goldie_imperial_banker",
		"bub_alchemist_monarch", "mittens_winter_coat", "duchess_ember_eyes"
	]
	var cosm_ok := 0
	for cid in expected_cosmetics:
		var p := "res://presentation/art/cosmetics/%s.png" % cid
		var t = load(p)
		if t is Texture2D and t.get_size().x > 0:
			cosm_ok += 1
		else:
			printerr("[FAIL] Missing/invalid cosmetic texture: ", p)
			_failed += 1
	_assert(cosm_ok == expected_cosmetics.size(), "All %d cosmetic raster textures loaded" % expected_cosmetics.size())

	# 3. Mouse role badges
	var expected_badges := ["healer", "banner", "shield", "golden_courier"]
	var badge_ok := 0
	for role in expected_badges:
		var bp := "res://presentation/art/badges/badge_%s.png" % role
		var bt = load(bp)
		if bt is Texture2D and bt.get_size().x > 0:
			badge_ok += 1
		else:
			printerr("[FAIL] Missing/invalid badge texture: ", bp)
			_failed += 1
	_assert(badge_ok == expected_badges.size(), "All %d mouse role badge textures loaded" % expected_badges.size())

	if _failed > 0:
		printerr("=== ASSET SUITE FAILED (%d failures) ===" % _failed)
		quit(1)
	else:
		print("=== ASSET SUITE PASSED ===")
		quit(0)
