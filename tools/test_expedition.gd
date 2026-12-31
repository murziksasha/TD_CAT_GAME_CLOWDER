extends SceneTree

const SimExpedition = preload("res://sim/expedition.gd")

var _failed := false

func _fail(msg: String) -> void:
	_failed = true
	push_error("EXPEDITION TEST FAILED: " + msg)
	printerr("FAIL: " + msg)
	quit(1)

func _init() -> void:
	print("Running Round 6 Expedition (Roguelite Deckbuilder) headless tests...")

	# 1. Content loading: 20 relics, >=20 cards, >=5 events
	var exp1 := SimExpedition.new()
	exp1.load_content()
	if exp1.relics_db.size() != 20:
		_fail("Expected 20 relics, got %d" % exp1.relics_db.size())
	if exp1.cards_db.size() < 20:
		_fail("Expected >=20 cards, got %d" % exp1.cards_db.size())
	if exp1.events_db.size() < 5:
		_fail("Expected >=5 events, got %d" % exp1.events_db.size())

	# 2. Determinism: identical seeds produce identical map, deck, and hand
	exp1.start_new_run(424242, 2)
	var exp2 := SimExpedition.new()
	exp2.start_new_run(424242, 2)
	if JSON.stringify(exp1.serialize()) != JSON.stringify(exp2.serialize()):
		_fail("Two expeditions with identical seed diverged")

	# 3. Map connectivity: 15 rows, every node in r < 14 has >=1 next edge, bosses at 4, 9, 14
	if exp1.map_rows.size() != 15:
		_fail("Expected 15 map rows, got %d" % exp1.map_rows.size())
	for r in range(15):
		for nid in exp1.map_rows[r]:
			var node: Dictionary = exp1.map_nodes[nid]
			if r in [4, 9, 14] and str(node["type"]) != "boss":
				_fail("Row %d must be boss, got %s" % [r, str(node["type"])])
			if r < 14 and (node["next"] as Array).is_empty():
				_fail("Node %s has no outgoing edges" % nid)

	# 4. Card play (cat, spell, building) + building aura + relic bonus
	var first_node: String = str(exp1.get_available_nodes()[0])
	var enter_res := exp1.enter_node(first_node)
	if not bool(enter_res.get("ok", false)) or str(enter_res.get("phase", "")) != "fight":
		_fail("First node should enter fight")
	if exp1.hand.size() != 5:
		_fail("Expected 5 cards in starting hand, got %d" % exp1.hand.size())
	exp1.add_relic("brass_bell")
	exp1.add_relic("yarn_spool")
	exp1.add_relic("catnip_pouch")
	exp1.draw_hand(2)
	if exp1.max_energy != 4:
		_fail("brass_bell should raise max_energy to 4, got %d" % exp1.max_energy)
	# Force a scratching_post building into hand and play it
	exp1.hand.append({"uid": 999, "card_id": "card_bld_scratching_post", "upgraded": true})
	var play_bld := exp1.play_card(exp1.hand.size() - 1, Vector2(100, 100))
	if not bool(play_bld.get("ok", false)):
		_fail("Building card play failed: " + str(play_bld))
	var auras := exp1.get_building_auras_at(Vector2(250, 100)) # 150 px away, radius 140*1.25 = 175
	if float(auras["attack_speed_bonus"]) < 0.21:
		_fail("Expected upgraded scratching_post aura >=0.22 with catnip_pouch radius, got %s" % str(auras))

	# 5. Save/resume round-trip mid-run
	var snap := exp1.serialize()
	var resumed := SimExpedition.new()
	if not resumed.deserialize(snap):
		_fail("Failed to deserialize active expedition")
	if JSON.stringify(resumed.serialize()) != JSON.stringify(snap):
		_fail("Save/resume round-trip mismatch")

	# 6. Complete fight -> rewards flow
	var comp := resumed.complete_fight(true, 0)
	if not bool(comp.get("ok", false)) or resumed.pending_phase != "rewards":
		_fail("Completing fight should enter rewards phase")
	var pre_deck := resumed.deck.size()
	resumed.pick_card_reward(0)
	if resumed.deck.size() != pre_deck + 1 or resumed.pending_phase != "map":
		_fail("Picking card reward should add card and return to map")

	# 7. Meta progression caps (no raw power creep)
	var meta := SimExpedition.default_meta()
	for _k in range(10):
		meta = SimExpedition.apply_run_meta(meta, {"nodes_cleared": 15, "bosses_cleared": 3, "victory": true, "row_reached": 15})
	var mb := SimExpedition.get_meta_bonuses(int(meta["unlock_tier"]))
	if int(mb["starting_kibble"]) > 15 or int(mb["max_lives"]) > 2:
		_fail("Meta bonuses exceeded strict cap: " + str(mb))

	# 8. Balance simulation across seeds & strategies (win rate in bounds, no single dominant relic)
	var wins := 0
	var total := 40
	var relic_wins: Dictionary = {}
	var relic_seen: Dictionary = {}
	var strategies := ["balanced", "cats_only", "economy_buildings", "greedy_elite"]
	for i in range(total):
		var strat: String = strategies[i % strategies.size()]
		var r := SimExpedition.simulate_run(1000 + i * 37, strat, 2)
		if bool(r["victory"]):
			wins += 1
		for rid in r["relics"]:
			relic_seen[rid] = int(relic_seen.get(rid, 0)) + 1
			if bool(r["victory"]):
				relic_wins[rid] = int(relic_wins.get(rid, 0)) + 1
	var win_rate := float(wins) / float(total)
	if win_rate < 0.25 or win_rate > 0.85:
		_fail("Expedition win rate %.2f outside balanced [0.25, 0.85] band" % win_rate)
	for rid in exp1.relics_db.keys():
		var pw := float(exp1.relics_db[rid].get("power_weight", 1.0))
		if pw > 1.20:
			_fail("Relic %s power_weight %.2f exceeds 1.20 ceiling" % [rid, pw])
	for rid in relic_seen.keys():
		if int(relic_seen[rid]) >= 5:
			var r_wr := float(relic_wins.get(rid, 0)) / float(relic_seen[rid])
			if r_wr - win_rate > 0.40:
				_fail("Relic %s appears dominant (win rate %.2f vs avg %.2f)" % [rid, r_wr, win_rate])

	print("[PASS] Expedition deckbuilder tests passed (40-seed win rate = %.1f%%)" % (win_rate * 100.0))
	if not _failed:
		quit(0)
