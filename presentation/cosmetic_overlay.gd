# Clowder: Alley Siege - Procedural Cosmetic Overlays, Map Themes & Trail Palettes
# Renders stat-neutral hats, collars, skins, pedestals, and map theme palettes on top of existing art.
class_name CosmeticOverlay
extends RefCounted

static var _tex_cache: Dictionary = {}

static func _get_cosmetic_tex(item_id: String) -> Texture2D:
	if item_id.is_empty():
		return null
	if _tex_cache.has(item_id):
		return _tex_cache[item_id]
	var path := "res://presentation/art/cosmetics/%s.png" % item_id
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			tex = res
	_tex_cache[item_id] = tex
	return tex


static func slot_and_target_for_item(item: Dictionary) -> Dictionary:
	var item_id := str(item.get("id", ""))
	var cat := str(item.get("category", ""))
	var target_cat := str(item.get("target_cat", ""))
	if target_cat.is_empty():
		if item_id.begins_with("pip_"): target_cat = "pip"
		elif item_id.begins_with("nibs_"): target_cat = "nibs"
		elif item_id.begins_with("mittens_"): target_cat = "mittens"
		elif item_id.begins_with("duchess_"): target_cat = "duchess"
		elif item_id.begins_with("baron_"): target_cat = "baron"
		elif item_id.begins_with("pebble_"): target_cat = "pebble"
		elif item_id.begins_with("sable_"): target_cat = "sable"
		elif item_id.begins_with("goldie_"): target_cat = "goldie"
		elif item_id.begins_with("bub_"): target_cat = "bub"
		elif item_id.begins_with("honey_"): target_cat = "honey"

	match cat:
		"hat":
			return {"slot": "hat", "target_cat": target_cat if not target_cat.is_empty() else "_all"}
		"skin_accessory":
			return {"slot": "collar", "target_cat": target_cat if not target_cat.is_empty() else "_all"}
		"mythic_skin", "hero_skin", "dye":
			return {"slot": "skin", "target_cat": target_cat if not target_cat.is_empty() else "_all"}
		"base":
			return {"slot": "base", "target_cat": target_cat if not target_cat.is_empty() else "_all"}
		"trail":
			return {"slot": "trail", "target_cat": ""}
		"frame":
			return {"slot": "frame", "target_cat": ""}
		"map_theme":
			return {"slot": "map_theme", "target_cat": ""}
		"flair":
			return {"slot": "flair", "target_cat": ""}
		"title":
			return {"slot": "title", "target_cat": ""}
		"vfx":
			return {"slot": "vfx", "target_cat": ""}
		"banner":
			return {"slot": "banner", "target_cat": ""}
		_:
			return {"slot": "flair", "target_cat": ""}

static func resolve_cat_slots(equipped_cosmetics: Dictionary, cat_id: String) -> Dictionary:
	var cats: Dictionary = equipped_cosmetics.get("cats", {})
	var all_slots: Dictionary = cats.get("_all", {}) if cats.get("_all", {}) is Dictionary else {}
	var cat_slots: Dictionary = cats.get(cat_id, {}) if cats.get(cat_id, {}) is Dictionary else {}
	var out := {}
	for slot in ["hat", "collar", "skin", "base"]:
		var specific := str(cat_slots.get(slot, ""))
		var shared := str(all_slots.get(slot, ""))
		out[slot] = specific if not specific.is_empty() else shared
	return out

static func get_skin_tint(skin_id: String) -> Color:
	match skin_id:
		"pip_golden_dandy": return Color(1.0, 0.93, 0.68, 1.0)
		"duchess_bazaar_empress": return Color(1.0, 0.88, 0.78, 1.0)
		"baron_storm_captain": return Color(0.82, 0.90, 1.0, 1.0)
		"pebble_zen_keeper": return Color(0.88, 1.0, 0.92, 1.0)
		"sable_velvet_phantom": return Color(0.84, 0.76, 1.0, 1.0)
		"goldie_imperial_banker": return Color(1.0, 0.92, 0.58, 1.0)
		"bub_alchemist_monarch": return Color(0.82, 1.0, 0.74, 1.0)
		"mittens_winter_coat": return Color(0.86, 0.95, 1.0, 1.0)
		"duchess_ember_eyes": return Color(1.0, 0.86, 0.80, 1.0)
		"plain_dye_calico": return Color(1.0, 0.94, 0.86, 1.0)
		"plain_dye_tuxedo": return Color(0.88, 0.89, 0.94, 1.0)
		"plain_dye_tabby": return Color(0.98, 0.88, 0.74, 1.0)
		_: return Color.WHITE

