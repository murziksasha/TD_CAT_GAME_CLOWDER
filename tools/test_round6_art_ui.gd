# Round 6 art wiring: relic icons, card frames, yard buildings, and UI smoke test
# for the Expedition and Cat Yard screens.
extends SceneTree

const Round6Art = preload("res://presentation/round6_art.gd")
const ExpeditionModal = preload("res://presentation/expedition_modal.gd")
const CatYardModal = preload("res://presentation/cat_yard_modal.gd")
const CardView = preload("res://presentation/expedition_card_view.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimCatYard = preload("res://sim/cat_yard.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

const TEST_SAVE: String = "user://test_round6_art_ui_save.json"

var _failed: int = 0
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", msg)
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}


func _alpha_info(tex: Texture2D) -> Dictionary:
	var img: Image = tex.get_image()
	if img == null:
		return {"ok": false}
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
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
	var w := img.get_width()
	var h := img.get_height()
	var corners := img.get_pixel(0, 0).a < 0.05 and img.get_pixel(w - 1, 0).a < 0.05 and img.get_pixel(0, h - 1).a < 0.05 and img.get_pixel(w - 1, h - 1).a < 0.05
	return {"ok": true, "transparent": transparent, "opaque": opaque, "corners": corners, "colors": colors.size(), "alpha": img.detect_alpha() != Image.ALPHA_NONE}


func _collect(node: Node, cls_check: Callable, out: Array) -> void:
	for c in node.get_children():
		if cls_check.call(c):
			out.append(c)
		_collect(c, cls_check, out)


