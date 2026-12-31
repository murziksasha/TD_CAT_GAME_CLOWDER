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

	# 4. Round 6 painted art (card frames, relic icons, Cat Yard buildings)
	var round6_expected := {
		"card_frame_building": Vector2i(128, 176), "card_frame_cat": Vector2i(128, 176), "card_frame_spell": Vector2i(128, 176),
		"relic_brass_bell": Vector2i(64, 64), "relic_crown_of_clowder": Vector2i(64, 64),
		"relic_lucky_whisker": Vector2i(64, 64), "relic_yarn_spool": Vector2i(64, 64),
		"yard_cafe": Vector2i(96, 96), "yard_cushions": Vector2i(96, 96), "yard_fish_pond": Vector2i(96, 96),
		"yard_lantern_tree": Vector2i(96, 96), "yard_royal_gazebo": Vector2i(96, 96),
		"yard_workshop": Vector2i(96, 96), "yard_yarn_fountain": Vector2i(96, 96)
	}
	var r6_ok := 0
	for r6_name in round6_expected.keys():
		var r6_path := "res://presentation/art/round6/%s.png" % r6_name
		var r6_tex = load(r6_path)
		if not (r6_tex is Texture2D):
			printerr("[FAIL] Missing/invalid Round 6 texture: ", r6_path)
			_failed += 1
			continue
		var want: Vector2i = round6_expected[r6_name]
		var got := Vector2i(r6_tex.get_size())
		var img: Image = r6_tex.get_image()
		if img == null:
			printerr("[FAIL] Round 6 texture has no image data: ", r6_path)
			_failed += 1
			continue
		if img.is_compressed():
			img.decompress()
		var has_alpha := img.detect_alpha() != Image.ALPHA_NONE
		var transparent := 0
		var opaque := 0
		var colors := {}
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c := img.get_pixel(x, y)
				if c.a < 0.05:
					transparent += 1
				if c.a > 0.95:
					opaque += 1
				if c.a > 0.05:
					colors[c.to_rgba32()] = true
		var corners_clear := img.get_pixel(0, 0).a < 0.05 and img.get_pixel(img.get_width() - 1, 0).a < 0.05 \
			and img.get_pixel(0, img.get_height() - 1).a < 0.05 and img.get_pixel(img.get_width() - 1, img.get_height() - 1).a < 0.05
		# Painted art has thousands of distinct colours; the old flat placeholders had a few dozen.
		var painted := colors.size() >= 250
		var ok: bool = got == want and has_alpha and transparent > 0 and opaque > 0 and corners_clear and painted
		if ok:
			r6_ok += 1
		else:
			printerr("[FAIL] Round 6 %s: size %s (want %s), alpha=%s, transparent=%d, opaque=%d, corners_clear=%s, colours=%d" % [r6_name, str(got), str(want), str(has_alpha), transparent, opaque, str(corners_clear), colors.size()])
			_failed += 1
	_assert(r6_ok == round6_expected.size(), "All %d Round 6 painted textures load with alpha, clear corners and expected size" % round6_expected.size())

	if _failed > 0:
		printerr("=== ASSET SUITE FAILED (%d failures) ===" % _failed)
		quit(1)
	else:
		print("=== ASSET SUITE PASSED ===")
		quit(0)
