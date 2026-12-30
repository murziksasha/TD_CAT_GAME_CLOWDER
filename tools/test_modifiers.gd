extends SceneTree

const SimConstants = preload("res://sim/constants.gd")
const SimMatch = preload("res://sim/match.gd")
const SimSaveManager = preload("res://sim/save_manager.gd")

var campaign: Dictionary = {}
var modifiers: Dictionary = {}
var sunny_map: Dictionary = {}
var pip: Dictionary = {}
var levels: Dictionary = {}

func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}

func _groups(round_root: Dictionary, round_number: int) -> Array:
	var rounds = round_root.get("rounds", {})
	var value = rounds.get(str(round_number), [])
	return value if value is Array else []

func _coat_count(round_root: Dictionary, round_number: int, coat: String) -> int:
	var total := 0
	for group in _groups(round_root, round_number):
		if group is Dictionary and str(group.get("coat", "")) == coat:
			total += int(group.get("count", 0))
	return total

func _rat_groups(round_root: Dictionary, round_number: int, rat_id: String) -> Array:
	var found: Array = []
	for group in _groups(round_root, round_number):
		if group is Dictionary and str(group.get("rat", "")) == rat_id:
			found.append(group)
	return found

func _make(mode: int, modifier_id: String) -> SimMatch:
	var sim := SimMatch.new()
	sim.setup(mode, 7, {}, {}, {"pip": pip}, {}, campaign, 0, sunny_map, modifier_id, modifiers)
	return sim