func _initialize() -> void:
	print("=== Round 6 Art Wiring Suite ===")

	# 1. Every relic in content has a loadable 64x64 painted alpha texture.
	var relics: Array = _read_json("res://content/expedition/relics.json").get("relics", [])
	_assert(relics.size() == 20, "content/expedition/relics.json lists 20 relics (got %d)" % relics.size())
	var relic_ok := 0
	for r in relics:
		var rid := str(r.get("id", ""))
		var path := Round6Art.relic_path(rid)
		var tex := Round6Art.relic_texture(rid)
		var loaded := Round6Art.has_relic_art(rid)
		var size_ok: bool = tex != null and Vector2i(tex.get_size()) == Vector2i(64, 64)
		var info := _alpha_info(tex) if tex != null else {"ok": false}
		var good: bool = loaded and size_ok and bool(info.get("ok", false)) and bool(info.get("alpha", false)) \
			and int(info.get("transparent", 0)) > 0 and int(info.get("opaque", 0)) > 0 \
			and bool(info.get("corners", false)) and int(info.get("colors", 0)) >= 250
		if good:
			relic_ok += 1
		else:
			printerr("[FAIL] relic %s (%s): loaded=%s size=%s info=%s" % [rid, path, str(loaded), str(tex.get_size() if tex != null else Vector2.ZERO), str(info)])
	_assert(relic_ok == relics.size(), "All %d relic IDs have a painted 64x64 alpha texture with clear corners (%d ok)" % [relics.size(), relic_ok])

	# 2. Every card type maps to a 128x176 frame.
	var cards: Array = _read_json("res://content/expedition/cards.json").get("cards", [])
	var types := {}
	for c in cards:
		types[str(c.get("type", ""))] = true
	var frame_ok := true
	for t in types.keys():
		var ft := Round6Art.card_frame(str(t))
		if not (str(t) in Round6Art.CARD_TYPES) or not Round6Art.has_card_frame(str(t)) or ft == null or Vector2i(ft.get_size()) != Vector2i(128, 176):
			frame_ok = false
			printerr("[FAIL] card type ", t, " has no painted frame")
	_assert(frame_ok and types.size() == 3, "Every card type in content (%s) maps to a painted 128x176 frame" % str(types.keys()))
	var unknown_frame := Round6Art.card_frame("mystery")
	_assert(unknown_frame != null, "Unknown card type still resolves to a frame texture")

	# 3. Card art windows: cat cards use cat portraits, spells/buildings resolve.
	var art_ok := true
	for c in cards:
		var art := Round6Art.card_art(c)
		if art == null:
			art_ok = false
			printerr("[FAIL] card art missing for ", c.get("id", ""))
		if str(c.get("type", "")) == "cat" and not Round6Art.has_cat_portrait(str(c.get("cat_id", ""))):
			art_ok = false
			printerr("[FAIL] cat card without portrait: ", c.get("id", ""))
	_assert(art_ok, "All %d expedition cards resolve art-window textures (cat cards use cat portraits)" % cards.size())

	# 4. Every Cat Yard building resolves to painted art or an explicit fallback.
	var yard_ids: Array = []
	for b in _read_json("res://content/cat_yard.json").get("buildings", []):
		yard_ids.append(str(b.get("id", "")))
	var painted := 0
	var bld_ok := true
	for bid in yard_ids:
		var res := Round6Art.building_resolution(str(bid))
		var tex := Round6Art.building_texture(str(bid))
		if tex == null or not (res in ["painted", "fallback"]):
			bld_ok = false
		if res == "painted":
			painted += 1
			if Vector2i(tex.get_size()) != Vector2i(96, 96):
				bld_ok = false
	_assert(bld_ok and yard_ids.size() == 7, "All %d Cat Yard building IDs resolve to a texture (%d painted, rest explicit fallback)" % [yard_ids.size(), painted])
	_assert(painted == 7, "All 7 Cat Yard buildings have painted 96x96 art")
	var missing_bld := Round6Art.building_texture("no_such_building")
	_assert(missing_bld != null and Round6Art.building_resolution("no_such_building") == "fallback", "A building without art gets the code-drawn fallback texture")
	var missing_relic := Round6Art.relic_texture("no_such_relic")
	_assert(missing_relic != null and Vector2i(missing_relic.get_size()) == Vector2i(64, 64), "A relic without art gets a 64x64 code-drawn fallback")
	var cached_a := Round6Art.relic_texture("brass_bell")
	var cached_b := Round6Art.relic_texture("brass_bell")
	_assert(cached_a == cached_b, "Texture lookups are cached")

	# 5. UI smoke: Expedition screen with a sample run.
	var sm := SimSaveManager.new()
	sm.save_path_override = TEST_SAVE
	sm.load_profile()
	var loc := ClowderLocalization.new()
	loc.setup("en")

	var exp_modal := ExpeditionModal.new()
	root.add_child(exp_modal)
	exp_modal.setup(sm, loc)
	exp_modal.expedition.start_new_run(4242, 4)
	for rid in ["brass_bell", "tin_kettle", "shadow_cloak", "frost_bell"]:
		exp_modal.expedition.add_relic(rid)
	exp_modal.expedition.add_card_to_deck("card_spell_sunbeam", true)
	exp_modal.expedition.add_card_to_deck("card_bld_watchtower", false)
	exp_modal._refresh()

	var card_views: Array = []
	_collect(exp_modal, func(n): return n is CardView, card_views)
	_assert(card_views.size() == exp_modal.expedition.deck.size() and card_views.size() >= 9, "Expedition deck strip shows %d painted cards" % card_views.size())
	var cards_textured := true
	var types_seen := {}
	for cv in card_views:
		if cv.frame_rect == null or cv.frame_rect.texture == null or cv.art_rect == null or cv.art_rect.texture == null:
			cards_textured = false
		if not cv is Button or cv.focus_mode == Control.FOCUS_NONE:
			cards_textured = false
		if cv.card_name.is_empty() or cv.cost_badge == null or cv.cost_badge.text.is_empty() or cv.desc_lbl.text.is_empty():
			cards_textured = false
		types_seen[cv.card_type] = true
	_assert(cards_textured, "Every deck card has a non-null frame and art texture, a name and cost, and is a focusable Button")
	_assert(types_seen.size() == 3, "Deck strip shows cat, spell and building frames (%s)" % str(types_seen.keys()))

	var relic_icons: Array = []
	_collect(exp_modal._relic_bar, func(n): return n is Button and n.get("relic_id") != null, relic_icons)
	var relics_textured := relic_icons.size() == 4
	for rv in relic_icons:
		if rv.icon_rect == null or rv.icon_rect.texture == null or rv.tooltip_text.is_empty():
			relics_textured = false
	_assert(relics_textured, "Relic bar shows %d relic icons with non-null textures and tooltips" % relic_icons.size())

	# Hand cards during a fight.
	var fight_node := ""
	for nid in exp_modal.expedition.get_available_nodes():
		var nt := str(exp_modal.expedition.map_nodes[nid]["type"])
		if nt in ["fight", "elite", "boss"]:
			fight_node = str(nid)
			break
	if not fight_node.is_empty():
		exp_modal._on_enter_node(fight_node)
	var hand_views: Array = []
	_collect(exp_modal._cards_row, func(n): return n is CardView, hand_views)
	var hand_ok := exp_modal.expedition.in_fight and hand_views.size() == exp_modal.expedition.hand.size() and hand_views.size() > 0
	for cv in hand_views:
		if cv.frame_rect.texture == null or cv.art_rect.texture == null:
			hand_ok = false
	_assert(hand_ok, "Hand strip shows %d framed hand cards during a fight" % hand_views.size())

	# Reward choice: cards and relics.
	exp_modal.expedition.in_fight = false
	exp_modal.expedition.pending_phase = "rewards"
	exp_modal.expedition.pending_card_rewards = ["card_cat_honey", "card_spell_pepper_puff", "card_bld_milk_bowl"]
	exp_modal.expedition.pending_relic_rewards = ["golden_crumb", "merchants_ledger"]
	exp_modal._show_deck = false
	exp_modal._refresh()
	var reward_cards: Array = []
	var reward_relics: Array = []
	_collect(exp_modal._action_box, func(n): return n is CardView, reward_cards)
	_collect(exp_modal._action_box, func(n): return n is Button and n.get("relic_id") != null, reward_relics)
	var rewards_ok := reward_cards.size() == 3 and reward_relics.size() == 2
	for cv in reward_cards:
		if cv.frame_rect.texture == null or cv.art_rect.texture == null:
			rewards_ok = false
	for rv in reward_relics:
		if rv.icon_rect.texture == null:
			rewards_ok = false
	_assert(rewards_ok, "Reward choice shows %d framed reward cards and %d relic choices with icons" % [reward_cards.size(), reward_relics.size()])
	exp_modal.queue_free()

	# 6. UI smoke: Cat Yard screen with a sample save.
	var yard := SimCatYard.new()
	yard.load_catalog()
	var st := SimCatYard.default_state()
	if not (sm.data.get("economy", null) is Dictionary):
		sm.data["economy"] = {}
	sm.data["economy"]["fishcoin"] = 5000
	sm.data["economy"]["golden_bones"] = 50
	var now := int(Time.get_unix_time_from_system())
	yard.place_building(st, sm.data["economy"], "cafe", 1, 0, now - 5 * 3600)
	yard.place_building(st, sm.data["economy"], "fish_pond", 3, 1, now)
	yard.place_building(st, sm.data["economy"], "lantern_tree", 0, 2, now)
	yard.place_building(st, sm.data["economy"], "royal_gazebo", 4, 3, now)
	yard.place_building(st, sm.data["economy"], "cushions", 2, 2, now)
	st["last_collected_unix"] = now - 5 * 3600
	sm.data["cat_yard"] = st

	var ym := CatYardModal.new()
	root.add_child(ym)
	ym.setup(sm, loc)
	var sprites: Array = ym.board.get_building_sprites()
	var sprites_ok := sprites.size() == 5
	var prev_y := -1
	for s in sprites:
		if not (s is TextureRect) or s.texture == null:
			sprites_ok = false
		var cell: Vector2i = s.get_meta("cell")
		if cell.y < prev_y:
			sprites_ok = false
		prev_y = cell.y
		if bool(s.get_meta("fallback")):
			sprites_ok = false
	_assert(sprites_ok, "Cat Yard board draws %d building sprites with non-null painted textures, ordered back-to-front by row" % sprites.size())
	_assert(ym.board.cells.size() == 24, "Cat Yard board has 24 focusable cell buttons (6x4)")
	var cells_focusable := true
	for b in ym.board.cells:
		if not (b is Button) or b.focus_mode == Control.FOCUS_NONE:
			cells_focusable = false
	_assert(cells_focusable, "All yard cells are focusable Buttons (gamepad / touch)")
	var palette_ok := ym._palette_btns.size() == 7
	for bid in ym._palette_btns.keys():
		if (ym._palette_btns[bid] as Button).icon == null:
			palette_ok = false
	_assert(palette_ok, "Building palette shows 7 buttons with building icons")
	_assert(ym.board.pending_fishcoin > 0 and ym.board.pile_btn.visible, "Offline production pile indicator is visible when Fishcoin is waiting (%d FC)" % ym.board.pending_fishcoin)

	# Place on an empty tile through the cell button path.
	var before: int = (sm.data["cat_yard"]["placements"] as Array).size()
	ym.selected_building = "workshop"
	ym._on_cell_pressed(5, 0)
	_assert((sm.data["cat_yard"]["placements"] as Array).size() == before + 1, "Clicking an empty tile places the selected building")
	# Click a building: opens detail with upgrade/remove.
	ym._on_cell_pressed(1, 0)
	_assert(ym.inspected_cell == Vector2i(1, 0) and ym._upgrade_btn.visible and ym._remove_btn.visible and ym._detail_icon.texture != null, "Clicking a building opens its info with upgrade and remove options")
	var lvl_before := int(yard.get_building_at(sm.data["cat_yard"], 1, 0).get("level", 1))
	ym._on_upgrade()
	_assert(int(yard.get_building_at(sm.data["cat_yard"], 1, 0).get("level", 1)) == lvl_before + 1, "Upgrade button raises the building level")
	ym._on_remove()
	_assert(yard.get_building_at(sm.data["cat_yard"], 1, 0).is_empty(), "Remove button removes the building")
	var pend_before: int = ym.board.pending_fishcoin
	ym.board.pile_pressed.emit()
	_assert(pend_before > 0 and ym.board.pending_fishcoin == 0, "Clicking the offline pile collects the pending Fishcoin")
	ym.queue_free()

	for p in [TEST_SAVE, TEST_SAVE + ".bak", TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if _failed > 0:
		printerr("=== ROUND 6 ART WIRING SUITE FAILED (%d failures, %d passed) ===" % [_failed, _passed])
		quit(1)
	else:
		print("=== ROUND 6 ART WIRING SUITE PASSED (%d checks) ===" % _passed)
		quit(0)
