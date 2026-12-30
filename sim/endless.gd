# Clowder: Alley Siege - Deterministic Data-Driven Endless Mode Scaling
# Pure RefCounted simulation helper: no wall-clock reads, no scene-tree calls.
class_name SimEndless
extends RefCounted

const DEFAULT_CONFIG_PATH: String = "res://content/rounds/endless.json"

static func load_config(path: String = DEFAULT_CONFIG_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return default_config()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return default_config()
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else default_config()

static func default_config() -> Dictionary:
	return {
		"schema_version": 1,
		"hp_growth_per_wave": 0.075,
		"speed_growth_per_wave": 0.015,
		"max_speed_mult": 1.75,
		"count_growth_per_wave": 0.04,
		"max_count_mult": 2.2,
		"spacing_min": 0.14,
		"boss_every_n_waves": 5,
		"tactical_every_n_waves": 3,
		"rewards": {
			"milestone_interval": 10,
			"milestone_fishcoin_base": 15,
			"milestone_fishcoin_step": 5,
			"milestone_fishcoin_cap_per_run": 120,
			"golden_bones_cap": 0
		},
		"boss_rotation": ["burrow", "bristle", "monarch", "dusk", "matriarch"],
		"wave_templates": [
			[{"coat": "porcelain", "count": 14, "spacing": 0.42}, {"coat": "frost", "count": 18, "spacing": 0.30, "plated": true}],
			[{"coat": "ink", "count": 16, "spacing": 0.36, "shadow": true}, {"coat": "prism", "count": 12, "spacing": 0.45}]
		]
	}

static func hp_multiplier(endless_wave: int, cfg: Dictionary) -> float:
	var w := maxi(1, endless_wave)
	var g := float(cfg.get("hp_growth_per_wave", 0.075))
	return pow(1.0 + g, float(w))

static func speed_multiplier(endless_wave: int, cfg: Dictionary) -> float:
	var w := maxi(1, endless_wave)
	var g := float(cfg.get("speed_growth_per_wave", 0.015))
	var cap := float(cfg.get("max_speed_mult", 1.75))
	return minf(cap, 1.0 + g * float(w))

static func count_multiplier(endless_wave: int, cfg: Dictionary) -> float:
	var w := maxi(1, endless_wave)
	var g := float(cfg.get("count_growth_per_wave", 0.04))
	var cap := float(cfg.get("max_count_mult", 2.2))
	return minf(cap, 1.0 + g * float(w))

static func generate_wave(round_num: int, base_max_rounds: int, match_seed: int, cfg: Dictionary) -> Array[Dictionary]:
	var ew := maxi(1, round_num - base_max_rounds)
	var templates: Array = cfg.get("wave_templates", [])
	if templates.is_empty():
		templates = default_config()["wave_templates"]

	# Deterministic index from endless wave + match seed
	var tpl_idx := int(abs((ew * 31 + match_seed * 7) % templates.size()))
	var chosen: Array = templates[tpl_idx]

	var hp_m := hp_multiplier(ew, cfg)
	var spd_m := speed_multiplier(ew, cfg)
	var cnt_m := count_multiplier(ew, cfg)
	var spacing_min := float(cfg.get("spacing_min", 0.14))

	var groups: Array[Dictionary] = []
	for raw_g in chosen:
		var g: Dictionary = (raw_g as Dictionary).duplicate(true)
		var base_cnt := int(g.get("count", 10))
		g["count"] = maxi(1, int(round(float(base_cnt) * cnt_m)))
		g["spacing"] = maxf(spacing_min, float(g.get("spacing", 0.35)) / sqrt(cnt_m))
		g["hp_mult"] = hp_m
		g["speed_mult"] = spd_m
		if ew >= 12:
			g["super"] = true
		groups.append(g)

	# Tactical escort squad every N endless waves
	var tac_every := maxi(1, int(cfg.get("tactical_every_n_waves", 3)))
	if ew % tac_every == 0:
		var roles := ["shield", "banner", "healer"]
		var role: String = roles[(ew / tac_every) % roles.size()]
		groups.append({
			"coat": "iron" if role == "shield" else "porcelain",
			"count": mini(6, 2 + int(ew / 10)),
			"spacing": 0.55,
			"plated": ew >= 6,
			"special_role": role,
			"hp_mult": hp_m,
			"speed_mult": spd_m
		})

	# Boss every N endless waves
	var boss_every := maxi(1, int(cfg.get("boss_every_n_waves", 5)))
	if ew % boss_every == 0:
		var bosses: Array = cfg.get("boss_rotation", ["burrow", "bristle", "monarch", "dusk", "matriarch"])
		var b_idx := int((ew / boss_every - 1) % bosses.size())
		var rat_id := str(bosses[b_idx])
		groups.append({
			"rat": rat_id,
			"count": mini(3, 1 + int(ew / 25)),
			"spacing": 2.4,
			"plated": ew >= 15,
			"hp_mult": hp_m,
			"speed_mult": minf(1.45, spd_m)
		})

	return groups

static func calculate_milestone_rewards(endless_rounds_cleared: int, cfg: Dictionary) -> Dictionary:
	var rcfg: Dictionary = cfg.get("rewards", {})
	var interval := maxi(1, int(rcfg.get("milestone_interval", 10)))
	var base_fc := int(rcfg.get("milestone_fishcoin_base", 15))
	var step_fc := int(rcfg.get("milestone_fishcoin_step", 5))
	var cap_fc := int(rcfg.get("milestone_fishcoin_cap_per_run", 120))
	var gb_cap := int(rcfg.get("golden_bones_cap", 0))

	var milestones := int(maxi(0, endless_rounds_cleared) / interval)
	var total_fc := 0
	for m in range(milestones):
		total_fc += base_fc + m * step_fc
	total_fc = mini(total_fc, cap_fc)
	return {
		"milestones_hit": milestones,
		"fishcoin": total_fc,
		"golden_bones": mini(0, gb_cap) # Strictly 0 Golden Bones in Endless
	}
