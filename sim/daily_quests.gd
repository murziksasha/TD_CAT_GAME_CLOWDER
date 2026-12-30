# Clowder: Alley Siege - Deterministic Daily Quests Module
# Generates 3 daily quests from a pool seeded by the UTC date string passed from presentation.
# Supports 1 reroll/day, match-event progress tracking, Fishcoin rewards, and +1 Golden Bone for 3/3.
class_name SimDailyQuests
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")
const CONFIG_PATH: String = "res://content/daily_quests.json"

static var _cached_cfg: Dictionary = {}

static func load_config(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _cached_cfg.is_empty():
		return _cached_cfg
	if FileAccess.file_exists(CONFIG_PATH):
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				_cached_cfg = parsed
				return _cached_cfg
	return {}

static func seed_from_utc_date(utc_date: String, salt: int = 0) -> int:
	var h: int = 2166136261 ^ salt
	for i in range(utc_date.length()):
		h = int(((h ^ utc_date.unicode_at(i)) * 16777619) & 0x7FFFFFFF)
	return h

static func _make_slot(qdef: Dictionary) -> Dictionary:
	return {
		"id": str(qdef.get("id", "")),
		"title": str(qdef.get("title", "")),
		"description": str(qdef.get("description", "")),
		"event_key": str(qdef.get("event_key", "")),
		"target": int(qdef.get("target", 1)),
		"fishcoin_reward": int(qdef.get("fishcoin_reward", 40)),
		"progress": 0,
		"claimed": false
	}

static func generate_quests_for_date(utc_date: String, cfg: Dictionary = {}) -> Array[Dictionary]:
	var c := cfg if not cfg.is_empty() else load_config()
	var pool: Array = c.get("pool", [])
	var count := mini(int(c.get("quests_per_day", 3)), pool.size())
	var indices: Array[int] = []
	for i in range(pool.size()):
		indices.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_from_utc_date(utc_date, 9051)
	# Deterministic Fisher-Yates shuffle
	for i in range(indices.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := indices[i]
		indices[i] = indices[j]
		indices[j] = tmp
	var out: Array[Dictionary] = []
	for k in range(count):
		var item = pool[indices[k]]
		if item is Dictionary:
			out.append(_make_slot(item))
	return out

static func ensure_today_quests(save_mgr: SimSaveManager, utc_date: String, cfg: Dictionary = {}) -> Dictionary:
	if save_mgr == null:
		return {}
	var dq = save_mgr.data.get("daily_quests", null)
	if not (dq is Dictionary):
		dq = {}
	if str(dq.get("utc_date", "")) != utc_date or not (dq.get("slots", null) is Array) or (dq.get("slots", []) as Array).is_empty():
		dq = {
			"utc_date": utc_date,
			"rerolls_used": 0,
			"all_bonus_claimed": false,
			"slots": generate_quests_for_date(utc_date, cfg)
		}
		save_mgr.data["daily_quests"] = dq
	return dq

static func reroll_quest(save_mgr: SimSaveManager, slot_idx: int, utc_date: String, cfg: Dictionary = {}) -> Dictionary:
	var c := cfg if not cfg.is_empty() else load_config()
	var dq := ensure_today_quests(save_mgr, utc_date, c)
	var max_rr := int(c.get("max_rerolls_per_day", 1))
	if int(dq.get("rerolls_used", 0)) >= max_rr:
		return {"ok": false, "reason": "NO_REROLLS_LEFT"}
	var slots: Array = dq.get("slots", [])
	if slot_idx < 0 or slot_idx >= slots.size():
		return {"ok": false, "reason": "INVALID_SLOT"}
	if bool(slots[slot_idx].get("claimed", false)):
		return {"ok": false, "reason": "ALREADY_CLAIMED"}

	var active_ids := {}
	for s in slots:
		active_ids[str(s.get("id", ""))] = true

	var candidates: Array[Dictionary] = []
	for item in c.get("pool", []):
		if item is Dictionary and not active_ids.has(str(item.get("id", ""))):
			candidates.append(item)
	if candidates.is_empty():
		return {"ok": false, "reason": "NO_CANDIDATES"}

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_from_utc_date(utc_date, 31337 + slot_idx * 17 + int(dq.get("rerolls_used", 0)))
	var picked := candidates[rng.randi_range(0, candidates.size() - 1)]
	slots[slot_idx] = _make_slot(picked)
	dq["slots"] = slots
	dq["rerolls_used"] = int(dq.get("rerolls_used", 0)) + 1
	save_mgr.data["daily_quests"] = dq
	return {"ok": true, "reason": "OK", "new_quest": slots[slot_idx]}

static func apply_match_events(save_mgr: SimSaveManager, utc_date: String, events: Dictionary, cfg: Dictionary = {}) -> int:
	var dq := ensure_today_quests(save_mgr, utc_date, cfg)
	var slots: Array = dq.get("slots", [])
	var updated_count := 0
	for s in slots:
		if not (s is Dictionary) or bool(s.get("claimed", false)):
			continue
		var ek := str(s.get("event_key", ""))
		if events.has(ek):
			var add := maxi(0, int(events.get(ek, 0)))
			if add > 0:
				var tgt := int(s.get("target", 1))
				var prev := int(s.get("progress", 0))
				s["progress"] = mini(tgt, prev + add)
				if int(s["progress"]) > prev:
					updated_count += 1
	dq["slots"] = slots
	save_mgr.data["daily_quests"] = dq
	return updated_count

static func claim_quest(save_mgr: SimSaveManager, slot_idx: int, utc_date: String, cfg: Dictionary = {}) -> Dictionary:
	var dq := ensure_today_quests(save_mgr, utc_date, cfg)
	var slots: Array = dq.get("slots", [])
	if slot_idx < 0 or slot_idx >= slots.size():
		return {"ok": false, "reason": "INVALID_SLOT"}
	var q: Dictionary = slots[slot_idx]
	if bool(q.get("claimed", false)):
		return {"ok": false, "reason": "ALREADY_CLAIMED"}
	if int(q.get("progress", 0)) < int(q.get("target", 1)):
		return {"ok": false, "reason": "INCOMPLETE"}
	q["claimed"] = true
	var fc := int(q.get("fishcoin_reward", 40))
	save_mgr.add_fishcoin(fc)
	dq["slots"] = slots
	save_mgr.data["daily_quests"] = dq
	return {"ok": true, "reason": "OK", "fishcoin": fc}

static func claim_all_complete_bonus(save_mgr: SimSaveManager, utc_date: String, cfg: Dictionary = {}) -> Dictionary:
	var c := cfg if not cfg.is_empty() else load_config()
	var dq := ensure_today_quests(save_mgr, utc_date, c)
	if bool(dq.get("all_bonus_claimed", false)):
		return {"ok": false, "reason": "ALREADY_CLAIMED"}
	var slots: Array = dq.get("slots", [])
	if slots.size() < int(c.get("quests_per_day", 3)):
		return {"ok": false, "reason": "INCOMPLETE"}
	for s in slots:
		if not bool(s.get("claimed", false)):
			return {"ok": false, "reason": "INCOMPLETE"}
	dq["all_bonus_claimed"] = true
	var gb := int(c.get("all_complete_golden_bones", 1))
	save_mgr.add_golden_bones(gb)
	save_mgr.data["daily_quests"] = dq
	return {"ok": true, "reason": "OK", "golden_bones": gb}
