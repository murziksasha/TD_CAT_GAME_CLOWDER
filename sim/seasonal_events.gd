# Clowder: Alley Siege - Data-Driven Seasonal Event System
# Presentation passes UTC month/day/year/unix_sec into sim. Zero wall-clock reads here.
# Event tokens are strictly a reward-track progress meter, NOT a spendable currency.
class_name SimSeasonalEvents
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")
const INDEX_PATH: String = "res://content/events/index.json"
const EVENT_DIR: String = "res://content/events"
const CLOCK_ROLLBACK_TOLERANCE_SEC: int = 60

static var _cached_events: Array[Dictionary] = []

static func load_all_events(force_reload: bool = false) -> Array[Dictionary]:
	if not force_reload and not _cached_events.is_empty():
		return _cached_events
	var out: Array[Dictionary] = []
	if FileAccess.file_exists(INDEX_PATH):
		var f := FileAccess.open(INDEX_PATH, FileAccess.READ)
		if f != null:
			var idx = JSON.parse_string(f.get_as_text())
			f.close()
			if idx is Dictionary and idx.get("events", []) is Array:
				for eid in idx["events"]:
					var p := "%s/%s.json" % [EVENT_DIR, str(eid)]
					if FileAccess.file_exists(p):
						var ef := FileAccess.open(p, FileAccess.READ)
						if ef != null:
							var parsed = JSON.parse_string(ef.get_as_text())
							ef.close()
							if parsed is Dictionary:
								out.append(parsed)
	_cached_events = out
	return _cached_events

static func get_event_by_id(event_id: String) -> Dictionary:
	for ev in load_all_events():
		if str(ev.get("id", "")) == event_id:
			return ev
	return {}

# Pure deterministic month/day window check supporting year-wrap (e.g. Dec 20 -> Jan 10).
static func is_date_in_window(month: int, day: int, start_month: int, start_day: int, end_month: int, end_day: int) -> bool:
	if month < 1 or month > 12 or day < 1 or day > 31:
		return false
	var cur := month * 100 + day
	var s := start_month * 100 + start_day
	var e := end_month * 100 + end_day
	if s <= e:
		return cur >= s and cur <= e
	# Wraps across New Year (e.g. 1220 .. 1231 or 0101 .. 0110)
	return cur >= s or cur <= e

static func is_event_active(event_def: Dictionary, month: int, day: int, preview_override_id: String = "") -> bool:
	if event_def.is_empty():
		return false
	var eid := str(event_def.get("id", ""))
	if not preview_override_id.is_empty() and preview_override_id == eid:
		return true
	return is_date_in_window(
		month, day,
		int(event_def.get("start_month", 1)), int(event_def.get("start_day", 1)),
		int(event_def.get("end_month", 1)), int(event_def.get("end_day", 1))
	)

static func get_active_event(month: int, day: int, preview_override_id: String = "") -> Dictionary:
	for ev in load_all_events():
		if is_event_active(ev, month, day, preview_override_id):
			return ev
	return {}

static func season_key_for_date(event_def: Dictionary, year: int, month: int) -> String:
	var eid := str(event_def.get("id", "event"))
	var sm := int(event_def.get("start_month", 1))
	var em := int(event_def.get("end_month", 1))
	# For year-wrapping events (Dec->Jan), January belongs to the previous December's season year
	var sy := year - 1 if (sm > em and month <= em) else year
	return "%s_%d" % [eid, sy]

static func _check_clock_anti_cheat(save_mgr: SimSaveManager, now_unix_utc: int) -> Dictionary:
	var ev_root: Dictionary = save_mgr.data.get("seasonal_events", {})
	var last_seen := int(ev_root.get("last_seen_unix_utc", 0))
	if last_seen > 0 and now_unix_utc + CLOCK_ROLLBACK_TOLERANCE_SEC < last_seen:
		return {"ok": false, "reason": "CLOCK_ROLLBACK"}
	if now_unix_utc > last_seen:
		ev_root["last_seen_unix_utc"] = now_unix_utc
		save_mgr.data["seasonal_events"] = ev_root
	return {"ok": true, "reason": "OK"}

static func get_season_progress(save_mgr: SimSaveManager, season_key: String) -> Dictionary:
	var ev_root: Dictionary = save_mgr.data.get("seasonal_events", {})
	var seasons: Dictionary = ev_root.get("seasons", {})
	var entry = seasons.get(season_key, null)
	if not (entry is Dictionary):
		entry = {
			"tokens": 0,
			"claimed_tiers": [],
			"challenge_cleared": false
		}
		seasons[season_key] = entry
		ev_root["seasons"] = seasons
		save_mgr.data["seasonal_events"] = ev_root
	return entry

