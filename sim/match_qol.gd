class_name SimMatchQoL
extends RefCounted

# Deterministic match QoL: build-phase Undo (100% refund), Upgrade Queue, Per-Cat Auto-Upgrade Priority.
var undo_stack: Array[Dictionary] = []
var upgrade_queue: Array[Dictionary] = []
var auto_upgrade_priorities: Dictionary = {} # tower_id (int) -> String ("", "path_a", "path_b", "path_c", "cheapest")


func reset() -> void:
	undo_stack.clear()
	upgrade_queue.clear()
	auto_upgrade_priorities.clear()


func clear_build_undo() -> void:
	undo_stack.clear()


func record_placement(tower_id: int, price: int, owner_id: int) -> void:
	undo_stack.append({
		"kind": "place",
		"tower_id": tower_id,
		"price": price,
		"owner_id": owner_id
	})


func record_upgrade(tower_id: int, path_key: String, price: int, owner_id: int) -> void:
	undo_stack.append({
		"kind": "upgrade",
		"tower_id": tower_id,
		"path": path_key,
		"price": price,
		"owner_id": owner_id
	})


func can_undo(sim) -> bool:
	return sim != null and not sim.round_in_progress and not undo_stack.is_empty()


func undo_last_build(sim) -> Dictionary:
	if not can_undo(sim):
		return {"ok": false, "reason": "cannot_undo"}
	var entry: Dictionary = undo_stack.pop_back()
	var kind := str(entry.get("kind", ""))
	var tid := int(entry.get("tower_id", -1))
	var price := int(entry.get("price", 0))
	var owner_id := int(entry.get("owner_id", 1))

	var target_idx: int = -1
	for i in range(sim.towers.size()):
		if sim.towers[i].instance_id == tid:
			target_idx = i
			break
	if target_idx < 0:
		return {"ok": false, "reason": "tower_missing"}

	if kind == "place":
		sim.towers.remove_at(target_idx)
		auto_upgrade_priorities.erase(tid)
		_prune_queue_for_tower(tid)
	elif kind == "upgrade":
		var path_key := str(entry.get("path", "path_a"))
		var t = sim.towers[target_idx]
		if int(t.tiers.get(path_key, 0)) <= 0:
			return {"ok": false, "reason": "tier_zero"}
		t.tiers[path_key] = int(t.tiers[path_key]) - 1
		t.total_spent = maxi(0, int(t.total_spent) - price)
		t._recalculate_stats()
	else:
		return {"ok": false, "reason": "unknown_kind"}

	if sim.coop.enabled:
		sim.coop.earn(owner_id, price)
		sim.economy.kibble = sim.coop.total_kibble()
	else:
		sim.economy.kibble += price
	sim.total_kibble_spent = maxi(0, sim.total_kibble_spent - price)
	sim._update_aura_buffs()
	sim.mark_expedition_auras_dirty()
	return {"ok": true, "kind": kind, "tower_id": tid, "refund": price}


func queue_upgrade(tower_id: int, path_key: String) -> Dictionary:
	if not (path_key in ["path_a", "path_b", "path_c"]):
		return {"ok": false, "reason": "invalid_path"}
	upgrade_queue.append({"tower_id": tower_id, "path": path_key})
	return {"ok": true, "queue_size": upgrade_queue.size()}


func clear_queue() -> void:
	upgrade_queue.clear()


func _prune_queue_for_tower(tower_id: int) -> void:
	var kept: Array[Dictionary] = []
	for item in upgrade_queue:
		if int(item.get("tower_id", -1)) != tower_id:
			kept.append(item)
	upgrade_queue = kept


func set_auto_upgrade_priority(tower_id: int, priority: String) -> Dictionary:
	if not (priority in ["", "path_a", "path_b", "path_c", "cheapest"]):
		return {"ok": false, "reason": "invalid_priority"}
	if priority.is_empty():
		auto_upgrade_priorities.erase(tower_id)
	else:
		auto_upgrade_priorities[tower_id] = priority
	return {"ok": true, "tower_id": tower_id, "priority": priority}


func tick(sim) -> void:
	if sim == null or sim.match_won or sim.match_lost:
		return
	# 1. Process explicit Upgrade Queue first (FIFO)
	if not upgrade_queue.is_empty():
		var front: Dictionary = upgrade_queue[0]
		var tid := int(front.get("tower_id", -1))
		var pkey := str(front.get("path", "path_a"))
		var tower = _find_tower(sim, tid)
		if tower == null:
			upgrade_queue.remove_at(0)
			return
		var check: Dictionary = sim.can_upgrade_tower(tower, pkey)
		if bool(check.get("allowed", false)):
			if sim.upgrade_tower(tower, pkey, tower.owner_id, false):
				upgrade_queue.remove_at(0)
		elif str(check.get("reason", "")) != "NO_KIBBLE":
			# Permanently blocked (max tier / crosspath) -> pop so queue doesn't stall
			upgrade_queue.remove_at(0)
		return

	# 2. Process per-cat Auto-Upgrade Priority (sorted by tower_id for 100% determinism)
	if auto_upgrade_priorities.is_empty():
		return
	var tids: Array = auto_upgrade_priorities.keys()
	tids.sort()
	for tid in tids:
		var tower = _find_tower(sim, int(tid))
		if tower == null:
			auto_upgrade_priorities.erase(tid)
			continue
		var prio := str(auto_upgrade_priorities[tid])
		var chosen_path := ""
		if prio in ["path_a", "path_b", "path_c"]:
			var chk: Dictionary = sim.can_upgrade_tower(tower, prio)
			if bool(chk.get("allowed", false)):
				chosen_path = prio
		elif prio == "cheapest":
			var best_price: int = 999999999
			for pk in ["path_a", "path_b", "path_c"]:
				var chk: Dictionary = sim.can_upgrade_tower(tower, pk)
				if bool(chk.get("allowed", false)):
					var pr := int(chk.get("price", 999999))
					if pr < best_price:
						best_price = pr
						chosen_path = pk
		if not chosen_path.is_empty():
			sim.upgrade_tower(tower, chosen_path, tower.owner_id, false)
			return


static func _find_tower(sim, tid: int):
	for t in sim.towers:
		if t.instance_id == tid:
			return t
	return null
