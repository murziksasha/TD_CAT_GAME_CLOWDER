# Clowder: Alley Siege - Custom Map Sharing (.clowdermap & Shareable Base64 Codes)
# Strict validation of bounds, path connectivity, placement areas, size limits, and SHA-256 checksums.
class_name SimCustomMapIO
extends RefCounted

const FORMAT_ID: String = "clowdermap"
const FORMAT_VERSION: int = 1
const CODE_PREFIX: String = "CLOWDERMAP1:"
const CHECKSUM_SALT: String = "clowder_map_v1_salt"

const MAX_RAW_BYTES: int = 65536
const MAX_DECOMPRESSED_BYTES: int = 131072
const MAX_WAYPOINTS: int = 120
const MAX_PERCHES: int = 40
const MAX_OBSTACLES: int = 30
const MAX_WATER_ZONES: int = 8
const MIN_PATH_LENGTH: float = 300.0
const ARENA_W: float = 1280.0
const ARENA_H: float = 720.0

var dir_override: String = ""

func _maps_dir() -> String:
	return dir_override if not dir_override.is_empty() else "user://custom_maps"

static func _compute_checksum(map_dict: Dictionary) -> String:
	var canonical = JSON.parse_string(JSON.stringify(map_dict))
	return (JSON.stringify(canonical, "", true) + CHECKSUM_SALT).sha256_text()