static func record_match_tokens(
	save_mgr: SimSaveManager,
	event_def: Dictionary,
	year: int,
	month: int,
	day: int,
	now_unix_utc: int,
	rounds_cleared: int,
	won: bool,
	preview_override_id: String = ""
) -> Dictionary:
	if save_mgr == null or event_def.is_empty():
		return {"ok": false, "reason": "NO_EVENT", "earned": 0}
	if not is_event_active(event_def, month, day, preview_override_id):
		return {"ok": false, "reason": "INACTIVE", "earned": 0}
	var clk := _check_clock_anti_cheat(save_mgr, now_unix_utc)
	if not bool(clk.get("ok", false)):
		return {"ok": false, "reason": "CLOCK_ROLLBACK", "earned": 0}
	var rules: Dictionary = event_def.get("token_rules", {})
	var raw := maxi(0, rounds_cleared) * int(rules.get("per_round_cleared", 2))
	if won:
		raw += int(rules.get("per_win_bonus", 20))
	var cap := int(rules.get("max_tokens_per_match", 100))
	var earned := mini(raw, cap)
	var sk := season_key_for_date(event_def, year, month)
	var prog := get_season_progress(save_mgr, sk)
	prog["tokens"] = int(prog.get("tokens", 0)) + earned
	return {"ok": true, "reason": "OK", "earned": earned, "total_tokens": int(prog["tokens"]), "season_key": sk}

static func complete_event_challenge(
	save_mgr: SimSaveManager,
	event_def: Dictionary,
	year: int,
	month: int,
	day: int,
	now_unix_utc: int,
	preview_override_id: String = ""
) -> Dictionary:
	if save_mgr == null or event_def.is_empty():
		return {"ok": false, "reason": "NO_EVENT"}
	if not is_event_active(event_def, month, day, preview_override_id):
		return {"ok": false, "reason": "INACTIVE"}
	var clk := _check_clock_anti_cheat(save_mgr, now_unix_utc)
	if not bool(clk.get("ok", false)):
		return {"ok": false, "reason": "CLOCK_ROLLBACK"}
	var sk := season_key_for_date(event_def, year, month)
	var prog := get_season_progress(save_mgr, sk)
	if bool(prog.get("challenge_cleared", false)):
		return {"ok": false, "reason": "ALREADY_CLEARED", "tokens": 0, "fishcoin": 0}
	prog["challenge_cleared"] = true
	var mods: Dictionary = event_def.get("modifiers", {})
	var bonus_tok := int(mods.get("challenge_bonus_tokens", 50))
	var bonus_fc := int(mods.get("challenge_bonus_fishcoin", 80))
	prog["tokens"] = int(prog.get("tokens", 0)) + bonus_tok
	save_mgr.add_fishcoin(bonus_fc)
	return {"ok": true, "reason": "OK", "tokens": bonus_tok, "fishcoin": bonus_fc, "total_tokens": int(prog["tokens"])}

static func claim_track_tier(
	save_mgr: SimSaveManager,
	event_def: Dictionary,
	tier: int,
	year: int,
	month: int,
	day: int,
	now_unix_utc: int,
	preview_override_id: String = ""
) -> Dictionary:
	if save_mgr == null or event_def.is_empty():
		return {"ok": false, "reason": "NO_EVENT"}
	if not is_event_active(event_def, month, day, preview_override_id):
		return {"ok": false, "reason": "INACTIVE"}
	var clk := _check_clock_anti_cheat(save_mgr, now_unix_utc)
	if not bool(clk.get("ok", false)):
		return {"ok": false, "reason": "CLOCK_ROLLBACK"}
	var sk := season_key_for_date(event_def, year, month)
	var prog := get_season_progress(save_mgr, sk)
	var claimed: Array = prog.get("claimed_tiers", [])
	if claimed.has(tier):
		return {"ok": false, "reason": "ALREADY_CLAIMED"}
	var track: Array = event_def.get("reward_track", [])
	var found: Dictionary = {}
	for item in track:
		if item is Dictionary and int(item.get("tier", -1)) == tier:
			found = item
			break
	if found.is_empty():
		return {"ok": false, "reason": "INVALID_TIER"}
	var req := int(found.get("tokens_required", 0))
	if int(prog.get("tokens", 0)) < req:
		return {"ok": false, "reason": "INSUFFICIENT_TOKENS"}
	claimed.append(tier)
	prog["claimed_tiers"] = claimed
	var rtype := str(found.get("reward_type", ""))
	if rtype == "fishcoin":
		save_mgr.add_fishcoin(int(found.get("amount", 0)))
	elif rtype == "golden_bones":
		save_mgr.add_golden_bones(int(found.get("amount", 0)))
	elif rtype == "cosmetic":
		var cid := str(found.get("cosmetic_id", ""))
		if not cid.is_empty():
			save_mgr.grant_cosmetic(cid)
	return {"ok": true, "reason": "OK", "reward": found}
