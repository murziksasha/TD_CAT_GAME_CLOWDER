# Headless GDScript Test for Round 5 Item 6: Custom Map Sharing (.clowdermap, Share Codes, Validation & Browser)
extends SceneTree

const SimCustomMapIO = preload("res://sim/custom_map_io.gd")
const SimLeaderboardManager = preload("res://sim/leaderboard_manager.gd")
const SimConstants = preload("res://sim/constants.gd")

var _failed: bool = false

func _fail(msg: String) -> void:
	_failed = true
	printerr("[FAIL] " + msg)
	quit(1)

func _valid_sample_map() -> Dictionary:
	return {
		"id": "lantern_alley_custom",
		"name": "Lantern Alley Custom",
		"band": "B",
		"paths": [
			{"id": "main", "waypoints": [[40, 120], [560, 120], [560, 460], [1160, 460]]}
		],
		"placement_zones": {
			"land": [{"x": 0, "y": 0, "width": 1280, "height": 720}],
			"water": [{"x": 860, "y": 220, "radius": 55}],
			"perches": [{"x": 300, "y": 80}, {"x": 620, "y": 280}]
		},
		"obstacles": [{"tag": "small", "cost": 50, "x": 1000, "y": 580}]
	}

func _initialize() -> void:
	var sample := _valid_sample_map()

	# 1. .clowdermap JSON export & import roundtrip + checksum tampering rejection
	var exp_json := SimCustomMapIO.export_to_json_string(sample)
	if not bool(exp_json.get("ok", false)):
		_fail("JSON export failed: " + str(exp_json))
	var imp_json := SimCustomMapIO.import_from_json_string(str(exp_json["json"]))
	if not bool(imp_json.get("ok", false)) or str(imp_json["map"]["id"]) != "lantern_alley_custom":
		_fail("JSON import roundtrip failed: " + str(imp_json))

	# Tamper with JSON name without updating checksum -> must reject CHECKSUM_MISMATCH
	var tampered := str(exp_json["json"]).replace("Lantern Alley Custom", "Hacked Map Name")
	var imp_tamper := SimCustomMapIO.import_from_json_string(tampered)
	if bool(imp_tamper.get("ok", true)) or str(imp_tamper.get("reason", "")) != "CHECKSUM_MISMATCH":
		_fail("Tampered .clowdermap was not rejected with CHECKSUM_MISMATCH: " + str(imp_tamper))

	# 2. Shareable base64-compressed code roundtrip
	var exp_code := SimCustomMapIO.export_to_share_code(sample)
	if not bool(exp_code.get("ok", false)) or not str(exp_code["code"]).begins_with("CLOWDERMAP1:"):
		_fail("Share code export failed: " + str(exp_code))
	var imp_code := SimCustomMapIO.import_from_share_code(str(exp_code["code"]))
	if not bool(imp_code.get("ok", false)) or str(imp_code["map"]["id"]) != "lantern_alley_custom":
		_fail("Share code import roundtrip failed: " + str(imp_code))

	# 3. Malformed & malicious input rejection
	if bool(SimCustomMapIO.import_from_share_code("INVALID_PREFIX:abc").get("ok", true)):
		_fail("Invalid prefix share code should fail")
	if bool(SimCustomMapIO.import_from_share_code("CLOWDERMAP1:not_valid_base64!!!").get("ok", true)):
		_fail("Malformed base64 share code should fail")
	if bool(SimCustomMapIO.import_from_json_string("{broken json").get("ok", true)):
		_fail("Broken JSON should fail")

	# Path traversal / malicious ID
	var bad_id := _valid_sample_map()
	bad_id["id"] = "../../etc/passwd"
	if str(SimCustomMapIO.validate_map_dict(bad_id).get("reason", "")) != "INVALID_ID":
		_fail("Malicious path-traversal ID should fail with INVALID_ID")

	# Out-of-bounds waypoint
	var bad_bounds := _valid_sample_map()
	bad_bounds["paths"][0]["waypoints"][1] = [5000, 120]
	if str(SimCustomMapIO.validate_map_dict(bad_bounds).get("reason", "")) != "WAYPOINT_OUT_OF_BOUNDS":
		_fail("Out-of-bounds waypoint should fail")

	# Too-short path
	var short_path := _valid_sample_map()
	short_path["paths"][0]["waypoints"] = [[100, 100], [150, 100]]
	if str(SimCustomMapIO.validate_map_dict(short_path).get("reason", "")) != "PATH_TOO_SHORT":
		_fail("Short path should fail with PATH_TOO_SHORT")

	# 4. Custom map storage browser + leaderboard compatibility
	var tmp_dir := "/tmp/clowder_test_custom_maps"
	var io := SimCustomMapIO.new()
	io.dir_override = tmp_dir
	var saved: Dictionary = io.save_custom_map(sample)
	if not bool(saved.get("ok", false)):
		_fail("save_custom_map failed: " + str(saved))
	var listed: Array = io.list_custom_maps()
	if listed.size() != 1 or str(listed[0]["id"]) != "lantern_alley_custom":
		_fail("list_custom_maps did not return saved map")

	var tmp_lb := "/tmp/clowder_test_cm_lb.json"
	if FileAccess.file_exists(tmp_lb):
		DirAccess.remove_absolute(tmp_lb)
	var lb := SimLeaderboardManager.new()
	lb.save_path_override = tmp_lb
	lb.load_leaderboard()
	lb.record_match("MapMaker", "custom_lantern_alley_custom", "beginner", SimConstants.GameMode.SUNNY, 40, 40, 200, 1500, true, "mittens", true)
	var cm_top := lb.get_top_100("custom_lantern_alley_custom")
	if cm_top.size() != 1:
		_fail("Custom map leaderboard entry not found")

	io.delete_custom_map("lantern_alley_custom")
	DirAccess.remove_absolute(tmp_lb)
	if _failed:
		quit(1)
		return
	print("[PASS] Custom Map Sharing (.clowdermap, base64-deflate share codes, checksum/bounds/malicious validation & browser) verified.")
	quit(0)
