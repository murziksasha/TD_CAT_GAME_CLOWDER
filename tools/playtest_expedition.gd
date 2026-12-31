extends SceneTree

## Automated rendered playtest for the Expedition and Cat Yard screens.
## Loads the real main scene, presses the real title-menu buttons and drives a
## scripted session, saving a screenshot at every step.
##   PLAYTEST_DIR   output folder (default /workspace/playtest)
##   PLAYTEST_SIZE  "1280x720" (default) or "1280x800"
##   PLAYTEST_HEADLESS=1  logic only, no screenshots (for CI without xvfb)
## Exit code 1 on any failed step.

const ExpeditionModal = preload("res://presentation/expedition_modal.gd")
const CatYardModal = preload("res://presentation/cat_yard_modal.gd")
const RouteMap = preload("res://presentation/expedition_route_map.gd")

var _out := "/workspace/playtest"
var _size := Vector2i(1280, 720)
var _headless := false
var _tag := "720"
var _failures: Array[String] = []
var _steps := 0
var _main: Node = null
var _shop_seen := false


func _initialize() -> void:
	var d := OS.get_environment("PLAYTEST_DIR")
	if not d.is_empty():
		_out = d
	var s := OS.get_environment("PLAYTEST_SIZE")
	if s.contains("x"):
		var parts := s.split("x")
		_size = Vector2i(int(parts[0]), int(parts[1]))
	_tag = str(_size.y)
	_headless = OS.get_environment("PLAYTEST_HEADLESS") == "1" or DisplayServer.get_name() == "headless"
	DirAccess.make_dir_recursive_absolute(_out)
	_run()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _check(cond: bool, msg: String) -> void:
	_steps += 1
	if cond:
		print("[PLAYTEST OK] ", msg)
	else:
		_failures.append(msg)
		printerr("[PLAYTEST FAIL] ", msg)


func _shot(name: String) -> void:
	if _headless:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join("%s_%s.png" % [name, _tag])
	var err := img.save_png(path)
	print("[PLAYTEST SHOT] ", path, " err=", err)


func _find_button(node: Node, text_part: String) -> Button:
	if node is Button and (node as Button).text.contains(text_part) and (node as Button).is_visible_in_tree():
		return node
	for c in node.get_children():
		var b := _find_button(c, text_part)
		if b != null:
			return b
	return null


func _find_node_of(node: Node, pred: Callable) -> Node:
	if pred.call(node):
		return node
	for c in node.get_children():
		var r := _find_node_of(c, pred)
		if r != null:
			return r
	return null


func _click(b: Button) -> void:
	if b == null:
		return
	b.pressed.emit()
	await _frames(3)


func _expedition_modal() -> Node:
	return _find_node_of(root, func(n): return n is ExpeditionModal and not n.is_queued_for_deletion())


func _yard_modal() -> Node:
	return _find_node_of(root, func(n): return n is CatYardModal and not n.is_queued_for_deletion())


func _travel_to(em, types: Array) -> String:
	var avail: Array = em.expedition.get_available_nodes()
	var pick := ""
	for nid in avail:
		if str(em.expedition.map_nodes[nid]["type"]) in types:
			pick = str(nid)
			break
	if pick.is_empty():
		return ""
	var btn: Button = em.route_map.node_buttons.get(pick)
	if btn != null:
		btn.pressed.emit()
	else:
		em._on_enter_node(pick)
	await _frames(4)
	return pick


