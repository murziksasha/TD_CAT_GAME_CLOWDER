# Headless GDScript Test for Phase 3 Combat Depth
extends SceneTree

const SimConstants = preload("res://sim/constants.gd")
const SimMatch = preload("res://sim/match.gd")
const SimFeats = preload("res://sim/feats.gd")
const SimSynergies = preload("res://sim/synergies.gd")

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}

func _init() -> void:
	print("==================================================")
	print("   CLOWDER: PHASE 3 COMBAT DEPTH & BOSS TESTS     ")
	print("==================================================")

	var mice := _load_json("res://content/mice.json")
	var rats := _load_json("res://content/rats.json")
	var campaign := _load_json("res://content/rounds/campaign.json")
	var sunny_map := _load_json("res://content/maps/sunny_gutter.json")
	var pip := _load_json("res://content/cats/pip.json")
	var pudding := _load_json("res://content/cats/pudding.json")
	var biscuit := _load_json("res://content/cats/biscuit.json")
	var nim := _load_json("res://content/cats/nim.json")
	var bub := _load_json("res://content/cats/bub.json")
	var ward_waves := _load_json("res://content/rounds/ward_waves.json")

	var sim := SimMatch.new()
	sim.setup(SimConstants.GameMode.ALLEY, 101, mice, rats, {
		"pip": pip, "pudding": pudding, "biscuit": biscuit, "nim": nim, "bub": bub
	}, {}, campaign, 5000, sunny_map)

	# 1. Thermal Shatter synergy (Blast on Frozen/Chilled target + 48px AoE)
	var u1 := sim.spawn_unit({"coat": "porcelain", "path_index": 0}, 50.0)
	var u2 := sim.spawn_unit({"coat": "porcelain", "path_index": 0}, 65.0)
	u1.status.apply_slow(0.35, 3.0)
	var t_biscuit := sim.place_tower("biscuit", Vector2(200, 200))
	assert(t_biscuit != null, "Biscuit placed")
	var u2_hp_before := u2.layer_hp
	var h1 := u1.hit(10, SimConstants.DamageType.BLAST)
	sim._process_hit_result(t_biscuit, u1, h1, SimConstants.DamageType.BLAST)
	assert(sim.synergy_triggers_count >= 1, "Thermal Shatter triggered")
	assert(u2.layer_hp < u2_hp_before, "Thermal Shatter 48px AoE damaged nearby enemy")
	print("[PASS] Thermal Shatter synergy & AoE burst verified")

	# 2. Voltaic Corrosion synergy (Magic on Acid/Corroded target chains within 85px)
	var a1 := sim.spawn_unit({"coat": "porcelain", "path_index": 0}, 300.0)
	var a2 := sim.spawn_unit({"coat": "porcelain", "path_index": 0}, 325.0)
	a1.status.apply_corrosion(2.0, 4.0)
	var t_nim := sim.place_tower("nim", Vector2(260, 200))
	assert(t_nim != null, "Nim placed")
	var a2_hp_before := a2.layer_hp
	var h2 := a1.hit(10, SimConstants.DamageType.MAGIC)
	sim._process_hit_result(t_nim, a1, h2, SimConstants.DamageType.MAGIC)
	assert(sim.synergy_triggers_count >= 2, "Voltaic Corrosion triggered")
	assert(a2.layer_hp < a2_hp_before, "Voltaic Corrosion chained to nearby enemy")
	print("[PASS] Voltaic Corrosion chain synergy verified")

	# 3. Placement synergy links & deterministic Duo Feats
	var links := SimSynergies.get_placement_synergy_links("pudding", Vector2(220, 210), sim.towers, 140.0)
	assert(links.size() >= 1, "Pudding near Biscuit produces placement synergy link")
	var board_ids: Array[String] = ["pudding", "biscuit"]
	var duo_list := SimSynergies.get_duo_feats_for_board("pudding", board_ids)
	assert(duo_list.size() == 1 and str(duo_list[0]["id"]) == "duo_frostfire_pact", "Frostfire Pact duo feat available")
	var offer1 := SimFeats.generate_feat_offer(777, 1, 1, 0, 0, "pudding", board_ids)
	var offer2 := SimFeats.generate_feat_offer(777, 1, 1, 0, 0, "pudding", board_ids)
	assert(offer1.size() == 3 and offer1[0]["id"] == offer2[0]["id"] and offer1[1]["id"] == offer2[1]["id"], "Duo Feat offer is deterministic across reloads")
	print("[PASS] Placement synergy links & deterministic Duo Feats verified")

	# 4. Boss 66% / 33% phase transitions, add spawns, mini-boss & Matriarch control immunity
	assert(rats["rats"].has("ironback_captain"), "Ironback Captain mini-boss exists in rats.json")
	var cap := sim.spawn_unit({"rat": "ironback_captain", "path_index": 0}, 40.0)
	assert(cap.is_rat and cap.body_hp == 110, "Ironback Captain spawns with 110 HP")

	var burrow := sim.spawn_unit({"rat": "burrow", "path_index": 0}, 100.0)
	var units_before := sim.units.size()
	var bh1 := burrow.hit(80, SimConstants.DamageType.TRUE)
	sim._process_hit_result(t_biscuit, burrow, bh1, SimConstants.DamageType.TRUE)
	assert(burrow.boss_phase == 1, "Burrow entered Phase 2 at <=66% HP")
	assert(burrow.phase_transition_timer > 0.0, "Burrow phase transition telegraph active")
	assert(sim.units.size() > units_before, "Burrow spawned thematic phase adds")

	var bh2 := burrow.hit(60, SimConstants.DamageType.TRUE)
	sim._process_hit_result(t_biscuit, burrow, bh2, SimConstants.DamageType.TRUE)
	assert(burrow.boss_phase == 2, "Burrow entered Phase 3 at <=33% HP")

	var matriarch := sim.spawn_unit({"rat": "matriarch", "path_index": 0}, 100.0)
	var mh1 := matriarch.hit(8000, SimConstants.DamageType.TRUE)
	sim._process_hit_result(t_biscuit, matriarch, mh1, SimConstants.DamageType.TRUE)
	assert(matriarch.boss_phase == 1, "Matriarch transitioned phase at <=66% HP")
	assert(matriarch.status.is_matriarch, "Matriarch control immunity preserved across phases")
	matriarch.status.apply_stun(5.0)
	matriarch.status.apply_freeze(5.0)
	assert(matriarch.status.stun_time == 0.0 and matriarch.status.freeze_time == 0.0, "Matriarch still ignores stun and freeze")
	print("[PASS] Mini-boss, Boss 66%/33% phases, add spawns & Matriarch immunity verified")

	# 5. Ward chapters & wave pacing metadata
	assert(ward_waves.get("wards", {}).size() >= 5, "Ward waves defines all 5 ward chapters")
	print("[PASS] Ward chapters & structured wave sets verified")

	print("==================================================")
	print("   ALL PHASE 3 COMBAT DEPTH TESTS PASSED!         ")
	print("==================================================")
	quit(0)
