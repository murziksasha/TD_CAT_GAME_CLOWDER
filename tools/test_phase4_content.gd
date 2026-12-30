# Headless GDScript Test for Phase 4 New Content & Polish
extends SceneTree

const SimConstants = preload("res://sim/constants.gd")
const SimMatch = preload("res://sim/match.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: PHASE 4 CONTENT & TACTICAL TESTS      ")
	print("==================================================")

	var mice := _load_json("res://content/mice.json")
	var rats := _load_json("res://content/rats.json")
	var campaign := _load_json("res://content/rounds/campaign.json")
	var cat_idx := _load_json("res://content/cats/index.json")
	var honey := _load_json("res://content/cats/honey.json")
	var prestige := _load_json("res://content/prestige_shop.json")

	# 1. 3 New Maps load & simulate cleanly
	var new_maps := ["winter_rooftops", "harbor_docks_tide", "sewer_sluiceways"]
	for mid in new_maps:
		var mdata := _load_json("res://content/maps/%s.json" % mid)
		assert(not mdata.is_empty() and str(mdata.get("id", "")) == mid, "Loaded map %s" % mid)
		var msim := SimMatch.new()
		msim.setup(SimConstants.GameMode.ALLEY, 55, mice, rats, {"honey": honey}, {}, campaign, 2000, mdata)
		assert(msim.paths.size() >= 1, "Map %s has valid path(s)" % mid)
		var u := msim.spawn_unit({"coat": "rust", "path_index": 0}, 0.0)
		msim.tick()
		assert(u.s > 0.0, "Unit advances on map %s" % mid)
	var sewer_data := _load_json("res://content/maps/sewer_sluiceways.json")
	assert(sewer_data.get("paths", []).size() == 2, "Sewer Sluiceways has 2 alternating paths")
	print("[PASS] 3 new maps (Winter Rooftops, Harbor Docks Tide, Sewer Sluiceways) verified")

	# 2. Honey cat placement, Crosspath upgrades & slow-zone attack
	assert(cat_idx.get("ids", []).has("honey"), "Honey registered in content/cats/index.json")
	var winter_data := _load_json("res://content/maps/winter_rooftops.json")
	var sim := SimMatch.new()
	sim.setup(SimConstants.GameMode.ALLEY, 88, mice, rats, {"honey": honey}, {}, campaign, 5000, winter_data)
	var t_honey := sim.place_tower("honey", Vector2(200, 240))
	assert(t_honey != null and t_honey.cat_id == "honey", "Honey cat placed")
	assert(sim.upgrade_tower(t_honey, "path_a"), "Honey Path A T1 upgrade succeeded")
	assert(sim.upgrade_tower(t_honey, "path_b"), "Honey Path B T1 upgrade succeeded")
	var target := sim.spawn_unit({"coat": "porcelain", "path_index": 0}, 100.0)
	sim._fire_tower_attack(t_honey, target)
	assert(not target.status.slows.is_empty(), "Honey attack applied Chill/Slow")
	assert(sim.ground_zones.size() >= 1 and str(sim.ground_zones[0].get("kind", "")) == "honey", "Honey spawned sticky slow zone")
	print("[PASS] Honey (Yarn Weaver) placement, upgrades & slow-zone verified")

	# 3. Healer, Banner, and Shield tactical enemies
	var sim2 := SimMatch.new()
	sim2.setup(SimConstants.GameMode.ALLEY, 99, mice, rats, {"honey": honey}, {}, campaign, 5000, winter_data)
	var healer := sim2.spawn_unit({"coat": "porcelain", "special_role": "healer", "path_index": 0}, 100.0)
	var wounded := sim2.spawn_unit({"coat": "porcelain", "path_index": 0}, 130.0)
	wounded.layer_hp = 4
	healer.heal_cooldown = 0.01
	sim2.tick()
	assert(wounded.layer_hp == 8, "Healer restored +4 HP to nearby wounded mouse (4 -> 8)")

	var banner := sim2.spawn_unit({"coat": "moss", "special_role": "banner", "path_index": 0}, 200.0)
	var runner := sim2.spawn_unit({"coat": "rust", "path_index": 0}, 230.0)
	sim2.tick()
	assert(runner.banner_speed_bonus >= 0.19, "Banner granted +20% speed aura to nearby mouse")

	var shield := sim2.spawn_unit({"coat": "iron", "special_role": "shield", "path_index": 0}, 350.0)
	var shielded := sim2.spawn_unit({"coat": "porcelain", "path_index": 0}, 320.0)
	var unshielded := sim2.spawn_unit({"coat": "porcelain", "path_index": 0}, 500.0)
	assert(sim2.apply_shield_reduction(shielded, 10) == 6, "Shield reduced rear-guard damage by 40% (10 -> 6)")
	assert(sim2.apply_shield_reduction(unshielded, 10) == 10, "Shield does not reduce damage ahead of it")
	print("[PASS] Healer, Banner & Shield tactical enemies verified")

	# 4. Seasonal cosmetic sets in Royal Boutique + equip
	var mgr := SimSaveManager.new()
	mgr.save_path_override = "user://test_phase4_save.json"
	mgr.backup_path_override = "user://test_phase4_save.json.bak"
	mgr.tmp_path_override = "user://test_phase4_save.json.tmp"
	var sets_found := {}
	for it in prestige.get("items", []):
		if it.has("seasonal_set"):
			sets_found[str(it["seasonal_set"])] = true
	assert(sets_found.has("winter_solstice") and sets_found.has("lantern_festival") and sets_found.has("royal_bloom"), "All 3 seasonal sets present in Royal Boutique")
	mgr.add_golden_bones(50)
	assert(mgr.buy_shop_item("hat_winter_beanie", 10, true), "Purchased seasonal winter beanie")
	assert(mgr.equip_cosmetic("hat_winter_beanie", "hat", "honey")["success"], "Equipped seasonal hat on Honey")
	DirAccess.remove_absolute(mgr.save_path_override)
	DirAccess.remove_absolute(mgr.backup_path_override)
	DirAccess.remove_absolute(mgr.tmp_path_override)
	print("[PASS] Seasonal cosmetic sets & Honey equip verified")

	print("==================================================")
	print("   ALL PHASE 4 CONTENT TESTS PASSED CLEANLY!      ")
	print("==================================================")
	quit(0)
