class_name SimCommander
extends RefCounted

const MOVE_SPEED: float = 195.0
const DASH_DISTANCE: float = 130.0
const DASH_COOLDOWN_TICKS: int = 120
const ATTACK_COOLDOWN_TICKS: int = 14
const ATTACK_RANGE: float = 155.0
const AI_TAKEOVER_TICKS: int = 90
const MAX_DPS_RATIO: float = 1.25
const BOUNDS_MIN: Vector2 = Vector2(32.0, 32.0)
const BOUNDS_MAX: Vector2 = Vector2(1248.0, 688.0)

var enabled: bool = false
var move_x: int = 0
var move_y: int = 0
var dash_cd_ticks: int = 0
var attack_cd_ticks: int = 0
var idle_ticks: int = AI_TAKEOVER_TICKS
var ai_control_active: bool = true
var total_manual_attacks: int = 0
var total_dashes: int = 0
var total_manual_damage: int = 0


func reset() -> void:
	enabled = false
	move_x = 0
	move_y = 0
	dash_cd_ticks = 0
	attack_cd_ticks = 0
	idle_ticks = AI_TAKEOVER_TICKS
	ai_control_active = true
	total_manual_attacks = 0
	total_dashes = 0
	total_manual_damage = 0


func set_enabled(p_enabled: bool) -> void:
	enabled = p_enabled
	if not enabled:
		move_x = 0
		move_y = 0
		ai_control_active = true
		idle_ticks = AI_TAKEOVER_TICKS
	else:
		idle_ticks = 0
		ai_control_active = false


func apply_input(sim, mx: int, my: int, do_attack: bool, do_dash: bool, ability_slot: int) -> Dictionary:
	if not enabled or sim == null or sim.hero == null:
		return {"ok": false}
	move_x = clampi(mx, -100, 100)
	move_y = clampi(my, -100, 100)
	var has_active_input: bool = (move_x != 0 or move_y != 0 or do_attack or do_dash or ability_slot > 0)
	if has_active_input:
		idle_ticks = 0
		ai_control_active = false

	var dashed := false
	if do_dash and dash_cd_ticks <= 0:
		var dir := Vector2(float(move_x), float(move_y))
		if dir.length_squared() < 0.01:
			dir = Vector2(1.0, 0.0)
		dir = dir.normalized()
		var np: Vector2 = sim.hero.position + dir * DASH_DISTANCE
		sim.hero.position = Vector2(
			clampf(np.x, BOUNDS_MIN.x, BOUNDS_MAX.x),
			clampf(np.y, BOUNDS_MIN.y, BOUNDS_MAX.y)
		)
		dash_cd_ticks = DASH_COOLDOWN_TICKS
		total_dashes += 1
		dashed = true

	var attacked := false
	if do_attack and attack_cd_ticks <= 0:
		attacked = _perform_basic_attack(sim)
		if attacked:
			attack_cd_ticks = get_balanced_attack_cooldown_ticks(sim.hero)
			total_manual_attacks += 1

	var ability_used := false
	if ability_slot == 1 or ability_slot == 2:
		if sim.has_method("trigger_hero_ability"):
			sim.trigger_hero_ability(ability_slot)
			ability_used = true

	return {"ok": true, "dashed": dashed, "attacked": attacked, "ability_used": ability_used}


func get_balanced_attack_cooldown_ticks(hero) -> int:
	var ai_cd := maxf(0.15, float(hero.get_effective_cooldown()))
	return maxi(ATTACK_COOLDOWN_TICKS, int(ceil((ai_cd * 30.0) / MAX_DPS_RATIO)))


func get_balanced_attack_damage(hero) -> int:
	# Strictly cap manual basic attack DPS to <= MAX_DPS_RATIO * base hero AI DPS
	var ai_dmg := float(hero.get_effective_damage())
	var ai_cd := maxf(0.15, float(hero.get_effective_cooldown()))
	var ai_dps := ai_dmg / ai_cd
	var manual_cd := float(get_balanced_attack_cooldown_ticks(hero)) / 30.0
	var max_manual_dmg := ai_dps * MAX_DPS_RATIO * manual_cd
	return maxi(1, int(floor(minf(ai_dmg * 1.10, max_manual_dmg))))


func _perform_basic_attack(sim) -> bool:
	var best_u = null
	var best_dist: float = ATTACK_RANGE
	for u in sim.units:
		if not u.is_alive:
			continue
		var upos: Vector2 = sim.get_point_on_path(u.s, u.path_index)
		var d: float = sim.hero.position.distance_to(upos)
		if d <= best_dist:
			best_dist = d
			best_u = u
	if best_u == null:
		return false
	var dmg: int = get_balanced_attack_damage(sim.hero)
	var hit_res = best_u.hit(dmg, sim.hero.damage_type)
	if hit_res.damage_dealt > 0:
		sim.hero.damage_this_round += hit_res.damage_dealt
		sim.hero.total_damage += hit_res.damage_dealt
		total_manual_damage += hit_res.damage_dealt
	sim._process_hit_result(null, best_u, hit_res, sim.hero.damage_type)
	return true


func tick(sim, dt: float) -> bool:
	if dash_cd_ticks > 0:
		dash_cd_ticks -= 1
	if attack_cd_ticks > 0:
		attack_cd_ticks -= 1
	if not enabled or sim == null or sim.hero == null:
		ai_control_active = true
		return false
	if move_x != 0 or move_y != 0:
		var dir := Vector2(float(move_x), float(move_y))
		if dir.length() > 100.0:
			dir = dir.normalized() * 100.0
		var delta := (dir / 100.0) * MOVE_SPEED * dt
		var np: Vector2 = sim.hero.position + delta
		sim.hero.position = Vector2(
			clampf(np.x, BOUNDS_MIN.x, BOUNDS_MAX.x),
			clampf(np.y, BOUNDS_MIN.y, BOUNDS_MAX.y)
		)
		idle_ticks = 0
		ai_control_active = false
	else:
		idle_ticks += 1
		if idle_ticks >= AI_TAKEOVER_TICKS:
			ai_control_active = true
	return not ai_control_active