static func validate_map_dict(data: Variant) -> Dictionary:
	if not (data is Dictionary):
		return {"ok": false, "reason": "NOT_A_DICTIONARY"}
	var map_d: Dictionary = data
	var mid := str(map_d.get("id", "")).strip_edges()
	var id_re := RegEx.new()
	id_re.compile("^[a-z0-9_]{3,40}$")
	if id_re.search(mid) == null:
		return {"ok": false, "reason": "INVALID_ID"}
	var mname := str(map_d.get("name", "")).strip_edges()
	if mname.is_empty() or mname.length() > 60:
		return {"ok": false, "reason": "INVALID_NAME"}

	# Validate paths (supports [{"waypoints": [[x,y], ...]}] or [{"points": [{"x":..,"y":..}]}])
	var paths = map_d.get("paths", [])
	if not (paths is Array) or paths.is_empty() or paths.size() > 4:
		return {"ok": false, "reason": "INVALID_PATHS"}

	var total_length := 0.0
	var all_segments: Array = []
	for p_entry in paths:
		if not (p_entry is Dictionary):
			return {"ok": false, "reason": "INVALID_PATH_ENTRY"}
		var raw_pts = p_entry.get("waypoints", p_entry.get("points", []))
		if not (raw_pts is Array) or raw_pts.size() < 2 or raw_pts.size() > MAX_WAYPOINTS:
			return {"ok": false, "reason": "INVALID_WAYPOINT_COUNT"}
		var pts: Array[Vector2] = []
		for pt in raw_pts:
			var vx := -1.0
			var vy := -1.0
			if pt is Array and pt.size() >= 2:
				vx = float(pt[0])
				vy = float(pt[1])
			elif pt is Dictionary and pt.has("x") and pt.has("y"):
				vx = float(pt["x"])
				vy = float(pt["y"])
			else:
				return {"ok": false, "reason": "INVALID_WAYPOINT_FORMAT"}
			if is_nan(vx) or is_inf(vx) or is_nan(vy) or is_inf(vy):
				return {"ok": false, "reason": "NON_FINITE_COORD"}
			if vx < 0.0 or vx > ARENA_W or vy < 0.0 or vy > ARENA_H:
				return {"ok": false, "reason": "WAYPOINT_OUT_OF_BOUNDS"}
			pts.append(Vector2(vx, vy))
		for i in range(pts.size() - 1):
			var seg_len := pts[i].distance_to(pts[i + 1])
			if seg_len < 4.0:
				return {"ok": false, "reason": "DEGENERATE_SEGMENT"}
			total_length += seg_len
			all_segments.append([pts[i], pts[i + 1]])

	if total_length < MIN_PATH_LENGTH:
		return {"ok": false, "reason": "PATH_TOO_SHORT"}

	# Validate placement_zones (perches, water)
	var zones = map_d.get("placement_zones", {})
	if not (zones is Dictionary):
		return {"ok": false, "reason": "INVALID_ZONES"}
	var perches = zones.get("perches", [])
	if perches is Array:
		if perches.size() > MAX_PERCHES:
			return {"ok": false, "reason": "TOO_MANY_PERCHES"}
		for pe in perches:
			if not (pe is Dictionary):
				return {"ok": false, "reason": "INVALID_PERCH"}
			var px := float(pe.get("x", -1.0))
			var py := float(pe.get("y", -1.0))
			if px < 0.0 or px > ARENA_W or py < 0.0 or py > ARENA_H:
				return {"ok": false, "reason": "PERCH_OUT_OF_BOUNDS"}
	var water = zones.get("water", [])
	if water is Array:
		if water.size() > MAX_WATER_ZONES:
			return {"ok": false, "reason": "TOO_MANY_WATER_ZONES"}
		for wz in water:
			if not (wz is Dictionary):
				return {"ok": false, "reason": "INVALID_WATER"}
			var wx := float(wz.get("x", -1.0))
			var wy := float(wz.get("y", -1.0))
			var wr := float(wz.get("radius", 0.0))
			if wx < 0.0 or wx > ARENA_W or wy < 0.0 or wy > ARENA_H or wr < 10.0 or wr > 200.0:
				return {"ok": false, "reason": "WATER_OUT_OF_BOUNDS"}

	# Validate obstacles
	var obs = map_d.get("obstacles", [])
	if obs is Array:
		if obs.size() > MAX_OBSTACLES:
			return {"ok": false, "reason": "TOO_MANY_OBSTACLES"}
		for ob in obs:
			if not (ob is Dictionary):
				return {"ok": false, "reason": "INVALID_OBSTACLE"}
			var bx := float(ob.get("x", ob.get("base", {}).get("x", 0.0)))
			var by := float(ob.get("y", ob.get("base", {}).get("y", 0.0)))
			if bx < 0.0 or bx > ARENA_W or by < 0.0 or by > ARENA_H:
				return {"ok": false, "reason": "OBSTACLE_OUT_OF_BOUNDS"}

	# Verify at least one valid off-path cat placement spot exists in the arena
	var has_placement := false
	for gx in range(80, 1200, 120):
		for gy in range(100, 620, 100):
			var probe := Vector2(float(gx), float(gy))
			var clear := true
			for seg in all_segments:
				var d := _dist_to_segment(probe, seg[0], seg[1])
				if d < 36.0:
					clear = false
					break
			if clear:
				has_placement = true
				break
		if has_placement:
			break
	if not has_placement:
		return {"ok": false, "reason": "NO_VALID_PLACEMENT_AREA"}

	return {"ok": true, "reason": "OK", "path_length": total_length}

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func build_envelope(map_dict: Dictionary) -> Dictionary:
	var check := validate_map_dict(map_dict)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "INVALID"))}
	var copy := map_dict.duplicate(true)
	copy["family"] = "player"
	var env := {
		"format": FORMAT_ID,
		"version": FORMAT_VERSION,
		"checksum": _compute_checksum(copy),
		"map": copy
	}
	return {"ok": true, "envelope": env}

static func export_to_json_string(map_dict: Dictionary) -> Dictionary:
	var res := build_envelope(map_dict)
	if not bool(res.get("ok", false)):
		return res
	var txt := JSON.stringify(res["envelope"], "  ")
	if txt.to_utf8_buffer().size() > MAX_RAW_BYTES:
		return {"ok": false, "reason": "MAP_TOO_LARGE"}
	return {"ok": true, "json": txt}