## Walks the route until a node of one of the types is entered (prefers fights).
func _advance_until(em, types: Array, max_steps: int = 12) -> String:
	for step in range(max_steps):
		# resolve pending non-map phases
		var ph := str(em.expedition.pending_phase)
		if ph == "rewards":
			if not em.expedition.pending_card_rewards.is_empty():
				em.expedition.pick_card_reward(0)
			if not em.expedition.pending_relic_rewards.is_empty():
				em.expedition.pick_relic_reward(0)
			em.expedition.skip_rewards()
		elif ph == "shop":
			em.expedition.leave_shop()
		elif ph == "campfire":
			em.expedition.campfire_heal()
		elif ph == "event":
			var ev: Dictionary = em.expedition.events_db.get(em.expedition.pending_event_id, {})
			var choices: Array = ev.get("choices", [])
			if not choices.is_empty():
				em.expedition.resolve_event(str(choices[0].get("id", "")))
		em._persist()
		em._refresh()
		await _frames(2)
		var avail: Array = em.expedition.get_available_nodes()
		for nid in avail:
			if str(em.expedition.map_nodes[nid]["type"]) in types:
				return await _travel_to(em, types)
		if avail.is_empty():
			return ""
		# Prefer a branch that can still reach an elite (relic choice), else a fight.
		var nxt := str(avail[0])
		for nid in avail:
			if str(em.expedition.map_nodes[nid]["type"]) == "fight":
				nxt = str(nid)
		for nid in avail:
			if _leads_to_elite(em.expedition, str(nid)):
				nxt = str(nid)
				break
		var btn: Button = em.route_map.node_buttons.get(nxt)
		if btn != null:
			btn.pressed.emit()
		await _frames(3)
		if em.fight_view != null:
			await _auto_fight(em)
		if str(em.expedition.pending_phase) == "shop" and not _shop_seen:
			_shop_seen = true
			await _frames(2)
			await _shot("11_shop")
		print("[PLAYTEST DBG] advance step ", step, " entered ", nxt, " ", em.expedition.map_nodes[nxt]["type"], " phase ", em.expedition.pending_phase, " active ", em.expedition.active, " lives ", em.expedition.lives, " towers-cards ", em.expedition.deck.size())
	return ""


func _leads_to_elite(exp, nid: String) -> bool:
	var stack := [nid]
	var seen := {}
	while not stack.is_empty():
		var cur := str(stack.pop_back())
		if seen.has(cur):
			continue
		seen[cur] = true
		var node: Dictionary = exp.map_nodes.get(cur, {})
		if str(node.get("type", "")) == "elite":
			return true
		for nx in node.get("next", []):
			stack.append(str(nx))
	return false


## Aura showcase screenshot: make sure an aura building (Scratching Post /
## Watchtower) stands next to the cats, hover it so its radius shows, and save
## aura_fight_<size>.png. Does not count as a playtest step.
func _aura_showcase(fv) -> void:
	fv.expedition.run_kibble = maxi(fv.expedition.run_kibble, 900)
	fv.expedition.energy = maxi(fv.expedition.energy, 6)
	var anchor := Vector2(640, 360)
	if fv.match_sim.towers.size() > 0:
		anchor = fv.match_sim.towers[0].position
	for cid in ["card_bld_scratching_post", "card_bld_watchtower"]:
		var have := false
		for inst in fv.expedition.hand:
			if str(inst.get("card_id", "")) == cid:
				have = true
		if not have:
			fv.expedition.hand.append({"uid": 800 + fv.expedition.hand.size(), "card_id": cid, "upgraded": false})
		for i in range(fv.expedition.hand.size()):
			if str(fv.expedition.hand[i].get("card_id", "")) == cid:
				fv.select_hand(i)
				await _frames(1)
				var off := Vector2(40, 10) if cid == "card_bld_scratching_post" else Vector2(-40, 10)
				fv.play_selected(anchor + off)
				break
		await _frames(2)
	fv.selected_hand = -1
	var target := anchor + Vector2(40, 10)
	var wpos: Vector2 = fv._world_offset() + target * fv._world_scale()
	var mm := InputEventMouseMotion.new()
	mm.position = wpos
	fv.world.gui_input.emit(mm)
	fv.inspect_at(target)
	if not fv.match_sim.round_in_progress and fv.waves_done < fv.total_waves:
		fv.start_wave()
	var guard := 0
	while fv.match_sim.units.is_empty() and guard < 600:
		await process_frame
		guard += 1
	for i in range(40):
		await process_frame
	var buffed := 0
	for t in fv.match_sim.towers:
		if t.has_building_aura():
			buffed += 1
	print("[PLAYTEST DBG] aura showcase buildings ", fv.expedition.placed_buildings.map(func(b): return str(b.get("building_id", ""))), " buffed cats ", buffed, " inspect: ", fv.inspect_text())
	if _headless:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join("aura_fight_%s.png" % _tag)
	print("[PLAYTEST SHOT] ", path, " err=", img.save_png(path))