static func draw_base_overlay(canvas: CanvasItem, pos: Vector2, radius: float, base_id: String, anim_time: float = 0.0) -> void:
	if base_id.is_empty():
		return
	var base_pos := pos + Vector2(0, radius * 0.42)
	var base_tex := _get_cosmetic_tex(base_id)
	if base_tex != null:
		var pulse := 1.0 + (sin(anim_time * 3.0) * 0.04 if base_id == "base_golden_lotus" else 0.0)
		var bw := radius * 2.15 * pulse
		var bh := radius * 1.42 * pulse
		canvas.draw_texture_rect(base_tex, Rect2(base_pos - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh)), false)
		return
	match base_id:
		"base_velvet_cushion":
			canvas.draw_circle(base_pos, radius * 0.88, Color(0.55, 0.12, 0.22, 0.92))
			canvas.draw_arc(base_pos, radius * 0.88, 0.0, TAU, 24, Color(0.96, 0.80, 0.34, 0.95), 2.5)
		"base_marble_plinth":
			var rect := Rect2(base_pos - Vector2(radius * 0.95, radius * 0.36), Vector2(radius * 1.9, radius * 0.72))
			canvas.draw_rect(rect, Color(0.88, 0.87, 0.84, 0.94))
			canvas.draw_rect(rect, Color(0.62, 0.60, 0.56, 0.95), false, 2.0)
			canvas.draw_line(rect.position + Vector2(3, 3), rect.position + Vector2(rect.size.x - 3, 3), Color(1, 1, 1, 0.65), 1.5)
		"base_golden_lotus":
			var pulse := 1.0 + sin(anim_time * 3.0) * 0.05
			for i in range(8):
				var ang := float(i) * TAU / 8.0 + anim_time * 0.25
				var petal := base_pos + Vector2(cos(ang), sin(ang) * 0.55) * (radius * 0.82 * pulse)
				canvas.draw_circle(petal, radius * 0.26, Color(0.98, 0.82, 0.28, 0.85))
			canvas.draw_circle(base_pos, radius * 0.58, Color(1.0, 0.92, 0.56, 0.92))

