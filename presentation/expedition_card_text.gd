class_name ExpeditionCardText
extends RefCounted

## Builds the short effect text shown on Expedition cards from the actual game
## data (content/cats/<id>.json base stats, the card's building aura fields, the
## spell "effect" block, and the Yarn Snare trick data), followed by a short
## per-card flavor line from the locale files (exp.card.<id>.flavor).
## Nothing here is hard-coded per card except which stat keys describe a cat.

const CATS_DIR: String = "res://content/cats/"
const TRICKS_PATH: String = "res://content/tricks.json"

static var _cat_cache: Dictionary = {}
static var _tricks_cache: Dictionary = {}


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func cat_data(cat_id: String) -> Dictionary:
	if not _cat_cache.has(cat_id):
		_cat_cache[cat_id] = _json(CATS_DIR + cat_id + ".json")
	return _cat_cache[cat_id]


static func tricks_data() -> Dictionary:
	if _tricks_cache.is_empty():
		_tricks_cache = _json(TRICKS_PATH)
	return _tricks_cache


static func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.001:
		return str(int(roundf(v)))
	return ("%.1f" % v)


static func _pct(v: float) -> String:
	return str(int(roundf(v * 100.0)))


static func _t(loc, key: String, fallback: String, repl: Dictionary = {}) -> String:
	if loc != null and loc.has_method("text"):
		return loc.text(key, fallback, repl)
	var s := fallback
	for k in repl:
		s = s.replace("{%s}" % k, str(repl[k]))
	return s


static func _dtype(loc, dtype: String) -> String:
	var key := "exp.dtype." + dtype.to_lower()
	return _t(loc, key, dtype)


## Effect sentence for a card (without flavor).
static func effect_text(card_def: Dictionary, upgraded: bool, loc) -> String:
	var ctype := str(card_def.get("type", "cat"))
	match ctype:
		"cat":
			return _cat_text(str(card_def.get("cat_id", "")), loc)
		"spell":
			return _spell_text(card_def, upgraded, loc)
		"building":
			return _building_text(card_def, upgraded, loc)
	return ""


static func flavor_text(card_def: Dictionary, loc) -> String:
	var key := str(card_def.get("desc_key", "")).replace(".desc", ".flavor")
	if key.is_empty():
		return ""
	return _t(loc, key, "")


## Full card text: effect + flavor.
static func describe(card_def: Dictionary, upgraded: bool, loc) -> String:
	var eff := effect_text(card_def, upgraded, loc)
	var fl := flavor_text(card_def, loc)
	if fl.is_empty():
		return eff
	if eff.is_empty():
		return fl
	return eff + " " + fl


static func _cat_text(cat_id: String, loc) -> String:
	var cd := cat_data(cat_id)
	var base: Dictionary = cd.get("base", {})
	var dtype := _dtype(loc, str(base.get("damage_type", "Claw")))
	match cat_id:
		"goldie":
			return _t(loc, "exp.desc.cat.goldie", "Support · no attacks, +{kibble} Kibble at the end of each round.", {"kibble": int(base.get("end_round_kibble", 0))})
		"miso":
			return _t(loc, "exp.desc.cat.miso", "Support · aura: nearby cats within {radius} gain +{pct}% range.", {"radius": int(base.get("aura_radius", 0)), "pct": _pct(float(base.get("buff_range_ratio", 0.0)))})
		"pudding":
			return _t(loc, "exp.desc.cat.pudding", "Frost · freezes mice for {dur}s in radius {radius}; frozen foes take +{bonus} Bite/Blast damage.", {
				"dur": _num(float(base.get("freeze_duration", 0.0))),
				"radius": int(base.get("radius", 0)),
				"bonus": int((base.get("frozen_vulnerability", {}) as Dictionary).get("Bite", 0))
			})
		"nibs":
			return _t(loc, "exp.desc.cat.nibs", "{dtype} · {arcs} claw arcs around itself, range {range}; great vs swarms.", {"dtype": dtype, "arcs": int(base.get("arcs", 0)), "range": int(base.get("range", 0))})
		"sable":
			return _t(loc, "exp.desc.cat.sable", "{dtype} · {dmg} damage, hits anywhere on the path.", {"dtype": dtype, "dmg": int(base.get("damage", 0))})
		"nim":
			return _t(loc, "exp.desc.cat.nim", "{dtype} · {dmg} damage, pierce {pierce}, fast shots; can't hit Ink.", {"dtype": dtype, "dmg": int(base.get("damage", 0)), "pierce": int(base.get("pierce", 0))})
		"honey":
			return _t(loc, "exp.desc.cat.honey", "{dtype} · slows mice to {pct}% speed for {dur}s, leaves a yarn patch.", {"dtype": dtype, "pct": _pct(float(base.get("slow_factor", 1.0))), "dur": _num(float(base.get("slow_duration", 0.0)))})
		"cinder":
			return _t(loc, "exp.desc.cat.cinder", "{dtype} · splashes radius {radius}; burns {dps}/s for {dur}s.", {"dtype": dtype, "radius": int(base.get("radius", 0)), "dps": _num(float(base.get("burn_dps", 0.0))), "dur": _num(float(base.get("burn_duration", 0.0)))})
		"vesper":
			return _t(loc, "exp.desc.cat.vesper", "{dtype} · {dmg} damage, pierce {pierce}, sees Shadow mice.", {"dtype": dtype, "dmg": int(base.get("damage", 0)), "pierce": int(base.get("pierce", 0))})
		"biscuit":
			return _t(loc, "exp.desc.cat.biscuit", "{dtype} · splashes groups in radius {radius}; great vs swarms.", {"dtype": dtype, "radius": int(base.get("radius", 0))})
		"pip":
			return _t(loc, "exp.desc.cat.pip", "{dtype} · {dmg} damage, pierce {pierce}, range {range}; steady shooter.", {"dtype": dtype, "dmg": int(base.get("damage", 0)), "pierce": int(base.get("pierce", 0)), "range": int(base.get("range", 0))})
	return _t(loc, "exp.desc.cat.generic", "{dtype} · {dmg} damage, range {range}.", {"dtype": dtype, "dmg": int(base.get("damage", 0)), "range": int(base.get("range", 0))})


