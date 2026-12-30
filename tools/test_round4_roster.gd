extends SceneTree

const SimMatch = preload("res://sim/match.gd")
const SimConstants = preload("res://sim/constants.gd")

func _fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}

func _find_spot(m: SimMatch, cat_id: String, start_x: float, start_y: float) -> Vector2:
	for y in range(int(start_y), 640, 28):
		for x in range(int(start_x), 1100, 28):
			var p := Vector2(float(x), float(y))
			if m.can_place_tower_at(cat_id, p).get("valid", false):
				return p
	return Vector2(start_x, start_y)

func _initialize() -> void:
	var mice := _load_json("res://content/mice.json")
	var rats := _load_json("res://content/rats.json")
	var rounds := _load_json("res://content/rounds/sunny.json")
	var map_data := _load_json("res://content/maps/sunny_gutter.json")
	var cats := {
		"cinder": _load_json("res://content/cats/cinder.json"),
		"vesper": _load_json("res://content/cats/vesper.json"),
		"pip": _load_json("res://content/cats/pip.json")
	}
	var heroes := {
		"clover": _load_json("res://content/heroes/clover.json"),
		"mittens": _load_json("res://content/heroes/mittens.json")
	}

	var m := SimMatch.new()
	m.setup(SimConstants.GameMode.SUNNY, 4242, mice, rats, cats, heroes, rounds, 50000, map_data)

	# Place Cinder (Blast / Hunt) and upgrade across paths
	var cinder := m.place_tower("cinder", _find_spot(m, "cinder", 140, 100))
	if cinder == null:
		_fail("Failed to place Cinder tower")
	if cinder.damage_type != SimConstants.DamageType.BLAST:
		_fail("Cinder damage_type expected BLAST, got %d" % cinder.damage_type)
	if not m.upgrade_tower(cinder, "path_a"):
		_fail("Failed to upgrade Cinder path_a")

	# Place Vesper (Void / Myth) and verify Void bypasses Claw/Blast/Magic immunities
	var vesper := m.place_tower("vesper", _find_spot(m, "vesper", 240, 100))
	if vesper == null:
		_fail("Failed to place Vesper tower")
	if vesper.damage_type != SimConstants.DamageType.VOID:
		_fail("Vesper damage_type expected VOID, got %d" % vesper.damage_type)
	if SimConstants.is_immune_to_damage(["Claw", "Blast", "Magic"], vesper.damage_type):
		_fail("Void damage must bypass Claw/Blast/Magic immunities")
	if not m.upgrade_tower(vesper, "path_b"):
		_fail("Failed to upgrade Vesper path_b")

	# Place Hero Captain Clover (Acid) and test both active abilities
	var clover := m.place_hero("clover", _find_spot(m, "cinder", 340, 100))
	if clover == null:
		_fail("Failed to place Hero Captain Clover")
	if clover.damage_type != SimConstants.DamageType.ACID:
		_fail("Clover damage_type expected ACID, got %d" % clover.damage_type)
	clover.add_xp(3000.0)
	if not clover.see_shadow:
		_fail("Clover level 10 should have see_shadow")
	if not m.trigger_hero_ability(1):
		_fail("Failed to trigger Clover ability_1 (Briar Tonic)")
	if m.ground_zones.is_empty():
		_fail("Briar Tonic should spawn an acid ground zone")
	if not m.trigger_hero_ability(2):
		_fail("Failed to trigger Clover ability_2 (Clover Volley)")
	if m.projectiles.size() < 5:
		_fail("Clover Volley should spawn 5 acid projectiles, got %d" % m.projectiles.size())

	# Step sim 60 ticks to verify no runtime errors
	m.start_next_round()
	for i in range(60):
		m.tick()

	print("[PASS] Round 4 roster verified: Cinder (Blast), Vesper (Void), Captain Clover (Acid hero + abilities).")
	quit(0)