static func import_from_json_string(raw_text: String) -> Dictionary:
	if raw_text.is_empty() or raw_text.to_utf8_buffer().size() > MAX_RAW_BYTES:
		return {"ok": false, "reason": "SIZE_LIMIT_EXCEEDED"}
	var parsed = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "INVALID_JSON"}
	if str(parsed.get("format", "")) != FORMAT_ID:
		return {"ok": false, "reason": "WRONG_FORMAT"}
	if int(parsed.get("version", 0)) != FORMAT_VERSION:
		return {"ok": false, "reason": "UNSUPPORTED_VERSION"}
	var map_d = parsed.get("map", null)
	if not (map_d is Dictionary):
		return {"ok": false, "reason": "MISSING_MAP"}
	var expected := _compute_checksum(map_d)
	if str(parsed.get("checksum", "")) != expected:
		return {"ok": false, "reason": "CHECKSUM_MISMATCH"}
	var v := validate_map_dict(map_d)
	if not bool(v.get("ok", false)):
		return v
	return {"ok": true, "reason": "OK", "map": map_d.duplicate(true), "path_length": v.get("path_length", 0.0)}

static func export_to_share_code(map_dict: Dictionary) -> Dictionary:
	var jres := export_to_json_string(map_dict)
	if not bool(jres.get("ok", false)):
		return jres
	var raw_bytes: PackedByteArray = str(jres["json"]).to_utf8_buffer()
	var comp := raw_bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	# Prepend 4-byte little-endian uncompressed size header for safe bounded decompression
	var hdr := PackedByteArray()
	hdr.resize(4)
	hdr.encode_u32(0, raw_bytes.size())
	var payload := PackedByteArray()
	payload.append_array(hdr)
	payload.append_array(comp)
	return {"ok": true, "code": CODE_PREFIX + Marshalls.raw_to_base64(payload)}

static func import_from_share_code(code: String) -> Dictionary:
	var trimmed := code.strip_edges()
	if not trimmed.begins_with(CODE_PREFIX):
		return {"ok": false, "reason": "INVALID_PREFIX"}
	var b64 := trimmed.substr(CODE_PREFIX.length())
	if b64.is_empty() or b64.length() > MAX_RAW_BYTES:
		return {"ok": false, "reason": "CODE_SIZE_LIMIT"}
	var payload: PackedByteArray = Marshalls.base64_to_raw(b64)
	if payload.size() <= 4:
		return {"ok": false, "reason": "MALFORMED_BASE64"}
	var orig_size := int(payload.decode_u32(0))
	if orig_size <= 0 or orig_size > MAX_DECOMPRESSED_BYTES:
		return {"ok": false, "reason": "DECOMPRESSED_SIZE_LIMIT"}
	var comp := payload.slice(4)
	var raw := comp.decompress(orig_size, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return {"ok": false, "reason": "DECOMPRESS_FAILED"}
	return import_from_json_string(raw.get_string_from_utf8())

func export_file(map_dict: Dictionary, path: String) -> Dictionary:
	var res := export_to_json_string(map_dict)
	if not bool(res.get("ok", false)):
		return res
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "reason": "FILE_WRITE_FAILED"}
	f.store_string(str(res["json"]))
	f.close()
	return {"ok": true, "path": path}

func import_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "FILE_NOT_FOUND"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "reason": "FILE_READ_FAILED"}
	var txt := f.get_as_text()
	f.close()
	return import_from_json_string(txt)

func save_custom_map(map_dict: Dictionary) -> Dictionary:
	var res := export_to_json_string(map_dict)
	if not bool(res.get("ok", false)):
		return res
	var d := _maps_dir()
	DirAccess.make_dir_recursive_absolute(d)
	var mid := str(map_dict.get("id", ""))
	var path := "%s/%s.clowdermap" % [d, mid]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "reason": "FILE_WRITE_FAILED"}
	f.store_string(str(res["json"]))
	f.close()
	return {"ok": true, "id": mid, "path": path}

func list_custom_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := _maps_dir()
	if not DirAccess.dir_exists_absolute(d):
		return out
	var dir := DirAccess.open(d)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".clowdermap"):
			var imp := import_file("%s/%s" % [d, fn])
			if bool(imp.get("ok", false)):
				var m: Dictionary = imp["map"]
				m["_path_length"] = float(imp.get("path_length", 0.0))
				out.append(m)
		fn = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a, b): return str(a.get("name", "")) < str(b.get("name", "")))
	return out

func delete_custom_map(map_id: String) -> bool:
	var path := "%s/%s.clowdermap" % [_maps_dir(), map_id]
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(path) == OK
	return false
