# Clowder: Alley Siege - Boss Rush Mode Module (Deterministic Sim-Tick Scoring)
# Fights all bosses and mini-bosses back to back with scaled stage Kibble, short build phases,
# sim-tick split timing (never wall-clock), capped Fishcoin, and once-per-map first-clear Golden Bones.
class_name SimBossRush
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")
const CONFIG_PATH: String = "res://content/rounds/boss_rush.json"

static var _cached_cfg: Dictionary = {}

var active: bool = false
var current_stage: int = 0
var total_stages: int = 6
var build_phase_ticks_remaining: int = 0
var stage_start_tick: int = 0
var total_combat_ticks: int = 0
var split_ticks: Array[Dictionary] = [] # [{"stage": 1, "boss_id": ..., "ticks": 420}]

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

func setup(cfg: Dictionary = {}) -> void:
	var c := cfg if not cfg.is_empty() else load_config()
	active = true
	current_stage = 0
	var stages: Array = c.get("stages", [])
	total_stages = maxi(1, stages.size())
	build_phase_ticks_remaining = int(c.get("build_phase_ticks", 300))
	stage_start_tick = 0
	total_combat_ticks = 0
	split_ticks.clear()

func on_stage_started(stage_num: int, sim_tick: int) -> void:
	current_stage = stage_num
	build_phase_ticks_remaining = 0
	stage_start_tick = sim_tick

func on_stage_cleared(stage_num: int, sim_tick: int, cfg: Dictionary = {}) -> int:
	var c := cfg if not cfg.is_empty() else load_config()
	var elapsed := maxi(1, sim_tick - stage_start_tick)
	total_combat_ticks += elapsed
	var stages: Array = c.get("stages", [])
	var boss_id := "boss_%d" % stage_num
	if stage_num >= 1 and stage_num <= stages.size():
		boss_id = str(stages[stage_num - 1].get("boss_id", boss_id))
	split_ticks.append({
		"stage": stage_num,
		"boss_id": boss_id,
		"ticks": elapsed
	})
	# Next stage build phase & Kibble grant
	var next_bonus := 0
	if stage_num < stages.size():
		build_phase_ticks_remaining = int(c.get("build_phase_ticks", 300))
		next_bonus = int(stages[stage_num].get("stage_kibble_bonus", 0))
	return next_bonus

func tick_build_phase() -> bool:
	if not active or build_phase_ticks_remaining <= 0:
		return false
	build_phase_ticks_remaining -= 1
	return build_phase_ticks_remaining == 0

static func calculate_score(stages_cleared: int, total_ticks: int, remaining_lives: int, won: bool) -> int:
	if stages_cleared <= 0:
		return 0
	var base := stages_cleared * 2500
	var win_bonus := 10000 if won else 0
	# Speed bonus: faster sim ticks -> higher score (capped at 15000, pure deterministic integer math)
	var par_ticks := maxi(600, stages_cleared * 1200)
	var speed_bonus := clampi(int(par_ticks * 2 - total_ticks), 0, 15000)
	var lives_bonus := clampi(remaining_lives * 40, 0, 4000)
	return base + win_bonus + speed_bonus + lives_bonus

static func compute_rewards(save_mgr: SimSaveManager, map_id: String, stages_cleared: int, won: bool, cfg: Dictionary = {}) -> Dictionary:
	var c := cfg if not cfg.is_empty() else load_config()
	var fc_cap := int(c.get("fishcoin_reward_cap", 150))
	var fc_per := int(c.get("fishcoin_per_stage", 25))
	var fishcoin := mini(fc_cap, maxi(0, stages_cleared) * fc_per)
	var golden_bones := 0
	var first_clear := false
	if won and save_mgr != null:
		var cleared_maps: Array = save_mgr.data.get("boss_rush_clears", [])
		var max_gb_maps := int(c.get("max_first_clear_maps_gb", 10))
		if not cleared_maps.has(map_id):
			cleared_maps.append(map_id)
			save_mgr.data["boss_rush_clears"] = cleared_maps
			first_clear = true
			if cleared_maps.size() <= max_gb_maps:
				golden_bones = int(c.get("first_clear_golden_bones", 3))
	return {
		"fishcoin": fishcoin,
		"golden_bones": golden_bones,
		"first_clear": first_clear
	}
