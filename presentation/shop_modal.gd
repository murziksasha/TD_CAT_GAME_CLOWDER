# Clowder: Alley Siege - Alley Shop & Royal Boutique (Collector's Vault) Modal
class_name ShopModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const CosmeticOverlay = preload("res://presentation/cosmetic_overlay.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")

signal closed
signal cosmetics_changed

var save_mgr: SimSaveManager
var current_tab: String = "regular"

var wallet_lbl: Label
var tabs_hbox: HBoxContainer
var items_vbox: VBoxContainer
var preview_panel: Control
var preview_lbl: Label
var preview_item: Dictionary = {}
var preview_time: float = 0.0

var shop_data: Dictionary = {}
var tricks_data: Dictionary = {}
var prestige_data: Dictionary = {}

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	_load_shop_content()
	_build_ui()
	_select_tab("regular")

func _process(delta: float) -> void:
	if visible and preview_panel != null:
		preview_time += delta
		preview_panel.queue_redraw()

func _load_shop_content() -> void:
	shop_data = _read_json("res://content/shop.json")
	tricks_data = _read_json("res://content/tricks.json")
	prestige_data = _read_json("res://content/prestige_shop.json")

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f = FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var text = f.get_as_text()
	f.close()
	var res = JSON.parse_string(text)
	return res if (res is Dictionary) else {}

func _build_ui() -> void:
	custom_minimum_size = Vector2(980, 620)
	offset_left = 150.0
	offset_top = 50.0
	offset_right = 1130.0
	offset_bottom = 670.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	add_child(root_vbox)

	# Header Bar
	var header_hbox := HBoxContainer.new()
	root_vbox.add_child(header_hbox)

	var title_lbl := Label.new()
	title_lbl.text = "Alley Shop & Royal Boutique"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title_lbl)

	wallet_lbl = Label.new()
	wallet_lbl.text = "0 Fishcoin | 0 Golden Bones  "
	wallet_lbl.add_theme_font_size_override("font_size", 15)
	wallet_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	header_hbox.add_child(wallet_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header_hbox.add_child(close_btn)

	root_vbox.add_child(HSeparator.new())

	# Tabs Bar
	tabs_hbox = HBoxContainer.new()
	tabs_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(tabs_hbox)

	_add_tab_button("regular", "Looks & Tricks (Fishcoin)")
	_add_tab_button("vault", "Royal Boutique (Golden Bones)")

	root_vbox.add_child(HSeparator.new())

	# Split body: scrollable list + animated preview
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(body_hbox)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_hbox.add_child(scroll)

	items_vbox = VBoxContainer.new()
	items_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(items_vbox)

	# Right animated preview card
	var prev_box := PanelContainer.new()
	prev_box.custom_minimum_size = Vector2(230, 0)
	prev_box.add_theme_stylebox_override("panel", WoodTheme.card_style(false))
	body_hbox.add_child(prev_box)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	prev_box.add_child(pv)

	var p_hdr := Label.new()
	p_hdr.text = "Live Preview"
	p_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_hdr.add_theme_font_size_override("font_size", 15)
	p_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	pv.add_child(p_hdr)

	preview_panel = Control.new()
	preview_panel.custom_minimum_size = Vector2(200, 190)
	preview_panel.draw.connect(_draw_preview_canvas)
	pv.add_child(preview_panel)

	preview_lbl = Label.new()
	preview_lbl.text = "Click Preview on any cosmetic to inspect it on a cat."
	preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_lbl.add_theme_font_size_override("font_size", 12)
	pv.add_child(preview_lbl)

func _draw_preview_canvas() -> void:
	if preview_panel == null:
		return
	var sz := preview_panel.size
	var center := sz * 0.5 + Vector2(0, 8)
	preview_panel.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.16, 0.12, 0.10, 0.92))
	preview_panel.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.65, 0.48, 0.25, 0.65), false, 2.0)

	var slots := {"hat": "", "collar": "", "skin": "", "base": ""}
	var item_id := str(preview_item.get("id", ""))
	var mapping := CosmeticOverlay.slot_and_target_for_item(preview_item)
	var slot := str(mapping.get("slot", ""))
	if slot in ["hat", "collar", "skin", "base"]:
		slots[slot] = item_id
	elif slot == "map_theme":
		var pal := CosmeticOverlay.get_map_theme_palette(item_id)
		if not pal.is_empty():
			preview_panel.draw_rect(Rect2(Vector2(6, 6), sz - Vector2(12, 12)), pal.get("tint", Color(1, 1, 1, 0.15)))
			for i in range(10):
				var px := fmod(float(i * 37) + preview_time * 18.0, sz.x - 16.0) + 8.0
				var py := fmod(float(i * 29) + preview_time * 26.0, sz.y - 16.0) + 8.0
				preview_panel.draw_circle(Vector2(px, py), 3.0, pal.get("accent", Color.WHITE))
	elif slot == "trail":
		var col := CosmeticOverlay.get_trail_color(item_id, Color(1, 0.9, 0.4))
		for i in range(6):
			var t := fmod(preview_time * 1.4 + float(i) * 0.16, 1.0)
			var p := Vector2(24.0 + t * (sz.x - 48.0), center.y + sin(t * TAU) * 20.0)
			preview_panel.draw_circle(p, 5.0 - float(i) * 0.5, Color(col.r, col.g, col.b, 0.85 - float(i) * 0.1))

	# Draw stylized cat silhouette + cosmetic overlays
	var r := 24.0
	CosmeticOverlay.draw_base_overlay(preview_panel, center, r, str(slots["base"]), preview_time)
	var tint := CosmeticOverlay.get_skin_tint(str(slots["skin"]))
	var fur := Color(0.86, 0.62, 0.36) * tint
	var bob_y := sin(preview_time * 3.0) * 2.0
	var c := center + Vector2(0, bob_y)
	preview_panel.draw_circle(c, r, fur)
	# Cat ears
	preview_panel.draw_colored_polygon(PackedVector2Array([c + Vector2(-18, -12), c + Vector2(-14, -28), c + Vector2(-4, -18)]), fur)
	preview_panel.draw_colored_polygon(PackedVector2Array([c + Vector2(18, -12), c + Vector2(14, -28), c + Vector2(4, -18)]), fur)
	# Eyes
	preview_panel.draw_circle(c + Vector2(-7, -3), 2.8, Color(0.12, 0.10, 0.08))
	preview_panel.draw_circle(c + Vector2(7, -3), 2.8, Color(0.12, 0.10, 0.08))
	CosmeticOverlay.draw_cat_overlays(preview_panel, c, r, slots, preview_time)

