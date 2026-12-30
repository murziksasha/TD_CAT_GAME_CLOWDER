# Headless GDScript Test for Phase 2 Retention Systems
extends SceneTree

const SimConstants = preload("res://sim/constants.gd")
const SimMatch = preload("res://sim/match.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")
const SimStars = preload("res://sim/stars.gd")
const CosmeticOverlay = preload("res://presentation/cosmetic_overlay.gd")

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: PHASE 2 RETENTION & BOUTIQUE TESTS    ")
	print("==================================================")

	var mice := _load_json("res://content/mice.json")
	var rats := _load_json("res://content/rats.json")
	var sprint := _load_json("res://content/rounds/sprint.json")
	var pip := _load_json("res://content/cats/pip.json")
	var sunny_map := _load_json("res://content/maps/sunny_gutter.json")
	var prestige := _load_json("res://content/prestige_shop.json")
	var levels := _load_json("res://content/levels.json")

	# 1. Sprint mode 18-round ruleset
	assert(int(sprint.get("max_round", 0)) == 18, "Sprint JSON has 18 rounds")
	for r in range(1, 19):
		assert(sprint.get("rounds", {}).has(str(r)), "Sprint has round %d" % r)
	var sim := SimMatch.new()
	sim.setup(SimConstants.GameMode.SPRINT, 42, mice, rats, {"pip": pip}, {}, sprint, 0, sunny_map)
	assert(sim.max_rounds == 18, "Sprint max_rounds is 18")
	assert(sim.lives == 120, "Sprint starts with 120 lives")
	assert(sim.economy.kibble == 750, "Sprint starts with 750 Kibble")
	print("[PASS] Sprint mode 18-round ruleset verified")

	# 2. No-leak bonus & capped interest
	sim.economy.kibble = 5000 # 3% = 150, should cap at 75
	sim.current_round = 5
	sim.round_leaks = 0
	sim.round_kibble_breakdown = {"pops": 0, "round_bonus": 0, "no_leak_bonus": 0, "interest": 0, "bounty": 0, "income_cats": 0}
	sim._on_round_completed()
	assert(int(sim.last_round_kibble_breakdown.get("no_leak_bonus", 0)) == 15, "No-leak bonus on R5 = 10 + 5 = 15")
	assert(int(sim.last_round_kibble_breakdown.get("interest", 0)) == 75, "Interest capped at 75")
	assert(sim.no_leak_streak == 1 and sim.best_no_leak_streak == 1, "No-leak streak incremented")

	# Bare Paw disables no-leak bonus and interest
	var bare := SimMatch.new()
	bare.setup(SimConstants.GameMode.BARE_PAW, 42, mice, rats, {"pip": pip}, {}, sprint, 0, sunny_map)
	bare.economy.kibble = 5000
	bare.current_round = 5
	bare.round_leaks = 0
	bare._on_round_completed()
	assert(int(bare.last_round_kibble_breakdown.get("no_leak_bonus", 0)) == 0, "Bare Paw has 0 no-leak bonus")
	assert(int(bare.last_round_kibble_breakdown.get("interest", 0)) == 0, "Bare Paw has 0 interest")
	print("[PASS] No-leak bonus & capped interest (and Bare Paw exclusions) verified")

	# 3. Boss bounty & Golden Courier mouse (0 life loss on escape, Kibble burst on pop)
	sim.current_round = 9
	var kibble_before := sim.economy.kibble
	var courier := sim.spawn_unit({"coat": "rust", "special_role": "golden_courier", "path_index": 0}, 0.0)
	assert(courier.special_role == "golden_courier", "Courier role assigned")
	var lives_before := sim.lives
	courier.s = 99999.0
	sim.tick()
	assert(sim.lives == lives_before, "Escaping Golden Courier causes 0 life loss")

	var courier2 := sim.spawn_unit({"coat": "rust", "special_role": "golden_courier", "path_index": 0}, 10.0)
	var k_pre_pop := sim.economy.kibble
	var hres := courier2.hit(999, SimConstants.DamageType.TRUE)
	sim._process_hit_result(null, courier2, hres, SimConstants.DamageType.TRUE)
	assert(not courier2.is_alive, "Courier popped")
	assert(sim.economy.kibble >= k_pre_pop + 80 + 4 * 9, "Courier pop awarded Kibble burst")

	var burrow := sim.spawn_unit({"rat": "burrow", "path_index": 0}, 10.0)
	var k_pre_boss := sim.economy.kibble
	var bres := burrow.hit(99999, SimConstants.DamageType.TRUE)
	sim._process_hit_result(null, burrow, bres, SimConstants.DamageType.TRUE)
	assert(int(sim.round_kibble_breakdown.get("bounty", 0)) >= 60, "Boss bounty recorded")
	assert(sim.economy.kibble > k_pre_boss + 60, "Boss bounty paid")
	print("[PASS] Boss bounty & Golden Courier mouse verified")

	# 4. 3-Star rating & first-time Fishcoin payouts + Defeat consolation
	var mgr := SimSaveManager.new()
	mgr.save_path_override = "user://test_phase2_save.json"
	mgr.backup_path_override = "user://test_phase2_save.json.bak"
	mgr.tmp_path_override = "user://test_phase2_save.json.tmp"
	var fc_start: int = int(mgr.data["economy"]["fishcoin"])
	var s_res := SimStars.record_map_stars(mgr, "sunny_gutter", sunny_map, {
		"won": true, "starting_lives": 200, "ending_lives": 180,
		"cats_sold": 0, "max_cats_fielded": 5, "tricks_used": 0, "total_kibble_spent": 4000, "best_no_leak_streak": 6
	})
	assert(int(s_res["stars"]) == 3, "Earned all 3 stars")
	assert(int(s_res["new_stars"]) == 3 and int(s_res["fishcoin_awarded"]) == 75, "3 new stars = +75 Fishcoin")
	assert(int(mgr.data["economy"]["fishcoin"]) == fc_start + 75, "Fishcoin credited")
	var s_repeat := SimStars.record_map_stars(mgr, "sunny_gutter", sunny_map, {
		"won": true, "starting_lives": 200, "ending_lives": 180,
		"cats_sold": 0, "max_cats_fielded": 5, "tricks_used": 0, "total_kibble_spent": 4000, "best_no_leak_streak": 6
	})
	assert(int(s_repeat["new_stars"]) == 0 and int(s_repeat["fishcoin_awarded"]) == 0, "Repeat 3-star grants 0 duplicate Fishcoin")

	var loss_res := mgr.record_match_completion("sunny_gutter", SimConstants.GameMode.SPRINT, 10, false, {}, levels)
	assert(int(loss_res["consolation_fishcoin"]) == 16, "Defeat at R10 Sprint grants 16 consolation Fishcoin")
	var win_sprint := mgr.record_match_completion("sunny_gutter", SimConstants.GameMode.SPRINT, 18, true, {}, levels)
	assert(int(win_sprint["fishcoin_gained"]) == 35 and int(win_sprint["golden_bones_gained"]) == 1, "First Sprint clear grants 35 FC + 1 Golden Bone")
	print("[PASS] 3-Star rating, first-time Fishcoin & defeat consolation verified")

	# 5. Royal Boutique items, purchase, equip & map theme lookup
	var items: Array = prestige.get("items", [])
	var found_hat := false
	var found_theme := false
	var found_base := false
	for it in items:
		if it["id"] == "hat_crown_yarn": found_hat = true
		if it["id"] == "theme_winter_rooftops": found_theme = true
		if it["id"] == "base_golden_lotus": found_base = true
	assert(found_hat and found_theme and found_base, "Royal Boutique has hats, map themes, and pedestals")
	mgr.add_golden_bones(100)
	assert(mgr.buy_shop_item("theme_winter_rooftops", 40, true), "Purchased map theme with Golden Bones")
	assert(mgr.equip_cosmetic("theme_winter_rooftops", "map_theme", "")["success"], "Equipped map theme")
	assert(not CosmeticOverlay.get_map_theme_palette("theme_winter_rooftops").is_empty(), "Map theme palette resolves")
	print("[PASS] Royal Boutique purchase, equip & map theme palette verified")

	DirAccess.remove_absolute(mgr.save_path_override)
	DirAccess.remove_absolute(mgr.backup_path_override)
	DirAccess.remove_absolute(mgr.tmp_path_override)

	print("==================================================")
	print("   ALL PHASE 2 RETENTION TESTS PASSED CLEANLY!    ")
	print("==================================================")
	quit(0)
