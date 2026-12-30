# Clowder: Alley Siege - Daily Play Rewards & Streak Manager
# Deterministic simulation module: never reads wall-clock time directly.
# Presentation layer passes current UTC unix timestamp (seconds).
class_name SimDailyRewards
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")

const DEFAULT_CYCLE: Array[int] = [1, 1, 2, 1, 2, 2, 5]
const DEFAULT_ROUNDS_REQUIRED: int = 5
const DEFAULT_FREEZE_INTERVAL: int = 7
const DEFAULT_MAX_FREEZES: int = 2
const DEFAULT_MILESTONE_INTERVAL: int = 28
const DEFAULT_MILESTONE_FALLBACK_BONES: int = 10
const DEFAULT_ROLLBACK_TOLERANCE: int = 60

static func load_config(path: String = "res://content/daily_rewards.json") -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

static func utc_day_index(utc_unix_ts: int) -> int:
	return int(floor(float(utc_unix_ts) / 86400.0))

static func _get_state(save_mgr: SimSaveManager) -> Dictionary:
	var dr: Dictionary = save_mgr.data.get("daily_rewards", {})
	if not dr.has("last_claim_day"):
		dr["last_claim_day"] = -1
	if not dr.has("streak"):
		dr["streak"] = 0
	if not dr.has("freezes"):
		dr["freezes"] = 0
	if not dr.has("total_claims"):
		dr["total_claims"] = 0
	if not dr.has("latest_seen_utc"):
		dr["latest_seen_utc"] = 0
	if not dr.has("progress_day"):
		dr["progress_day"] = -1
	if not dr.has("rounds_played_today"):
		dr["rounds_played_today"] = 0
	if not dr.has("challenge_completed_today"):
		dr["challenge_completed_today"] = false
	save_mgr.data["daily_rewards"] = dr
	return dr

static func _is_clock_rollback(dr: Dictionary, utc_unix_ts: int, config: Dictionary) -> bool:
	var latest := int(dr.get("latest_seen_utc", 0))
	var tol := int(config.get("clock_rollback_tolerance_sec", DEFAULT_ROLLBACK_TOLERANCE))
	return latest > 0 and utc_unix_ts < (latest - tol)

static func _sync_progress_day(dr: Dictionary, today: int) -> void:
	if int(dr.get("progress_day", -1)) != today:
		dr["progress_day"] = today
		dr["rounds_played_today"] = 0
		dr["challenge_completed_today"] = false

static func record_round_completed(save_mgr: SimSaveManager, utc_unix_ts: int, count: int = 1, config: Dictionary = {}) -> Dictionary:
	if save_mgr == null or count <= 0:
		return {"recorded": false, "reason": "invalid_input"}
	var dr := _get_state(save_mgr)
	if _is_clock_rollback(dr, utc_unix_ts, config):
		return {"recorded": false, "reason": "clock_rollback"}
	var today := utc_day_index(utc_unix_ts)
	_sync_progress_day(dr, today)
	dr["rounds_played_today"] = int(dr.get("rounds_played_today", 0)) + count
	dr["latest_seen_utc"] = maxi(int(dr.get("latest_seen_utc", 0)), utc_unix_ts)
	save_mgr.data["daily_rewards"] = dr
	return {"recorded": true, "rounds_played_today": int(dr["rounds_played_today"]), "day_index": today}

static func record_daily_challenge_completed(save_mgr: SimSaveManager, utc_unix_ts: int, config: Dictionary = {}) -> Dictionary:
	if save_mgr == null:
		return {"recorded": false, "reason": "invalid_input"}
	var dr := _get_state(save_mgr)
	if _is_clock_rollback(dr, utc_unix_ts, config):
		return {"recorded": false, "reason": "clock_rollback"}
	var today := utc_day_index(utc_unix_ts)
	_sync_progress_day(dr, today)
	dr["challenge_completed_today"] = true
	dr["latest_seen_utc"] = maxi(int(dr.get("latest_seen_utc", 0)), utc_unix_ts)
	save_mgr.data["daily_rewards"] = dr
	return {"recorded": true, "day_index": today}