static func draw_cat_overlays(canvas: CanvasItem, pos: Vector2, radius: float, slots: Dictionary, anim_time: float = 0.0) -> void:
	var collar_id := str(slots.get("collar", ""))
	var hat_id := str(slots.get("hat", ""))
	var skin_id := str(slots.get("skin", ""))
	var bob := sin(anim_time * 4.0) * 1.5

	# Mythic / Hero skin raster crest + ambient shimmer ring
	if not skin_id.is_empty():
		var skin_tex := _get_cosmetic_tex(skin_id)
		if skin_tex != null:
			var crest_sz := radius * 0.62
			var crest_pos := pos + Vector2(radius * 0.46, -radius * 0.46 + bob * 0.5)
			canvas.draw_texture_rect(skin_tex, Rect2(crest_pos - Vector2(crest_sz * 0.5, crest_sz * 0.5), Vector2(crest_sz, crest_sz)), false)
	if skin_id in ["pip_golden_dandy", "duchess_bazaar_empress", "baron_storm_captain", "pebble_zen_keeper", "sable_velvet_phantom", "goldie_imperial_banker", "bub_alchemist_monarch"]:
		var shimmer := 0.35 + 0.20 * sin(anim_time * 3.5)
		canvas.draw_arc(pos, radius * 1.04, 0.0, TAU, 28, Color(1.0, 0.88, 0.38, shimmer), 2.0)

	# Collar / scarf overlay (raster with procedural fallback)
	if not collar_id.is_empty():
		var neck := pos + Vector2(0, radius * 0.14)
		var collar_tex := _get_cosmetic_tex(collar_id)
		if collar_tex != null:
			var cw := radius * 1.45
			var ch := radius * 1.45
			canvas.draw_texture_rect(collar_tex, Rect2(neck - Vector2(cw * 0.5, ch * 0.45), Vector2(cw, ch)), false)
		else:
			match collar_id:
				"pip_red_collar":
					canvas.draw_line(neck + Vector2(-radius * 0.55, 0), neck + Vector2(radius * 0.55, 0), Color(0.86, 0.14, 0.18), 4.5)
					canvas.draw_circle(neck + Vector2(0, 3), 3.6, Color(1.0, 0.86, 0.25))
				"nibs_striped_scarf":
					canvas.draw_line(neck + Vector2(-radius * 0.62, 0), neck + Vector2(radius * 0.62, 0), Color(0.18, 0.45, 0.78), 5.0)
					canvas.draw_line(neck + Vector2(-radius * 0.28, -2), neck + Vector2(-radius * 0.28, 3), Color(0.98, 0.92, 0.74), 2.2)
					canvas.draw_line(neck + Vector2(radius * 0.22, -2), neck + Vector2(radius * 0.22, 3), Color(0.98, 0.92, 0.74), 2.2)
					canvas.draw_line(neck + Vector2(radius * 0.35, 1), neck + Vector2(radius * 0.58, radius * 0.42), Color(0.18, 0.45, 0.78), 4.0)
				_:
					canvas.draw_line(neck + Vector2(-radius * 0.5, 0), neck + Vector2(radius * 0.5, 0), Color(0.92, 0.72, 0.25), 3.5)

	# Hat overlay (raster with procedural fallback)
	if not hat_id.is_empty():
		var head := pos + Vector2(0, -radius * 0.82 + bob)
		var hat_tex := _get_cosmetic_tex(hat_id)
		if hat_tex != null:
			var hs := clampf(radius * 1.15, 22.0, 38.0)
			canvas.draw_texture_rect(hat_tex, Rect2(head - Vector2(hs * 0.5, hs * 0.62), Vector2(hs, hs)), false)
			return
		match hat_id:
			"hat_crown_yarn", "hat_crown_milestone":
				var pts := PackedVector2Array([
					head + Vector2(-10, 4),
					head + Vector2(-11, -7),
					head + Vector2(-4, -2),
					head + Vector2(0, -10),
					head + Vector2(4, -2),
					head + Vector2(11, -7),
					head + Vector2(10, 4)
				])
				canvas.draw_colored_polygon(pts, Color(1.0, 0.84, 0.22))
				canvas.draw_polyline(pts, Color(0.55, 0.36, 0.06), 1.5, true)
				canvas.draw_circle(head + Vector2(0, -2), 2.2, Color(0.90, 0.20, 0.28))
			"hat_tricorne":
				var pts := PackedVector2Array([
					head + Vector2(-14, 4),
					head + Vector2(0, -10),
					head + Vector2(14, 4)
				])
				canvas.draw_colored_polygon(pts, Color(0.16, 0.20, 0.30))
				canvas.draw_line(head + Vector2(-14, 4), head + Vector2(14, 4), Color(0.96, 0.82, 0.30), 2.2)
			"hat_royal_beret":
				canvas.draw_circle(head + Vector2(-1, -2), 10.0, Color(0.62, 0.14, 0.28))
				canvas.draw_line(head + Vector2(-10, 4), head + Vector2(10, 4), Color(0.96, 0.82, 0.32), 2.0)
				canvas.draw_line(head + Vector2(6, -6), head + Vector2(14, -13), Color(0.98, 0.94, 0.82), 2.4)
			"hat_wizard_astral":
				var pts := PackedVector2Array([
					head + Vector2(-13, 4),
					head + Vector2(1, -15),
					head + Vector2(13, 4)
				])
				canvas.draw_colored_polygon(pts, Color(0.24, 0.18, 0.56))
				canvas.draw_line(head + Vector2(-15, 4), head + Vector2(15, 4), Color(0.32, 0.24, 0.68), 3.0)
				canvas.draw_circle(head + Vector2(0, -4), 2.0, Color(1.0, 0.92, 0.42))
			"hat_winter_beanie":
				canvas.draw_circle(head + Vector2(0, -1), 9.5, Color(0.76, 0.20, 0.22))
				canvas.draw_line(head + Vector2(-10, 4), head + Vector2(10, 4), Color(0.96, 0.96, 0.98), 4.0)
				canvas.draw_circle(head + Vector2(0, -11), 3.8, Color(0.96, 0.96, 0.98))
			"hat_festive_santa_cap":
				canvas.draw_colored_polygon(PackedVector2Array([head + Vector2(-10, 4), head + Vector2(0, -13), head + Vector2(10, 4)]), Color(0.82, 0.16, 0.18))
				canvas.draw_line(head + Vector2(-11, 4), head + Vector2(11, 4), Color(0.98, 0.96, 0.92), 4.0)
				canvas.draw_circle(head + Vector2(8, -8), 3.5, Color(1.0, 0.85, 0.32))
			"hat_lantern_cap":
				canvas.draw_rect(Rect2(head + Vector2(-10, -5), Vector2(20, 9)), Color(0.84, 0.24, 0.16))
				canvas.draw_rect(Rect2(head + Vector2(-10, -5), Vector2(20, 9)), Color(1.0, 0.84, 0.28), false, 1.8)
				canvas.draw_circle(head + Vector2(0, -7), 2.5, Color(1.0, 0.84, 0.28))
			"hat_floral_diadem":
				canvas.draw_arc(head + Vector2(0, 3), 10.0, PI, TAU, 16, Color(0.32, 0.68, 0.34), 2.4)
				canvas.draw_circle(head + Vector2(-7, -2), 2.8, Color(1.0, 0.62, 0.78))
				canvas.draw_circle(head + Vector2(0, -6), 3.2, Color(1.0, 0.90, 0.38))
				canvas.draw_circle(head + Vector2(7, -2), 2.8, Color(0.78, 0.64, 1.0))
			_:
				canvas.draw_circle(head + Vector2(0, -3), 7.5, Color(0.96, 0.82, 0.30))

