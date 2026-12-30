# Headless GDScript Test for Round 3: Audio, Accessibility, Settings Migration, Key Rebinding & Save Export/Import
extends SceneTree

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimSaveTransfer = preload("res://sim/save_transfer.gd")
const PresentationAccessibility = preload("res://presentation/accessibility.gd")
const PresentationAudio = preload("res://presentation/audio.gd")
const PresentationMusicPlayer = preload("res://presentation/music_player.gd")

func _init() -> void:
	print("==================================================")
	print("  CLOWDER: ROUND 3 AUDIO, ACCESS & SAVE TESTS     ")
	print("==================================================")

	# 1. Settings persistence & legacy schema migration
	var mgr := SimSaveManager.new()
	var tmp_save := "user://test_r3_profile.json"
	var tmp_bak := "user://test_r3_profile.json.bak"
	var tmp_tmp := "user://test_r3_profile.json.tmp"
	var tmp_exp := "user://test_r3_export.json"
	var tmp_bad := "user://test_r3_bad_export.json"
	for p in [tmp_save, tmp_bak, tmp_tmp, tmp_exp, tmp_bad]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	mgr.save_path_override = tmp_save
	mgr.backup_path_override = tmp_bak
	mgr.tmp_path_override = tmp_tmp

	var legacy_payload := {
		"account": {"level": 7, "xp": 1200},
		"economy": {"fishcoin": 345, "golden_bones": 9},
		"settings": {
			"audio_volume": 0.45,
			"text_scale": 125,
			"vfx_reduced": true,
			"language": "uk"
		}
	}
	var migrated := mgr._migrate_profile_schema(legacy_payload)
	var ms: Dictionary = migrated["settings"]
	assert(is_equal_approx(float(ms["audio_master_volume"]), 0.45), "Legacy audio_volume migrated to audio_master_volume")
	assert(int(ms["ui_scale"]) == 125 and int(ms["text_scale"]) == 125, "Legacy text_scale migrated to ui_scale")
	assert(bool(ms["reduce_flashing"]) == true and bool(ms["vfx_reduced"]) == true, "Legacy vfx_reduced migrated to reduce_flashing")
	assert(str(ms["colorblind_mode"]) == "none", "Default colorblind_mode populated")
	assert(bool(ms["high_contrast_path"]) == false, "Default high_contrast_path populated")
	print("[PASS] Settings legacy schema migration verified")

	# 2. Colorblind palette mapping & immunity patterns
	var coats := ["rust", "slate", "moss", "grain", "sugar", "soot", "frost", "ink", "iron", "marble", "prism", "porcelain"]
	for mode in PresentationAccessibility.VALID_COLORBLIND_MODES:
		var seen: Dictionary = {}
		for c in coats:
			var col := PresentationAccessibility.get_coat_color(c, mode)
			assert(col.a > 0.9, "Valid opaque coat color for %s/%s" % [mode, c])
			seen[col.to_html()] = true
		assert(seen.size() == coats.size(), "All 12 coats distinct in %s palette" % mode)
	assert(PresentationAccessibility.get_coat_color("moss", "deuteranopia") != PresentationAccessibility.get_coat_color("moss", "none"), "Deuteranopia remaps moss color")
	assert(PresentationAccessibility.get_coat_color("grain", "tritanopia") != PresentationAccessibility.get_coat_color("grain", "none"), "Tritanopia remaps grain color")
	for imm_coat in ["iron", "soot", "frost", "ink", "prism", "marble"]:
		var pat := PresentationAccessibility.get_immunity_pattern(imm_coat)
		assert(not pat.is_empty() and not str(pat.get("pattern", "")).is_empty(), "Immunity pattern exists for %s" % imm_coat)
	assert(PresentationAccessibility.clamp_ui_scale(50) == 80, "UI scale lower clamp 80%")
	assert(PresentationAccessibility.clamp_ui_scale(220) == 150, "UI scale upper clamp 150%")
	print("[PASS] Colorblind palettes, immunity patterns & UI scale clamps verified")

	# 3. Key rebinding via InputMap & persistence
	var kb := PresentationAccessibility.default_keybindings()
	PresentationAccessibility.apply_keybindings(kb)
	assert(InputMap.has_action("clowder_start_wave"), "InputMap has clowder_start_wave")
	assert(InputMap.has_action("clowder_sell"), "InputMap has clowder_sell")
	kb = PresentationAccessibility.rebind_action(kb, "clowder_start_wave", KEY_ENTER)
	assert(int(kb["clowder_start_wave"]) == KEY_ENTER, "Rebound start wave to Enter")
	# Swap conflict test: rebind sell to KEY_ENTER -> start_wave should get old sell key
	var prev_sell := int(kb["clowder_sell"])
	kb = PresentationAccessibility.rebind_action(kb, "clowder_sell", KEY_ENTER)
	assert(int(kb["clowder_sell"]) == KEY_ENTER, "Sell rebound to Enter")
	assert(int(kb["clowder_start_wave"]) == prev_sell, "Conflict swapped cleanly instead of unbinding")
	var evs := InputMap.action_get_events("clowder_sell")
	assert(evs.size() == 1 and (evs[0] as InputEventKey).keycode == KEY_ENTER, "InputMap updated for clowder_sell")
	print("[PASS] Key rebinding & InputMap persistence verified")

	# 4. Audio mixer & music state mapping
	var audio := PresentationAudio.new()
	audio.apply_settings({
		"audio_master_volume": 0.5,
		"audio_music_volume": 0.8,
		"audio_sfx_volume": 0.6,
		"audio_master_muted": false,
		"audio_music_muted": true,
		"audio_sfx_muted": false
	})
	assert(is_equal_approx(audio.effective_sfx_gain(), 0.30), "SFX effective gain = master * sfx")
	assert(is_equal_approx(audio.music_player.effective_linear_gain(), 0.0), "Muted music gain = 0")
	assert(PresentationMusicPlayer.state_for_map("winter_rooftops") == "ward_rooftops", "Winter rooftops maps to rooftops track")
	assert(PresentationMusicPlayer.state_for_map("sewer_sluiceways") == "ward_night", "Sewer sluiceways maps to night track")
	assert(PresentationMusicPlayer.state_for_map("sunny_gutter") == "ward_market", "Sunny gutter maps to market track")
	for track_path in PresentationMusicPlayer.TRACKS.values():
		assert(FileAccess.file_exists(str(track_path)), "Music track exists: %s" % str(track_path))
	print("[PASS] Audio mixer, mute states & OGG track assets verified")

	# 5. Save Export / Import with checksum, confirmation & backup safety
	mgr.data = mgr.get_default_profile()
	mgr.data["account"]["level"] = 12
	mgr.data["economy"]["fishcoin"] = 900
	mgr.data["economy"]["golden_bones"] = 14
	mgr.data["settings"]["colorblind_mode"] = "protanopia"
	mgr.data["settings"]["keybindings"] = kb
	assert(mgr.save_profile(), "Saved initial profile")

	var exp_res := SimSaveTransfer.export_profile(mgr, tmp_exp)
	assert(bool(exp_res.get("ok", false)), "Export succeeded")
	assert(FileAccess.file_exists(tmp_exp), "Export file created")

	# Modify active profile, then reject unconfirmed import
	mgr.data["economy"]["fishcoin"] = 50
	mgr.save_profile()
	var unconf := SimSaveTransfer.commit_import_file(mgr, tmp_exp, false)
	assert(not bool(unconf.get("ok", false)) and str(unconf.get("reason", "")) == "confirmation_required", "Unconfirmed import blocked")
	assert(int(mgr.data["economy"]["fishcoin"]) == 50, "Active profile untouched when unconfirmed")

	# Tampered checksum must fail and NOT overwrite active profile or backup
	var f_read := FileAccess.open(tmp_exp, FileAccess.READ)
	var raw_txt := f_read.get_as_text()
	f_read.close()
	var f_bad := FileAccess.open(tmp_bad, FileAccess.WRITE)
	f_bad.store_string(raw_txt.replace("900", "999999"))
	f_bad.close()
	var bad_imp := SimSaveTransfer.commit_import_file(mgr, tmp_bad, true)
	assert(not bool(bad_imp.get("ok", false)) and str(bad_imp.get("reason", "")) == "checksum_mismatch", "Tampered save rejected")
	assert(int(mgr.data["economy"]["fishcoin"]) == 50, "Active profile untouched on tampered import")

	# Valid confirmed import succeeds and restores exported profile + settings
	var ok_imp := SimSaveTransfer.commit_import_file(mgr, tmp_exp, true)
	assert(bool(ok_imp.get("ok", false)), "Confirmed valid import succeeded")
	assert(int(mgr.data["economy"]["fishcoin"]) == 900, "Imported fishcoin restored")
	assert(int(mgr.data["economy"]["golden_bones"]) == 14, "Imported golden_bones restored")
	assert(str(mgr.data["settings"]["colorblind_mode"]) == "protanopia", "Imported colorblind_mode restored")
	assert(FileAccess.file_exists(tmp_bak), "Backup preserved on import")
	print("[PASS] Save export/import checksum, confirmation & backup safety verified")

	for p in [tmp_save, tmp_bak, tmp_tmp, tmp_exp, tmp_bad]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	print("ALL ROUND 3 AUDIO, ACCESSIBILITY & SAVE TESTS PASSED!")
	quit(0)