func _add_tab_button(tab_id: String, tab_title: String) -> void:
	var btn := Button.new()
	btn.text = tab_title
	btn.custom_minimum_size = Vector2(240, 36)
	btn.pressed.connect(func(): _select_tab(tab_id))
	tabs_hbox.add_child(btn)

func _update_wallet() -> void:
	if save_mgr != null and wallet_lbl != null:
		var eco: Dictionary = save_mgr.data.get("economy", {})
		var fish = int(eco.get("fishcoin", 0))
		var bones = int(eco.get("golden_bones", 0))
		wallet_lbl.text = "%d Fishcoin | %d Golden Bones  " % [fish, bones]

func _select_tab(tab_id: String) -> void:
	current_tab = tab_id
	_update_wallet()

	for child in items_vbox.get_children():
		items_vbox.remove_child(child)
		child.queue_free()

	if tab_id == "regular":
		_render_regular_shop()
	else:
		_render_prestige_shop()

func _render_regular_shop() -> void:
	# 1. Combat Tricks
	var trk_hdr := Label.new()
	trk_hdr.text = "Combat Tricks (Equippable Actives):"
	trk_hdr.add_theme_font_size_override("font_size", 16)
	trk_hdr.add_theme_color_override("font_color", Color(0.5, 0.9, 1.0))
	items_vbox.add_child(trk_hdr)

	var tricks: Dictionary = tricks_data.get("tricks", {})
	var t_keys = tricks.keys()
	t_keys.sort()
	for tid in t_keys:
		var t: Dictionary = tricks[tid]
		var desc = "Kibble: %d | Cooldown: %d rounds | Min Lv: %d" % [
			int(t.get("kibble_cost", 0)),
			int(t.get("cooldown_rounds", 0)),
			int(t.get("min_level", 1))
		]
		_add_item_card(tid, str(t.get("name", tid)), desc, int(t.get("price", 0)), false, false, {})

	# 2. Standard Cosmetics
	var cos_hdr := Label.new()
	cos_hdr.text = "