static func get_map_theme_palette(theme_id: String) -> Dictionary:
	match theme_id:
		"new_year_lantern":
			return {
				"tint": Color(0.76, 0.86, 1.0, 0.18),
				"ambient": "new_year_lantern",
				"accent": Color(1.0, 0.84, 0.36)
			}
		"theme_winter_rooftops":
			return {
				"tint": Color(0.78, 0.88, 1.0, 0.22),
				"ambient": "snow",
				"accent": Color(0.82, 0.92, 1.0)
			}
		"theme_night_lanterns":
			return {
				"tint": Color(0.12, 0.10, 0.24, 0.28),
				"ambient": "lanterns",
				"accent": Color(1.0, 0.76, 0.32)
			}
		"theme_royal_garden":
			return {
				"tint": Color(0.30, 0.62, 0.36, 0.16),
				"ambient": "petals",
				"accent": Color(1.0, 0.74, 0.84)
			}
		_:
			return {}

static func get_trail_color(trail_id: String, fallback: Color) -> Color:
	match trail_id:
		"trail_starlight": return Color(0.98, 0.90, 0.45)
		"trail_aurora": return Color(0.42, 0.96, 0.78)
		"trail_yarn": return Color(0.98, 0.56, 0.72)
		"trail_fishbones": return Color(0.76, 0.90, 0.98)
		"trail_frost_comet": return Color(0.68, 0.92, 1.0)
		"trail_lantern_sparks": return Color(1.0, 0.68, 0.24)
		_: return fallback
