class_name Round6Art
extends RefCounted

## Art registry for the Round 6 screens (Expeditions deckbuilder and Cat Yard).
## Maps card types to painted frames, relic IDs to 64x64 icons, Cat Yard building
## IDs to 96x96 sprites, and card art windows to cat portraits / icons.
## Every lookup is cached. When a PNG is missing a code-drawn fallback texture is
## returned instead, so callers always get a non-null Texture2D.

const ROUND6_DIR: String = "res://presentation/art/round6/"
const CATS_DIR: String = "res://presentation/art/cats/"

const CARD_TYPES: Array[String] = ["cat", "spell", "building"]

## Expedition building cards reuse Cat Yard paintings where the theme fits.
const CARD_BUILDING_ART: Dictionary = {
	"scratching_post": "bld_scratching_post",
	"milk_bowl": "bld_milk_bowl",
	"watchtower": "bld_watchtower",
	"fish_stall": "yard_fish_pond",
	"lantern_post": "yard_lantern_tree",
	"catnip_planter": "yard_cushions",
}

## Spell cards reuse relic paintings where the theme fits.
const CARD_SPELL_ART: Dictionary = {
	"card_spell_catnip_surge": "catnip_pouch",
	"card_spell_yarn_snare": "yarn_spool",
	"card_spell_tin_can": "tin_kettle",
	"card_spell_bell_toll": "brass_bell",
	"card_spell_sunbeam": "astral_lens",
	"card_spell_pepper_puff": "ember_charm",
}

static var _cache: Dictionary = {}
static var _fallback_keys: Dictionary = {}