static func _cycle_array(config: Dictionary) -> Array[int]:
	var raw = config.get("cycle_golden_bones", DEFAULT_CYCLE)
	var out: Array[int] = []
	if raw is Array and raw.size() > 0:
		for v in raw:
			out.append(int(v))
		return out
	return DEFAULT_CYCLE.duplicate()

static func _preview_streak_on_claim(dr: Dictionary, today: int) -> Dictionary:
	var last_day := int(dr.get("last_claim_day", -1))
	var cur_streak := int(dr.get("streak", 0))
	var cur_freezes := int(dr.get("freezes", 0))
	if last_day < 0:
		return {"new_streak": 1, "freezes_used": 0, "streak_reset": false}
	var gap := today - last_day
	if gap <= 0:
		return {"new_streak": cur_streak, "freezes_used": 0, "streak_reset": false}
	if gap == 1:
		return {"new_streak": cur_streak + 1, "freezes_used": 0, "streak_reset": false}
	var missed := gap - 1
	if cur_freezes >= missed:
		return {"new_streak": cur_streak + 1, "freezes_used": missed, "streak_reset": false}
	return {"new_streak": 1, "freezes_used": 0, "streak_reset": true}

static func get_status(save_mgr: SimSaveManager, utc_unix_ts: int, config: Dictionary = {}) -> Dictionary:
	var dr := _get_state(save_mgr)
	var today := utc_day_index(utc_unix_ts)
	var rollback := _is_clock_rollback(dr, utc_unix_ts, config)
	var rounds_req := int(config.get("rounds_required", DEFAULT_ROUNDS_REQUIRED))
	var cycle := _cycle_array(config)

	var rounds_today := 0
	var challenge_today := false
	if int(dr.get("progress_day", -1)) == today:
		rounds_today = int(dr.get("rounds_played_today", 0))
		challenge_today = bool(dr.get("challenge_completed_today", false))

	var claimed_today := int(dr.get("last_claim_day", -1)) == today
	var eligible := (not rollback) and (not claimed_today) and (rounds_today >= rounds_req or challenge_today)
	var preview := _preview_streak_on_claim(dr, today)
	var next_streak := int(preview["new_streak"]) if not claimed_today else int(dr.get("streak", 0))
	var cycle_idx := (maxi(next_streak, 1) - 1) % cycle.size()

	return {
		"day_index": today,
		"claimed_today": claimed_today,
		"eligible": eligible,
		"clock_rollback": rollback,
		"rounds_played_today": rounds_today,
		"rounds_required": rounds_req,
		"challenge_completed_today": challenge_today,
		"streak": int(dr.get("streak", 0)),
		"freezes": int(dr.get("freezes", 0)),
		"total_claims": int(dr.get("total_claims", 0)),
		"next_reward_bones": cycle[cycle_idx],
		"cycle_day": cycle_idx + 1,
		"cycle_rewards": cycle,
		"would_use_freeze": int(preview["freezes_used"]) > 0,
		"would_reset_streak": bool(preview["streak_reset"])
	}

