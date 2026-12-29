# Clowder: Alley Siege - Elemental & Role Synergies
class_name SimSynergies
extends RefCounted

const SimConstants = preload("res://sim/constants.gd")

const SYNERGY_PAIRS: Array[Dictionary] = [
	{"a": "pudding", "b": "biscuit", "name": "Thermal Shatter", "color": Color(0.40, 0.88, 1.0)},
	{"a": "bub", "b": "nim", "name": "Voltaic Corrosion", "color": Color(0.60, 1.0, 0.40)},
	{"a": "sable", "b": "pip", "name": "Marked Ambush", "color": Color(1.0, 0.83, 0.32)},
	{"a": "marlow", "b": "nibs", "name": "Harbor Ambush", "color": Color(1.0, 0.78, 0.36)},
	{"a": "honey", "b": "biscuit", "name": "Honeyed Blast", "color": Color(1.0, 0.75, 0.28)},
	{"a": "nibs", "b": "pudding", "name": "Steam Scald", "color": Color(1.0, 0.61, 0.33)}
]

const DUO_FEATS: Array[Dictionary] = [
	{
		"id": "duo_frostfire_pact",
		"name": "Duo: Frostfire Pact",
		"cats": ["pudding", "biscuit"],
		"desc": "Pudding + Biscuit: +15% range, +1 damage",
		"range_mult": 0.15,
		"damage_add": 1,
		"weight": 14,
		"is_duo": true
	},
	{
		"id": "duo_venom_spark",
		"name": "Duo: Venom Spark",
		"cats": ["bub", "nim"],
		"desc": "Bub + Nim: +12% attack speed, +2 pierce",
		"speed_mult": 0.12,
		"pierce_add": 2,
		"weight": 14,
		"is_duo": true
	},
	{
		"id": "duo_guild_ambush",
		"name": "Duo: Guild Ambush",
		"cats": ["sable", "pip"],
		"desc": "Sable + Pip: +1 damage, +10% attack speed",
		"damage_add": 1,
		"speed_mult": 0.10,
		"weight": 14,
		"is_duo": true
	},
	{
		"id": "duo_harbor_cannonade",
		"name": "Duo: Harbor Cannonade",
		"cats": ["marlow", "nibs"],
		"desc": "Marlow + Nibs: +15% attack speed, +1 pierce",
		"speed_mult": 0.15,
		"pierce_add": 1,
		"weight": 14,
		"is_duo": true
	}
]

static func evaluate_hit_synergy(damage_type: int, unit, base_damage: int, is_burn: bool = false) -> Dictionary:
	if unit == null or unit.status == null or base_damage <= 0:
		return {}
	var st = unit.status
	# 1. Thermal Shatter: Blast hitting Freeze or Chill -> +45% bonus damage + 48px AoE burst
	var is_chilled: bool = not st.slows.is_empty()
	if damage_type == SimConstants.DamageType.BLAST and (st.freeze_time > 0.0 or is_chilled):
		var bonus := maxi(1, int(round(float(base_damage) * 0.45)))
		return {
			"id": "thermal_shatter",
			"name": "Thermal Shatter",
			"bonus_damage": bonus,
			"aoe_radius": 48.0,
			"aoe_damage": maxi(1, int(round(float(base_damage) * 0.50)))
		}
	# 2. Voltaic Corrosion: Magic hitting Acid/Corroded -> chains to up to 3 enemies within 85px for 40% damage
	var has_acid: bool = st.corrosion_time > 0.0
	if damage_type == SimConstants.DamageType.MAGIC and has_acid:
		return {
			"id": "voltaic_corrosion",
			"name": "Voltaic Corrosion",
			"bonus_damage": 0,
			"chain_count": 3,
			"chain_radius": 85.0,
			"chain_damage": maxi(1, int(round(float(base_damage) * 0.40)))
		}
	# 3. Marked Ambush: Claw or Bite hitting Mark or Hex -> +35% bonus damage
	if (damage_type == SimConstants.DamageType.CLAW or damage_type == SimConstants.DamageType.BITE) and (st.mark_time > 0.0 or st.hex_time > 0.0):
		var bonus := maxi(1, int(round(float(base_damage) * 0.35)))
		return {
			"id": "marked_ambush",
			"name": "Marked Ambush",
			"bonus_damage": bonus
		}
	# 4. Steam Scald: Burn hitting Chill -> +30% bonus damage + refresh slow
	if is_burn and is_chilled:
		var bonus := maxi(1, int(round(float(base_damage) * 0.30)))
		return {
			"id": "steam_scald",
			"name": "Steam Scald",
			"bonus_damage": bonus,
			"refresh_chill": 1.5
		}
	return {}

static func get_placement_synergy_links(cat_id: String, pos: Vector2, existing_towers: Array, max_dist: float = 140.0) -> Array[Dictionary]:
	var links: Array[Dictionary] = []
	for t in existing_towers:
		if t == null:
			continue
		if pos.distance_to(t.position) > max_dist:
			continue
		for pair in SYNERGY_PAIRS:
			if (pair["a"] == cat_id and pair["b"] == t.cat_id) or (pair["b"] == cat_id and pair["a"] == t.cat_id):
				links.append({
					"tower": t,
					"synergy_name": str(pair["name"]),
					"color": pair["color"]
				})
				break
	return links

static func get_duo_feats_for_board(cat_id: String, board_cat_ids: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if board_cat_ids.is_empty():
		return out
	for feat in DUO_FEATS:
		var pair: Array = feat.get("cats", [])
		if pair.size() == 2 and pair.has(cat_id):
			var partner: String = str(pair[1]) if str(pair[0]) == cat_id else str(pair[0])
			if board_cat_ids.has(partner):
				out.append(feat)
	return out