Cosmetic Looks, Trails & Frames (Stat-Neutral):"
	cos_hdr.add_theme_font_size_override("font_size", 16)
	cos_hdr.add_theme_color_override("font_color", Color(0.9, 0.7, 1.0))
	items_vbox.add_child(cos_hdr)

	var cosmetics: Array = shop_data.get("cosmetics", [])
	for c in cosmetics:
		_add_item_card(str(c["id"]), str(c["name"]), "Category: " + str(c.get("category", "")), int(c.get("price", 0)), false, true, c)

func _render_prestige_shop() -> void:
	var vault_hdr := Label.new()
	vault_hdr.text = "Royal Boutique — Luxury Cosmetics (Golden Bones, Direct Purchase Only):"
	vault_hdr.add_theme_font_size_override("font_size", 16)
	vault_hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	items_vbox.add_child(vault_hdr)

	var items: Array = prestige_data.get("items", [])
	for item in items:
		var cat_tag := str(item.get("category", "")).replace("_", " ").capitalize()
		var desc := "[%s] %s" % [cat_tag, str(item.get("desc", ""))]
		_add_item_card(str(item["id"]), str(item["name"]), desc, int(item.get("price", 0)), true, true, item)

func _add_item_card(item_id: String, title: String, desc: String, cost: int, is_prestige: bool, is_cosmetic: bool, raw_item: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WoodTheme.card_style(false))
	items_vbox.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = title
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6) if is_prestige else Color.WHITE)
	info_vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = desc
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.78, 0.78, 0.78))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vbox.add_child(desc_lbl)

	if is_cosmetic:
		var prev_btn := Button.new()
		prev_btn.text = "Preview"
		prev_btn.custom_minimum_size = Vector2(78, 34)
		prev_btn.pressed.connect(func():
			preview_item = raw_item
			preview_lbl.text = "%s
%s" % [title, desc]
			if preview_panel != null:
				preview_panel.queue_redraw()
		)
		hbox.add_child(prev_btn)

	var owned = save_mgr.is_item_owned(item_id) if save_mgr != null else false
	var eco: Dictionary = save_mgr.data.get("economy", {}) if save_mgr != null else {}
	var balance = int(eco.get("golden_bones" if is_prestige else "fishcoin", 0))
	var currency_lbl = "Bones" if is_prestige else "Fish"

	if owned and is_cosmetic:
		var mapping := CosmeticOverlay.slot_and_target_for_item(raw_item)
		var slot := str(mapping["slot"])
		var target_cat := str(mapping["target_cat"])
		var equipped := save_mgr.is_cosmetic_equipped(item_id, slot, target_cat)
		var eq_btn := Button.new()
		eq_btn.custom_minimum_size = Vector2(125, 34)
		eq_btn.text = "Unequip" if equipped else "Equip"
		eq_btn.add_theme_color_override("font_color", Color(0.45, 0.96, 0.55) if not equipped else Color(1.0, 0.85, 0.40))
		eq_btn.pressed.connect(func():
			var next_id := "" if equipped else item_id
			save_mgr.equip_cosmetic(next_id, slot, target_cat)
			preview_item = raw_item
			cosmetics_changed.emit()
			_select_tab(current_tab)
		)
		hbox.add_child(eq_btn)
	else:
		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(125, 34)
		if owned:
			buy_btn.text = "Owned"
			buy_btn.disabled = true
		else:
			buy_btn.text = "Buy %d %s" % [cost, currency_lbl]
			buy_btn.disabled = (balance < cost)
			buy_btn.pressed.connect(func():
				if save_mgr != null and save_mgr.buy_shop_item(item_id, cost, is_prestige):
					_select_tab(current_tab)
			)
		hbox.add_child(buy_btn)
