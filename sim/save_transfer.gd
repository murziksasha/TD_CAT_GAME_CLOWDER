# Clowder: Alley Siege - Safe Save Profile Export & Import
# Validates checksums, migrates older schema versions, and never overwrites
# the active profile or backup on invalid/corrupted input.
class_name SimSaveTransfer
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")

const EXPORT_FORMAT: String = "clowder_profile_export"
const CURRENT_EXPORT_VERSION: int = 2
const DEFAULT_EXPORT_PATH: String = "user://clowder_profile_export.json"

static func export_profile(save_mgr: SimSaveManager, dest_path: String = DEFAULT_EXPORT_PATH) -> Dictionary:
	if save_mgr == null:
		return {"ok": false, "reason": "no_save_manager", "path": dest_path}
	var target := dest_path.strip_edges()
	if target.is_empty():
		target = DEFAULT_EXPORT_PATH
	var payload: Dictionary = save_mgr.data.duplicate(true)
	var checksum := save_mgr.compute_checksum(payload)
	var envelope := {
		"format": EXPORT_FORMAT,
		"version": CURRENT_EXPORT_VERSION,
		"checksum": checksum,
		"payload": payload
	}
	var json_text := JSON.stringify(envelope, "  ")
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "reason": "write_failed", "path": target}
	f.store_string(json_text)
	f.flush()
	f.close()
	return {
		"ok": true,
		"path": target,
		"checksum": checksum,
		"bytes": json_text.length()
	}

static func inspect_import_file(save_mgr: SimSaveManager, src_path: String) -> Dictionary:
	if save_mgr == null:
		return {"ok": false, "reason": "no_save_manager"}
	var target := src_path.strip_edges()
	if target.is_empty() or not FileAccess.file_exists(target):
		return {"ok": false, "reason": "file_not_found"}
	var f := FileAccess.open(target, FileAccess.READ)
	if f == null:
		return {"ok": false, "reason": "open_failed"}
	var text := f.get_as_text()
	f.close()

	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "invalid_json"}

	var version := int(parsed.get("version", 0))
	if version < 1 or version > CURRENT_EXPORT_VERSION:
		return {"ok": false, "reason": "unsupported_version", "version": version}

	if parsed.has("format") and str(parsed.get("format", "")) != EXPORT_FORMAT:
		return {"ok": false, "reason": "invalid_format"}

	var payload = parsed.get("payload", null)
	if not (payload is Dictionary):
		return {"ok": false, "reason": "missing_payload"}

	var checksum := str(parsed.get("checksum", ""))
	if checksum.is_empty() or not save_mgr.verify_checksum(payload, checksum):
		return {"ok": false, "reason": "checksum_mismatch"}

	var migrated: Dictionary = save_mgr._migrate_profile_schema(payload)
	var acc: Dictionary = migrated.get("account", {})
	var eco: Dictionary = migrated.get("economy", {})
	return {
		"ok": true,
		"version": version,
		"checksum": checksum,
		"payload": migrated,
		"summary": {
			"level": int(acc.get("level", 1)),
			"fishcoin": int(eco.get("fishcoin", 0)),
			"golden_bones": int(eco.get("golden_bones", 0))
		}
	}

static func commit_import_file(save_mgr: SimSaveManager, src_path: String, confirmed: bool = false) -> Dictionary:
	if not confirmed:
		return {"ok": false, "reason": "confirmation_required"}
	var check := inspect_import_file(save_mgr, src_path)
	if not bool(check.get("ok", false)):
		return check
	# Preserve a backup of the current valid profile before overwriting
	var prev_data: Dictionary = save_mgr.data.duplicate(true)
	save_mgr.data = (check["payload"] as Dictionary).duplicate(true)
	if not save_mgr.save_profile():
		save_mgr.data = prev_data
		return {"ok": false, "reason": "save_failed"}
	return {
		"ok": true,
		"version": int(check.get("version", 1)),
		"summary": check.get("summary", {})
	}
