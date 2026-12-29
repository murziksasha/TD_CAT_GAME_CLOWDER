# Clowder: Alley Siege - Deterministic Weekly Challenge System
# Pure sim/RefCounted logic: NO wall-clock reads. Presentation passes ISO week key & UTC timestamp.
class_name SimWeeklyChallenge
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")

const REWARD_GOLDEN_BONES: int = 3
const REWARD_FISHCOIN: int = 80
const CLOCK_ROLLBACK_TOLERANCE_SEC: int = 60

const MAP_POOL: Array[String] = [
	"sunny_gutter",
	"fishmarket_lane",
	"lantern_square",
	"twin_gutters",
	"canal_bridge",
	"winter_rooftops",
	"harbor_docks",
	"sewer_sluiceways",
	"stall_row",
	"copper_courtyard",
	"bell_tower_walk",
	"velvet_arcade"
]

const MODIFIER_POOL: Array[Dictionary] = [
	{"id": "alternate_warrens", "name": "Alternate Warrens", "desc": "Remixed mouse waves with early armored coats."},
	{"id": "full_nets", "name": "Full Nets", "desc": "Tighter Kibble margins with bonus end-of-round payouts."},
	{"id": "short_leash", "name": "Short Leash", "desc": "Reduced starting lives; precision defense required."},
	{"id": "iron_tide", "name": "Iron Tide", "desc": "Increased Iron & Marble appearances across mid rounds."},
	{"id": "swift_paws", "name": "Swift Paws", "desc": "Mice move 12% faster; fast-firing cats shine."}
]

# Pure deterministic Gregorian date -> ISO 8601 week key ("YYYY-Www")
static func compute_iso_week_key(year: int, month: int, day: int) -> String:
	var jdn := _gregorian_to_jdn(year, month, day)
	# ISO weekday: Monday = 1 .. Sunday = 7
	var dow := ((jdn % 7) + 7) % 7 + 1
	# Thursday of this ISO week determines the ISO week-year
	var thu_jdn := jdn + (4 - dow)
	var thu := _jdn_to_gregorian(thu_jdn)
	var iso_year: int = thu["year"]
	var jan4_jdn := _gregorian_to_jdn(iso_year, 1, 4)
	var jan4_dow := ((jan4_jdn % 7) + 7) % 7 + 1
	var week1_mon_jdn := jan4_jdn - (jan4_dow - 1)
	var iso_week := int(floor(float(jdn - week1_mon_jdn) / 7.0)) + 1
	return "%04d-W%02d" % [iso_year, iso_week]

static func _gregorian_to_jdn(y: int, m: int, d: int) -> int:
	var a := int((14 - m) / 12)
	var yy := y + 4800 - a
	var mm := m + 12 * a - 3
	return d + int((153 * mm + 2) / 5) + 365 * yy + int(yy / 4) - int(yy / 100) + int(yy / 400) - 32045

static func _jdn_to_gregorian(jdn: int) -> Dictionary:
	var a := jdn + 32044
	var b := int((4 * a + 3) / 146097)
	var c := a - int((146097 * b) / 4)
	var d := int((4 * c + 3) / 1461)
	var e := c - int((1461 * d) / 4)
	var m := int((5 * e + 2) / 153)
	var day := e - int((153 * m + 2) / 5) + 1
	var month := m + 3 - 12 * int(m / 10)
	var year := 100 * b + d - 4800 + int(m / 10)
	return {"year": year, "month": month, "day": day}

static func seed_for_week(week_key: String) -> int:
	var digest := (week_key + "_clowder_weekly_v1").sha256_text()
	var hex8 := digest.substr(0, 8)
	return int(("0x" + hex8).hex_to_int()) & 0x7fffffff

static func get_weekly_challenge(week_key: String) -> Dictionary:
	var wseed := seed_for_week(week_key)
	var map_idx := wseed % MAP_POOL.size()
	var mode_str := "sprint" if ((wseed >> 4) % 2 == 0) else "alley"
	var mod1_idx := (wseed >> 8) % MODIFIER_POOL.size()
	var mod2_idx := (mod1_idx + 1 + ((wseed >> 13) % (MODIFIER_POOL.size() - 1))) % MODIFIER_POOL.size()
	return {
		"week_key": week_key,
		"seed": wseed,
		"map_id": MAP_POOL[map_idx],
		"mode": mode_str,
		"modifiers": [MODIFIER_POOL[mod1_idx], MODIFIER_POOL[mod2_idx]],
		"reward_golden_bones": REWARD_GOLDEN_BONES,
		"reward_fishcoin": REWARD_FISHCOIN
	}

static func _get_state(save_mgr: SimSaveManager) -> Dictionary:
	var st: Dictionary = save_mgr.data.get("weekly_challenge", {})
	if not st.has("last_claimed_week"):
		st["last_claimed_week"] = ""
	if not st.has("claimed_weeks"):
		st["claimed_weeks"] = []
	if not st.has("latest_seen_utc"):
		st["latest_seen_utc"] = 0
	if not st.has("total_clears"):
		st["total_clears"] = 0
	save_mgr.data["weekly_challenge"] = st
	return st

static func is_week_claimed(save_mgr: SimSaveManager, week_key: String) -> bool:
	if save_mgr == null:
		return false
	var st := _get_state(save_mgr)
	var claimed: Array = st.get("claimed_weeks", [])
	return claimed.has(week_key) or str(st.get("last_claimed_week", "")) == week_key

static func can_claim_weekly(save_mgr: SimSaveManager, week_key: String, now_unix: int) -> Dictionary:
	if save_mgr == null or week_key.is_empty():
		return {"ok": false, "reason": "invalid_input"}
	var st := _get_state(save_mgr)
	var latest_utc := int(st.get("latest_seen_utc", 0))
	if now_unix + CLOCK_ROLLBACK_TOLERANCE_SEC < latest_utc:
		return {"ok": false, "reason": "clock_rollback"}
	var last_week := str(st.get("last_claimed_week", ""))
	if not last_week.is_empty() and week_key < last_week:
		return {"ok": false, "reason": "clock_rollback"}
	if is_week_claimed(save_mgr, week_key):
		return {"ok": false, "reason": "already_claimed"}
	return {"ok": true, "reason": "ok"}

static func claim_weekly_clear(save_mgr: SimSaveManager, week_key: String, now_unix: int) -> Dictionary:
	var check := can_claim_weekly(save_mgr, week_key, now_unix)
	if not bool(check.get("ok", false)):
		return {"success": false, "reason": str(check.get("reason", "denied")), "golden_bones": 0, "fishcoin": 0}

	var st := _get_state(save_mgr)
	st["latest_seen_utc"] = maxi(int(st.get("latest_seen_utc", 0)), now_unix)
	st["last_claimed_week"] = week_key
	var claimed: Array = st.get("claimed_weeks", [])
	if not claimed.has(week_key):
		claimed.append(week_key)
	st["claimed_weeks"] = claimed
	st["total_clears"] = int(st.get("total_clears", 0)) + 1
	save_mgr.data["weekly_challenge"] = st

	save_mgr.add_golden_bones(REWARD_GOLDEN_BONES)
	save_mgr.add_fishcoin(REWARD_FISHCOIN)
	save_mgr.save_profile()

	return {
		"success": true,
		"reason": "claimed",
		"week_key": week_key,
		"golden_bones": REWARD_GOLDEN_BONES,
		"fishcoin": REWARD_FISHCOIN
	}