func _find_spot(fv, cat_id: String) -> Vector2:
	# Prefer spots close to the alley path so the cat can actually shoot.
	var best := Vector2(-1, -1)
	var best_d := INF
	var sim = fv.match_sim
	for y in range(30, 700, 12):
		for x in range(30, 1260, 12):
			var p := Vector2(x, y)
			if not fv._cat_spot_ok(cat_id, p):
				continue
			var d := INF
			for pi in range(sim.paths.size()):
				var pts: Array = sim.paths[pi].points
				for k in range(pts.size() - 1):
					var a: Vector2 = pts[k]
					var b: Vector2 = pts[k + 1]
					var c := Geometry2D.get_closest_point_to_segment(p, a, b)
					d = minf(d, p.distance_to(c))
			# keep some spacing from other cats
			for t in sim.towers:
				if t.position.distance_to(p) < 44.0:
					d += 1000.0
			if d < best_d:
				best_d = d
				best = p
	return best


func _play_cards(fv, count: int) -> int:
	var played := 0
	for attempt in range(12):
		if played >= count:
			break
		var idx := -1
		var best := 99
		for i in range(fv.expedition.hand.size()):
			var inst: Dictionary = fv.expedition.hand[i]
			var cdef: Dictionary = fv.expedition.cards_db.get(str(inst.get("card_id", "")), {})
			var costs: Dictionary = fv.expedition.get_card_effective_costs(inst)
			if int(costs.get("energy", 0)) <= fv.expedition.energy and int(costs.get("kibble", 0)) <= fv.expedition.run_kibble:
				var pr := {"cat": 0, "spell": 1, "building": 2}
				if str(cdef.get("type", "")) == "building" and fv.match_sim.towers.size() < 3:
					continue
				if str(cdef.get("type", "")) == "cat" and fv.expedition.run_kibble - int(costs.get("kibble", 0)) < 0:
					continue
				var rank: int = int(pr.get(str(cdef.get("type", "")), 3))
				if str(cdef.get("type", "")) == "building" and fv.match_sim.towers.size() < 3 and fv.expedition.run_kibble - int(costs.get("kibble", 0)) < 140:
					continue
				if rank < best:
					best = rank
					idx = i
		if idx < 0:
			break
		var inst2: Dictionary = fv.expedition.hand[idx]
		var cd: Dictionary = fv.expedition.cards_db.get(str(inst2.get("card_id", "")), {})
		fv.select_hand(idx)
		await _frames(1)
		var pos := Vector2(640, 360)
		if str(cd.get("type", "")) == "cat":
			pos = _find_spot(fv, str(cd.get("cat_id", "")))
		elif str(cd.get("type", "")) == "building":
			pos = Vector2(500 + 80 * played, 300)
		print("[PLAYTEST DBG] try ", cd.get("id", ""), " at ", pos, " energy ", fv.expedition.energy, " kibble ", fv.expedition.run_kibble, " towers ", fv.match_sim.towers.size())
		if fv.selected_hand >= 0:
			var res: Dictionary = fv.play_selected(pos)
			print("[PLAYTEST DBG] result ", res, " msg ", fv.last_message, " towers ", fv.match_sim.towers.size())
			if bool(res.get("ok", false)):
				played += 1
		else:
			played += 1 # global spell cast on select
		await _frames(2)
	return played


