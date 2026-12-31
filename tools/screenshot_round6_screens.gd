# Renders the Expedition and Cat Yard screens to PNG (run with a real renderer,
# e.g. xvfb-run godot --path . --rendering-driver opengl3 --script tools/screenshot_round6_screens.gd).
# Output dir: ROUND6_SHOT_DIR env var, default /workspace.
extends SceneTree

const ExpeditionModal = preload("res://presentation/expedition_modal.gd")
const CatYardModal = preload("res://presentation/cat_yard_modal.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimCatYard = preload("res://sim/cat_yard.gd")
const ClowderLocalization = preload("res://presentation/localization.gd")

var _vp: SubViewport
var _out_dir: String
var _sm: SimSaveManager
var _loc: ClowderLocalization


func _initialize() -> void:
	_out_dir = OS.get_environment("ROUND6_SHOT_DIR")
	if _out_dir.is_empty():
		_out_dir = "/workspace"
	# Render straight into the root viewport (fixed 1280x720 window) so Control
	# anchors resolve against the full screen.
	_sm = SimSaveManager.new()
	_sm.save_path_override = "user://screenshot_round6_save.json"
	_sm.load_profile()
	_loc = ClowderLocalization.new()
	_loc.setup("en")
	_run()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out_dir.path_join(name)
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_size())


func _clear_vp() -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()


func _run() -> void:
	await _frames(2)
	if OS.get_environment("ROUND6_SHOT_DECK") == "1":
		DisplayServer.window_set_size(Vector2i(1280, 800))
		root.size = Vector2i(1280, 800)
		await _frames(3)
	# ---- Expedition: rewards phase with relic bar and deck strip
	var em := ExpeditionModal.new()
	root.add_child(em)
	em.setup(_sm, _loc)
	em.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ex = em.expedition
	ex.start_new_run(2027, 4)
	for cid in ["card_cat_honey", "card_cat_vesper", "card_spell_sunbeam", "card_spell_pepper_puff", "card_bld_watchtower", "card_bld_milk_bowl"]:
		ex.add_card_to_deck(cid, cid == "card_spell_sunbeam")
	for rid in ["brass_bell", "tin_kettle", "velvet_collar", "alley_compass", "yarn_spool", "catnip_pouch", "frost_bell", "astral_lens", "shadow_cloak", "crown_of_clowder"]:
		ex.add_relic(rid)
	ex.pending_phase = "rewards"
	ex.pending_card_rewards = ["card_cat_cinder", "card_spell_bell_toll", "card_bld_lantern_post"]
	ex.pending_relic_rewards = ["golden_crumb", "merchants_ledger", "sharp_claws"]
	em._refresh()
	await _frames(6)
	await _save("round6_expedition_screen.png")

	# Hand during a fight
	ex.pending_phase = "fight"
	ex.pending_card_rewards = []
	ex.pending_relic_rewards = []
	ex.begin_fight(str(ex.map_rows[0][0]))
	em._refresh()
	await _frames(4)
	await _save("round6_expedition_hand_screen.png")
	_clear_vp()
	await _frames(2)

	# ---- Cat Yard
	var yard := SimCatYard.new()
	yard.load_catalog()
	var st := SimCatYard.default_state()
	_sm.data["economy"] = {"fishcoin": 2400, "golden_bones": 30}
	var now := int(Time.get_unix_time_from_system())
	yard.place_building(st, _sm.data["economy"], "lantern_tree", 0, 0, now)
	yard.place_building(st, _sm.data["economy"], "cafe", 2, 0, now)
	yard.place_building(st, _sm.data["economy"], "royal_gazebo", 4, 0, now)
	yard.place_building(st, _sm.data["economy"], "yarn_fountain", 1, 1, now)
	yard.place_building(st, _sm.data["economy"], "workshop", 3, 1, now)
	yard.place_building(st, _sm.data["economy"], "cushions", 5, 1, now)
	yard.place_building(st, _sm.data["economy"], "fish_pond", 2, 2, now)
	yard.place_building(st, _sm.data["economy"], "cushions", 0, 3, now)
	yard.place_building(st, _sm.data["economy"], "cafe", 4, 2, now)
	yard.upgrade_building(st, _sm.data["economy"], 2, 0)
	st["last_collected_unix"] = now - 6 * 3600
	_sm.data["cat_yard"] = st
	var ym := CatYardModal.new()
	root.add_child(ym)
	ym.setup(_sm, _loc)
	ym.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ym.selected_building = "workshop"
	ym._refresh()
	ym.board.hover_cell = Vector2i(3, 3)
	await _frames(6)
	await _save("round6_cat_yard_screen.png")

	# Inspect a building
	ym._on_cell_pressed(2, 0)
	await _frames(4)
	await _save("round6_cat_yard_inspect_screen.png")

	for p in ["user://screenshot_round6_save.json", "user://screenshot_round6_save.json.bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit(0)