func _init() -> void:
	campaign = _load_json("res://content/rounds/campaign.json")
	modifiers = _load_json("res://content/modifiers.json")
	sunny_map = _load_json("res://content/maps/sunny_gutter.json")
	pip = _load_json("res://content/cats/pip.json")
	levels = _load_json("res://content/levels.json")
	var porcelain_28 := _coat_count(campaign, 28, "porcelain")
	var porcelain_32 := _coat_count(campaign, 32, "porcelain")
	assert(porcelain_28 == 0, "Authored round 28 has no Porcelain")
	assert(porcelain_32 > 0, "Authored round 32 has Porcelain")

	var plain := _make(SimConstants.GameMode.SUNNY, "")
	assert(plain.lives == 200 and plain.max_lives == 200, "Sunny lives stay 200 with no modifier")
	assert(plain.economy.ruleset_pop_income_multiplier == 1.0, "Pop income stays 1 with no modifier")
	assert(plain.active_modifier == "", "Empty modifier id stays empty")
	assert(str(plain.replay.to_dict().get("modifier", "missing")) == "", "Replay header records an empty modifier")
	assert(_coat_count(plain.round_data, 28, "porcelain") == 0, "Round 28 stays free of Porcelain")
	assert(_coat_count(plain.round_data, 32, "porcelain") == porcelain_32, "Round 32 Porcelain is unchanged")
	assert(_rat_groups(plain.round_data, 40, "burrow").size() == 1, "Round 40 keeps its one Burrow")
	assert(bool(_rat_groups(plain.round_data, 40, "burrow")[0].get("sunny_reduced_hp", false)), "Sunny Burrow keeps reduced body HP")
	assert(_rat_groups(plain.round_data, 38, "burrow").is_empty(), "Round 38 has no Burrow without Alternate Warrens")

	var warrens := _make(SimConstants.GameMode.SUNNY, "alternate_warrens")
	assert(warrens.active_modifier == "alternate_warrens")
	assert(str(warrens.replay.to_dict().get("modifier", "")) == "alternate_warrens", "Replay header records Alternate Warrens")
	assert(_coat_count(warrens.round_data, 28, "porcelain") == porcelain_32, "Round 28 receives the round-32 Porcelain groups")
	assert(_coat_count(warrens.round_data, 32, "porcelain") == porcelain_32 + 4, "Round 32 gains 4 Porcelain")
	assert(_rat_groups(warrens.round_data, 38, "burrow").size() == 1, "Burrow arrives on round 38")
	assert(bool(_rat_groups(warrens.round_data, 38, "burrow")[0].get("sunny_reduced_hp", false)), "Moved Sunny Burrow keeps reduced body HP")
	assert(_rat_groups(warrens.round_data, 40, "burrow").is_empty(), "The first Burrow leaves round 40")
	assert(_rat_groups(warrens.round_data, 58, "bristle").size() >= 1, "Bristle arrives on round 58")
	assert(_rat_groups(warrens.round_data, 60, "bristle").is_empty(), "The first Bristle leaves round 60")
	assert(_rat_groups(warrens.round_data, 78, "monarch").size() >= 1, "Monarch arrives on round 78")
	assert(_rat_groups(warrens.round_data, 88, "dusk").size() >= 1, "Dusk arrives on round 88")
	assert(_rat_groups(warrens.round_data, 90, "dusk").is_empty(), "The first Dusk leaves round 90")
	assert(_rat_groups(warrens.round_data, 98, "matriarch").size() == 1, "Matriarch arrives on round 98")
	assert(_rat_groups(warrens.round_data, 100, "matriarch").is_empty(), "Matriarch leaves round 100")
	assert(bool(_groups(warrens.round_data, 5)[0].get("gnaw", false)), "Round 5's first group gains Gnaw")
	assert(not bool(_groups(campaign, 5)[0].get("gnaw", false)), "Authored round 5 is not mutated")
	assert(not bool(_groups(warrens.round_data, 1)[0].get("gnaw", false)), "Round 1 does not gain Gnaw")
	assert(_coat_count(campaign, 28, "porcelain") == 0, "Modifier setup copies the round script")

	var nets := _make(SimConstants.GameMode.SUNNY, "full_nets")
	assert(nets.economy.ruleset_pop_income_multiplier == 2.0, "Full Nets doubles pop income")
	var paid_plain := plain.economy.add_pop_damage(8, 1)
	var paid_nets := nets.economy.add_pop_damage(8, 1)
	assert(paid_nets == paid_plain * 2, "A pop pays twice under Full Nets")
	var burrows := _rat_groups(nets.round_data, 40, "burrow")
	assert(burrows.size() == 2, "Round 40 sends two Burrows")
	var reduced := 0
	for group in burrows:
		if bool(group.get("sunny_reduced_hp", false)):
			reduced += 1
	assert(reduced == 1, "The authored Sunny Burrow keeps reduced body HP")

	assert(_make(SimConstants.GameMode.SUNNY, "short_leash").lives == 100, "Short Leash halves Sunny lives to 100")
	assert(_make(SimConstants.GameMode.ALLEY, "short_leash").lives == 75, "Short Leash halves Alley lives to 75")
	assert(_make(SimConstants.GameMode.NIGHT, "short_leash").lives == 50, "Short Leash halves Night lives to 50")
	assert(_make(SimConstants.GameMode.LAST_WHISKER, "short_leash").lives == 1, "Last Whisker stays at 1 life")
	var bare := _make(SimConstants.GameMode.BARE_PAW, "short_leash")
	assert(bare.lives == 1, "Bare Paw stays at 1 life")
	assert(not bare.economy.allow_selling, "Bare Paw still disables selling")
	var placed = bare.place_tower("pip", Vector2(200, 200))
	assert(placed != null, "Pip can be placed for the sell check")
	assert(bare.sell_tower(placed) == 0, "Bare Paw rejects the sell")
	assert(bare.towers.size() == 1, "A rejected sell leaves the cat on the map")
	assert(str(bare.use_trick("tuna_strike").get("reason", "")) == "bare_paw", "Bare Paw rejects a trick")

	var mgr := SimSaveManager.new()
	var early_lost := mgr.record_match_completion("modifier_loss_early", 0, 5, false, {}, levels, 0, "full_nets")
	assert(not bool(mgr.data.get("medals", {}).get("modifier_loss_early", {}).get("full_nets", false)), "An early loss does not award the modifier medal")
	assert(int(early_lost.get("fishcoin_gained", 0)) == 0, "A pre-milestone loss pays no Fishcoin")
	var lost := mgr.record_match_completion("modifier_loss", 0, 10, false, {}, levels, 0, "full_nets")
	assert(not bool(mgr.data.get("medals", {}).get("modifier_loss", {}).get("full_nets", false)), "A loss does not award the modifier medal")
	assert(int(lost.get("consolation_fishcoin", 0)) > 0, "A milestone loss pays defeat consolation Fishcoin")
	mgr.record_match_completion("modifier_plain", 0, 40, true, {}, levels, 0, "")
	assert(mgr.data["medals"]["modifier_plain"]["sunny"] == true, "A plain clear still awards the mode medal")
	assert(mgr.data["medals"]["modifier_plain"]["full_nets"] == false, "A plain clear leaves the modifier pip empty")
	mgr.record_match_completion("modifier_nets", 0, 40, true, {}, levels, 0, "full_nets")
	assert(mgr.data["medals"]["modifier_nets"]["full_nets"] == true, "Full Nets victory lights that pip")
	assert(mgr.data["medals"]["modifier_nets"]["alternate_warrens"] == false, "Full Nets victory leaves Alternate Warrens empty")
	assert(mgr.data["medals"]["modifier_nets"]["sunny"] == true, "The mode medal still lights beside the modifier")

	print("[PASS] Map modifiers verified.")
	quit(0)