static func _load_png(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			tex = res
	elif FileAccess.file_exists(path):
		# Not imported yet (e.g. freshly copied file): read the PNG directly.
		var img := Image.new()
		if img.load(path) == OK:
			tex = ImageTexture.create_from_image(img)
	_cache[path] = tex
	return tex


static func _fallback(key: String, maker: Callable) -> Texture2D:
	var ck := "fallback:" + key
	if not _cache.has(ck):
		_cache[ck] = maker.call()
	_fallback_keys[key] = true
	return _cache[ck]


# ---------------------------------------------------------------- card frames

static func frame_path(card_type: String) -> String:
	var t := card_type if card_type in CARD_TYPES else "cat"
	return ROUND6_DIR + "card_frame_%s.png" % t


static func has_card_frame(card_type: String) -> bool:
	return _load_png(frame_path(card_type)) != null


static func card_frame(card_type: String) -> Texture2D:
	var tex := _load_png(frame_path(card_type))
	if tex != null:
		return tex
	var t := card_type
	return _fallback("frame:" + t, func(): return _draw_frame_fallback(t))


# ---------------------------------------------------------------- relics

static func relic_path(relic_id: String) -> String:
	return ROUND6_DIR + "relic_%s.png" % relic_id


static func has_relic_art(relic_id: String) -> bool:
	return _load_png(relic_path(relic_id)) != null


static func relic_texture(relic_id: String) -> Texture2D:
	var tex := _load_png(relic_path(relic_id))
	if tex != null:
		return tex
	return _fallback("relic:" + relic_id, func(): return _draw_relic_fallback(relic_id))


# ---------------------------------------------------------------- yard buildings

static func building_path(building_id: String) -> String:
	return ROUND6_DIR + "yard_%s.png" % building_id


static func has_building_art(building_id: String) -> bool:
	return _load_png(building_path(building_id)) != null


static func building_texture(building_id: String) -> Texture2D:
	var tex := _load_png(building_path(building_id))
	if tex != null:
		return tex
	return _fallback("building:" + building_id, func(): return _draw_building_fallback(building_id))


## "painted" when the yard sprite exists, otherwise "fallback".
static func building_resolution(building_id: String) -> String:
	return "painted" if has_building_art(building_id) else "fallback"


# ---------------------------------------------------------------- route nodes, cost icons

const NODE_TYPES: Array[String] = ["fight", "elite", "shop", "campfire", "event", "boss"]
const KIBBLE_ICON_PATH: String = "res://presentation/art/ui/icon_bowl.png"


static func node_icon_path(node_type: String) -> String:
	return ROUND6_DIR + "node_%s.png" % node_type


static func has_node_icon(node_type: String) -> bool:
	return _load_png(node_icon_path(node_type)) != null


static func node_icon(node_type: String) -> Texture2D:
	var tex := _load_png(node_icon_path(node_type))
	if tex != null:
		return tex
	return _fallback("node:" + node_type, func(): return _draw_relic_fallback(node_type))


## The game's existing kibble bowl icon (presentation/art/ui/icon_bowl.png).
static func kibble_icon() -> Texture2D:
	var tex := _load_png(KIBBLE_ICON_PATH)
	if tex != null:
		return tex
	return _fallback("kibble", func(): return _draw_relic_fallback("kibble"))


static func energy_icon() -> Texture2D:
	var tex := _load_png(ROUND6_DIR + "icon_energy.png")
	if tex != null:
		return tex
	return _fallback("energy", func(): return _draw_relic_fallback("energy"))


## Resolution of the art shown in an expedition building card window.
static func card_building_resolution(building_id: String) -> String:
	if CARD_BUILDING_ART.has(building_id):
		var tex := _load_png(ROUND6_DIR + str(CARD_BUILDING_ART[building_id]) + ".png")
		if tex != null:
			return "painted"
	return "fallback"


# ---------------------------------------------------------------- card art window

static func cat_portrait_path(cat_id: String) -> String:
	return CATS_DIR + "%s.png" % cat_id


static func has_cat_portrait(cat_id: String) -> bool:
	return not cat_id.is_empty() and _load_png(cat_portrait_path(cat_id)) != null


## Texture shown in the art window of a card. card_def is the entry from
## content/expedition/cards.json.
static func card_art(card_def: Dictionary) -> Texture2D:
	var ctype := str(card_def.get("type", "cat"))
	var cid := str(card_def.get("id", ""))
	if ctype == "cat":
		var cat_id := str(card_def.get("cat_id", ""))
		if has_cat_portrait(cat_id):
			return _load_png(cat_portrait_path(cat_id))
		return _fallback("cat:" + cat_id, func(): return _draw_cat_fallback())
	if ctype == "spell":
		if CARD_SPELL_ART.has(cid):
			var rid := str(CARD_SPELL_ART[cid])
			if has_relic_art(rid):
				return relic_texture(rid)
		return _fallback("spell:" + cid, func(): return _draw_spell_fallback())
	if ctype == "building":
		var bid := str(card_def.get("building_id", ""))
		if CARD_BUILDING_ART.has(bid):
			var yid := str(CARD_BUILDING_ART[bid])
			var tex := _load_png(ROUND6_DIR + yid + ".png")
			if tex != null:
				return tex
		return _fallback("cardbld:" + bid, func(): return _draw_building_fallback(bid))
	return _fallback("card:" + cid, func(): return _draw_spell_fallback())


static func clear_cache() -> void:
	_cache.clear()
	_fallback_keys.clear()


# ---------------------------------------------------------------- fallbacks

static func _new_img(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _fill_round_rect(img: Image, rect: Rect2i, radius: int, col: Color) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := 0
			var dy := 0
			if x < rect.position.x + radius:
				dx = rect.position.x + radius - x
			elif x >= rect.end.x - radius:
				dx = x - (rect.end.x - radius - 1)
			if y < rect.position.y + radius:
				dy = rect.position.y + radius - y
			elif y >= rect.end.y - radius:
				dy = y - (rect.end.y - radius - 1)
			if dx * dx + dy * dy <= radius * radius + radius:
				img.set_pixel(x, y, col)


static func _fill_circle(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				img.set_pixel(x, y, col)


static func _draw_frame_fallback(card_type: String) -> Texture2D:
	var border := Color(0.85, 0.55, 0.29)
	if card_type == "spell":
		border = Color(0.51, 0.38, 0.82)
	elif card_type == "building":
		border = Color(0.32, 0.66, 0.46)
	var img := _new_img(128, 176)
	_fill_round_rect(img, Rect2i(3, 3, 122, 170), 12, border)
	_fill_round_rect(img, Rect2i(7, 7, 114, 162), 10, Color(0.2, 0.15, 0.11))
	_fill_round_rect(img, Rect2i(13, 13, 102, 92), 6, Color(0.95, 0.9, 0.8))
	var panel := Color(0.9, 0.74, 0.47) if card_type != "spell" else Color(0.42, 0.27, 0.19)
	_fill_round_rect(img, Rect2i(13, 112, 102, 52), 5, panel)
	return ImageTexture.create_from_image(img)


static func _draw_relic_fallback(relic_id: String) -> Texture2D:
	var img := _new_img(64, 64)
	var hue := float(absi(relic_id.hash()) % 360) / 360.0
	_fill_circle(img, Vector2(32, 32), 27, Color(0.2, 0.15, 0.11))
	_fill_circle(img, Vector2(32, 32), 23, Color.from_hsv(hue, 0.55, 0.85))
	_fill_circle(img, Vector2(32, 32), 11, Color.from_hsv(hue, 0.35, 0.98))
	return ImageTexture.create_from_image(img)


static func _draw_building_fallback(building_id: String) -> Texture2D:
	var img := _new_img(96, 96)
	var hue := float(absi(building_id.hash()) % 360) / 360.0
	_fill_circle(img, Vector2(48, 80), 30, Color(0.1, 0.08, 0.06, 0.35))
	_fill_round_rect(img, Rect2i(20, 42, 56, 40), 5, Color(0.9, 0.82, 0.68))
	for i in range(30):
		var half := int(36.0 * float(i) / 30.0)
		for x in range(48 - half, 48 + half + 1):
			img.set_pixel(x, 16 + i, Color.from_hsv(hue, 0.55, 0.7))
	_fill_round_rect(img, Rect2i(41, 58, 14, 24), 3, Color(0.35, 0.22, 0.14))
	return ImageTexture.create_from_image(img)


static func _draw_cat_fallback() -> Texture2D:
	var img := _new_img(96, 96)
	_fill_circle(img, Vector2(48, 54), 28, Color(0.93, 0.7, 0.4))
	for sx in [-1, 1]:
		for i in range(18):
			var w := 14 - i * 14 / 18
			for x in range(-w, w + 1):
				img.set_pixel(48 + sx * 18 + x, 34 - i, Color(0.93, 0.7, 0.4))
	_fill_circle(img, Vector2(38, 52), 3.5, Color(0.2, 0.14, 0.1))
	_fill_circle(img, Vector2(58, 52), 3.5, Color(0.2, 0.14, 0.1))
	return ImageTexture.create_from_image(img)


static func _draw_spell_fallback() -> Texture2D:
	var img := _new_img(64, 64)
	_fill_circle(img, Vector2(32, 32), 24, Color(0.62, 0.45, 0.9, 0.9))
	_fill_circle(img, Vector2(32, 32), 14, Color(0.95, 0.9, 1.0))
	return ImageTexture.create_from_image(img)