func _auto_fight(em) -> void:
	var fv = em.fight_view
	if fv == null:
		return
	fv.speed = 4.0
	var guard := 0
	fv.expedition.run_kibble = maxi(fv.expedition.run_kibble, 900)
	while em.fight_view != null and not fv.finished and guard < 20000:
		if not fv.match_sim.round_in_progress:
			await _play_cards(fv, 6)
			fv.start_wave()
		await process_frame
		guard += 1
	print("[PLAYTEST DBG] autofight end finished ", fv.finished, " waves_done ", fv.waves_done, "/", fv.total_waves, " lives ", fv.expedition.lives, " towers ", fv.match_sim.towers.size(), " guard ", guard)
	await _shot("dbg_autofight_%s" % str(fv.node_data.get("id", "")))
	if em.fight_view != null and fv.finished:
		em._on_fight_finished({"continued": true})
	await _frames(3)


func _run() -> void:
	await _frames(2)
	DisplayServer.window_set_size(_size)
	root.size = _size
	await _frames(2)
	# Fresh profile for a deterministic session.
	for p in ["user://save_profile.json", "user://save_profile.json.bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var packed = load("res://presentation/main.tscn")
	_main = packed.instantiate()
	root.add_child(_main)
	await _frames(10)
	if DisplayServer.get_name() == "headless" and "title_menu" in _main and _main.title_menu != null:
		# main.gd hides the title menu under the headless display (test harnesses
		# boot straight into a match); show it so the scripted session starts there.
		_main.title_menu.visible = true
		await _frames(3)
	_check(_find_button(root, "Expeditions") != null, "Title menu shows the Expeditions button")
	await _shot("01_title_menu")

	# Start an Expedition
	await _click(_find_button(root, "Expeditions"))
	var em = _expedition_modal()
	_check(em != null, "Expedition screen opens from the title menu")
	if em == null:
		_finish()
		return
	await _click(_find_button(em, "New Run"))
	# Fixed seed keeps the scripted session reproducible.
	em.expedition.start_new_run(2027, 4)
	em._persist()
	em._refresh()
	await _frames(4)
	_check(em.expedition.active, "New Run starts an expedition")
	_check(em.route_map != null and em.route_map.node_buttons.size() == em.expedition.map_nodes.size(), "Route map draws every node (%d)" % em.expedition.map_nodes.size())
	var avail: Array = em.expedition.get_available_nodes()
	var avail_ok := true
	for nid in em.route_map.node_states:
		var st := str(em.route_map.node_states[nid])
		if (nid in avail) != (st == "available"):
			avail_ok = false
	_check(avail_ok, "Only valid next nodes are marked available")
	# clicking a locked node must not travel
	var before_row: int = em.expedition.current_row
	for nid in em.route_map.node_buttons:
		if str(em.route_map.node_states[nid]) == "locked" and not (nid in avail):
			(em.route_map.node_buttons[nid] as Button).pressed.emit()
			break
	await _frames(2)
	_check(em.expedition.current_row == before_row, "Clicking a locked node does not travel")
	await _shot("02_expedition_route_map")

	# Travel to a fight node
	var fid := await _travel_to(em, ["fight", "elite", "boss"])
	_check(not fid.is_empty() and em.expedition.in_fight, "Travelled to fight node %s" % fid)
	_check(em.fight_view != null, "Fight view opens for the fight node")
	await _shot("03_fight_start")
	if em.fight_view != null:
		var fv = em.fight_view
		var played := await _play_cards(fv, 6)
		_check(played >= 2, "Played %d cards from the hand" % played)
		await _shot("04_fight_cards_played")
		await _aura_showcase(fv)
		fv.speed = 4.0
		fv.start_wave()
		var guard := 0
		while not fv.finished and fv.waves_done < 1 and guard < 20000:
			await process_frame
			guard += 1
		_check(fv.waves_done >= 1 or fv.finished, "First wave resolved (waves done %d)" % fv.waves_done)
		await _shot("05_fight_wave_cleared")
		guard = 0
		while not fv.finished and guard < 60000:
			if not fv.match_sim.round_in_progress:
				await _play_cards(fv, 6)
				fv.start_wave()
			await process_frame
			guard += 1
		_check(fv.finished, "Fight finished")
		await _shot("06_fight_result")
		if fv.finished:
			em._on_fight_finished({"continued": true})
		await _frames(4)
	_check(em.expedition.pending_phase == "rewards" or not em.expedition.active, "Card reward offered after the fight (phase %s)" % em.expedition.pending_phase)
	await _shot("07_card_reward")
	if not em.expedition.pending_card_rewards.is_empty():
		em.expedition.pick_card_reward(0)
	em.expedition.run_kibble += 600
	em._persist()
	em._refresh()
	await _frames(3)

	# Relic choice: elite / boss
	# Scripted session: top up run lives so the bot reliably reaches the relic choice.
	em.expedition.lives = em.expedition.max_lives
	var eid := await _advance_until(em, ["elite", "boss"])
	em.expedition.lives = em.expedition.max_lives
	if em.fight_view != null:
		await _shot("08_elite_fight")
		await _auto_fight(em)
	_check(not eid.is_empty(), "Reached an elite/boss node %s" % eid)
	_check(not em.expedition.pending_relic_rewards.is_empty(), "Relic choice offered (%d relics)" % em.expedition.pending_relic_rewards.size())
	await _shot("09_relic_choice")
	if not em.expedition.pending_card_rewards.is_empty():
		em.expedition.pick_card_reward(0)
	if not em.expedition.pending_relic_rewards.is_empty():
		em.expedition.pick_relic_reward(0)
	em.expedition.skip_rewards()
	em._persist()
	em._refresh()
	await _frames(3)
	await _shot("10_route_after_elite")

	# Shop
	em.expedition.lives = em.expedition.max_lives
	var sid := ""
	if not _shop_seen and em.expedition.active:
		sid = await _advance_until(em, ["shop"])
		if em.expedition.pending_phase == "shop":
			_shop_seen = true
			await _shot("11_shop")
	_check(_shop_seen, "Opened a shop node")
	var close_b := _find_button(em, "Close")
	await _click(close_b)
	await _frames(3)

	# Cat Yard
	await _click(_find_button(root, "Cat Yard"))
	var ym = _yard_modal()
	_check(ym != null, "Cat Yard opens from the title menu")
	if ym != null:
		ym.save_manager.data["economy"] = {"fishcoin": 3000, "golden_bones": 30}
		ym.selected_building = "workshop"
		ym._refresh()
		await _frames(3)
		await _shot("12_cat_yard")
		var before: int = (ym.save_manager.data.get("cat_yard", {}).get("placements", []) as Array).size()
		var placed := false
		for gy in range(4):
			for gx in range(6):
				if placed:
					break
				ym._on_cell_pressed(gx, gy)
				var now_n: int = (ym.save_manager.data.get("cat_yard", {}).get("placements", []) as Array).size()
				if now_n > before:
					placed = true
					await _frames(3)
					await _shot("13_cat_yard_placed")
					ym._on_cell_pressed(gx, gy)
					await _frames(3)
		_check(placed, "Placed a building in the Cat Yard")
		_check(ym.inspected_cell.x >= 0, "Building info panel opened")
		await _shot("14_cat_yard_info")
		# offline coins
		var st: Dictionary = ym.save_manager.data.get("cat_yard", {})
		st["last_collected_unix"] = int(Time.get_unix_time_from_system()) - 6 * 3600
		ym.save_manager.data["cat_yard"] = st
		ym._refresh()
		await _frames(3)
		var pend: int = int(ym.board.pending_fishcoin)
		await _shot("15_cat_yard_offline_pile")
		var fc_before := int(ym.save_manager.data.get("economy", {}).get("fishcoin", 0))
		ym._on_collect()
		await _frames(3)
		var fc_after := int(ym.save_manager.data.get("economy", {}).get("fishcoin", 0))
		_check(pend > 0 and fc_after > fc_before, "Collected offline coins (%d pending, fishcoin %d -> %d)" % [pend, fc_before, fc_after])
		await _shot("16_cat_yard_collected")
	_finish()


func _finish() -> void:
	print("[PLAYTEST] steps=%d failures=%d" % [_steps, _failures.size()])
	for f in _failures:
		printerr("  - ", f)
	quit(0 if _failures.is_empty() else 1)