static func claim_daily_reward(save_mgr: SimSaveManager, utc_unix_ts: int, config: Dictionary = {}) -> Dictionary:
	if save_mgr == null:
		return {"success": false, "reason": "invalid_save"}
	var dr := _get_state(save_mgr)
	if _is_clock_rollback(dr, utc_unix_ts, config):
		return {"success": false, "reason": "clock_rollback"}

	var today := utc_day_index(utc_unix_ts)
	if int(dr.get("last_claim_day", -1)) == today:
		return {"success": false, "reason": "already_claimed"}
	if int(dr.get("last_claim_day", -1)) > today:
		return {"success": false, "reason": "clock_rollback"}

	var rounds_req := int(config.get("rounds_required", DEFAULT_ROUNDS_REQUIRED))
	var rounds_today := 0
	var challenge_today := false
	if int(dr.get("progress_day", -1)) == today:
		rounds_today = int(dr.get("rounds_played_today", 0))
		challenge_today = bool(dr.get("challenge_completed_today", false))

	if rounds_today < rounds_req and not challenge_today:
		return {"success": false, "reason": "not_eligible", "rounds_played_today": rounds_today, "rounds_required": rounds_req}

	# Snapshot for atomic rollback if disk save fails
	var snapshot: Dictionary = save_mgr.data.duplicate(true)

	var cycle := _cycle_array(config)
	var freeze_interval := int(config.get("freeze_earn_interval", DEFAULT_FREEZE_INTERVAL))
	var max_freezes := int(config.get("max_freezes", DEFAULT_MAX_FREEZES))
	var milestone_interval := int(config.get("milestone_interval", DEFAULT_MILESTONE_INTERVAL))
	var milestone_fallback := int(config.get("milestone_fallback_golden_bones", DEFAULT_MILESTONE_FALLBACK_BONES))

	var preview := _preview_streak_on_claim(dr, today)
	var new_streak := int(preview["new_streak"])
	var freezes_used := int(preview["freezes_used"])
	var streak_reset := bool(preview["streak_reset"])

	var freezes := int(dr.get("freezes", 0)) - freezes_used
	var earned_freeze := false
	if freeze_interval > 0 and new_streak > 0 and (new_streak % freeze_interval) == 0:
		if freezes < max_freezes:
			freezes += 1
			earned_freeze = true

	var cycle_idx := (new_streak - 1) % cycle.size()
	var bones_reward := cycle[cycle_idx]
	var total_claims := int(dr.get("total_claims", 0)) + 1

	# Check 28-day milestone cosmetic
	var milestone_cosmetic := ""
	var milestone_bonus_bones := 0
	if milestone_interval > 0 and (total_claims % milestone_interval) == 0:
		var milestones: Array = config.get("milestones", [])
		var pick_id := "hat_crown_milestone"
		if milestones.size() > 0:
			var m_idx := (int(total_claims / milestone_interval) - 1) % milestones.size()
			var entry = milestones[m_idx]
			if entry is Dictionary:
				pick_id = str(entry.get("cosmetic_id", pick_id))
		if save_mgr.is_item_owned(pick_id):
			milestone_bonus_bones = milestone_fallback
		else:
			milestone_cosmetic = pick_id
			var eco: Dictionary = save_mgr.data.get("economy", {})
			var owned: Array = eco.get("owned_shop_ids", [])
			owned.append(pick_id)
			eco["owned_shop_ids"] = owned
			save_mgr.data["economy"] = eco

	dr["last_claim_day"] = today
	dr["streak"] = new_streak
	dr["freezes"] = freezes
	dr["total_claims"] = total_claims
	dr["latest_seen_utc"] = maxi(int(dr.get("latest_seen_utc", 0)), utc_unix_ts)
	save_mgr.data["daily_rewards"] = dr

	var total_bones := bones_reward + milestone_bonus_bones
	save_mgr.add_golden_bones(total_bones)

	if not save_mgr.save_profile():
		# Atomic in-memory rollback
		save_mgr.data = snapshot
		return {"success": false, "reason": "save_failed"}

	return {
		"success": true,
		"day_index": today,
		"golden_bones": total_bones,
		"base_golden_bones": bones_reward,
		"milestone_bonus_bones": milestone_bonus_bones,
		"milestone_cosmetic": milestone_cosmetic,
		"streak": new_streak,
		"freezes": freezes,
		"freezes_used": freezes_used,
		"earned_freeze": earned_freeze,
		"streak_reset": streak_reset,
		"total_claims": total_claims,
		"cycle_day": cycle_idx + 1
	}