static func _spell_text(card_def: Dictionary, upgraded: bool, loc) -> String:
	var tid := str(card_def.get("trick_id", ""))
	var eff: Dictionary = card_def.get("effect", {})
	var mult := float(card_def.get("upgraded_effect_mult", 1.5)) if upgraded else 1.0
	if tid == "yarn_snare":
		var td: Dictionary = tricks_data().get("tricks", {}).get("yarn_snare", {})
		return _t(loc, "exp.desc.spell.yarn_snare", "Holds mice for {hold}s; rats move at {pct}% speed for {slow}s.", {
			"hold": _num(float(td.get("hold_mice_duration", 6.0)) * mult),
			"pct": _pct(float(td.get("slow_rat_speed", 0.8))),
			"slow": _num(float(td.get("slow_rat_duration", 3.0)) * mult)
		})
	match str(eff.get("kind", "")):
		"catnip":
			return _t(loc, "exp.desc.spell.catnip", "All cats attack +{pct}% faster for {dur}s.", {"pct": _pct(float(eff.get("attack_speed_bonus", 0.5))), "dur": _num(float(eff.get("duration", 8.0)) * mult)})
		"blast":
			return _t(loc, "exp.desc.spell.tincan", "{dmg} {dtype} damage to enemies within {radius} of the target.", {"dmg": int(round(float(eff.get("damage", 12)) * mult)), "dtype": _dtype(loc, str(eff.get("damage_type", "Bite"))), "radius": int(eff.get("radius", 60))})
		"stun":
			return _t(loc, "exp.desc.spell.bell", "Stuns all mice for {m}s and rats for {r}s.", {"m": _num(float(eff.get("mouse_stun", 3.0)) * mult), "r": _num(float(eff.get("rat_stun", 1.5)) * mult)})
		"sunbeam":
			return _t(loc, "exp.desc.spell.sunbeam", "{dmg} {dtype} damage to every enemy; reveals Shadow for {dur}s.", {"dmg": int(round(float(eff.get("damage", 10)) * mult)), "dtype": _dtype(loc, str(eff.get("damage_type", "Magic"))), "dur": _num(float(eff.get("reveal_shadow_duration", 8.0)) * mult)})
		"burn":
			return _t(loc, "exp.desc.spell.pepper", "Burns every enemy for {dps}/s over {dur}s.", {"dps": _num(float(eff.get("burn_dps", 2.0)) * mult), "dur": _num(float(eff.get("burn_duration", 4.0)))})
	return ""


static func _building_text(card_def: Dictionary, upgraded: bool, loc) -> String:
	var atype := str(card_def.get("aura_type", ""))
	var v := float(card_def.get("upgraded_aura_value" if upgraded else "aura_value", 0.0))
	var radius := int(card_def.get("aura_radius", 0))
	match atype:
		"attack_speed":
			return _t(loc, "exp.desc.bld.attack_speed", "Aura: cats within {radius} attack +{pct}% faster.", {"radius": radius, "pct": _pct(v)})
		"range_bonus":
			return _t(loc, "exp.desc.bld.range_bonus", "Aura: cats within {radius} gain +{pct}% range.", {"radius": radius, "pct": _pct(v)})
		"damage_bonus":
			return _t(loc, "exp.desc.bld.damage_bonus", "Aura: cats within {radius} deal +{pct}% damage.", {"radius": radius, "pct": _pct(v)})
		"kibble_per_wave":
			return _t(loc, "exp.desc.bld.kibble_per_wave", "+{n} Kibble after every wave.", {"n": int(v)})
		"heal_lives":
			return _t(loc, "exp.desc.bld.heal_lives", "Restores {n} lives after every wave.", {"n": int(v)})
		"energy_per_wave":
			return _t(loc, "exp.desc.bld.energy_per_wave", "+{n} max Energy each wave.", {"n": int(v)})
	return ""
