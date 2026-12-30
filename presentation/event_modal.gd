# Clowder: Alley Siege - Seasonal Event Reward Track & Challenge Modal
class_name EventModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimSeasonalEvents = preload("res://sim/seasonal_events.gd")

signal closed
signal launch_event_challenge(map_id: String, mode: int, modifier_id: String)

var save_mgr: SimSaveManager = null
var title_lbl: Label = null
var subtitle_lbl: Label = null
var progress_bar: ProgressBar = null
var progress_lbl: Label = null
var track_vbox: VBoxContainer = null
var challenge_btn: Button = null
var status_lbl: Label = null

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	_build_ui()
	refresh()

func _build_ui() -> void:
	custom_minimum_size = Vector2(640, 480)
	offset_left = 320.0
	offset_top = 110.0
	offset_right = 960.0
	offset_bottom = 590.0

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	add_child(root_vbox)

	var hdr := HBoxContainer.new()
	root_vbox.add_child(hdr)

	title_lbl = Label.new()
	title_lbl.text = "Seasonal Festival"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	subtitle_lbl = Label.new()
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_lbl.add_theme_font_size_override("font_size", 12)
	subtitle_lbl.add_theme_color_override("font_color", Color(0.85, 0.90, 0.95))
	root_vbox.add_child(subtitle_lbl)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(prog_row)

	progress_bar = ProgressBar.new()
	progress_bar.max_value = 300.0
	progress_bar.custom_minimum_size = Vector2(360, 22)
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_row.add_child(progress_bar)

	progress_lbl = Label.new()
	progress_lbl.text = "0 / 300 Lantern Tokens"
	prog_row.add_child(progress_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	track_vbox = VBoxContainer.new()
	track_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(track_vbox)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	root_vbox.add_child(foot)

	challenge_btn = Button.new()
	challenge_btn.text = "Play Festival Challenge (+50 Tokens, +80 Fishcoin)"
	challenge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	challenge_btn.pressed.connect(_on_challenge_pressed)
	foot.add_child(challenge_btn)

	status_lbl = Label.new()
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 0.7))
	root_vbox.add_child(status_lbl)

func _utc_parts() -> Dictionary:
	var dt := Time.get_datetime_dict_from_system(true)
	return {
		"year": int(dt.get("year", 2026)),
		"month": int(dt.get("month", 12)),
		"day": int(dt.get("day", 30)),
		"unix": int(Time.get_unix_time_from_system())
	}

func refresh() -> void:
	if save_mgr == null:
		return
	for ch in track_vbox.get_children():
		ch.queue_free()
	var utc := _utc_parts()
	var preview_id := str(save_mgr.data.get("settings", {}).get("event_preview_id", ""))
	var ev := SimSeasonalEvents.get_active_event(utc["month"], utc["day"], preview_id)
	if ev.is_empty():
		title_lbl.text = "No Active Seasonal Event"
		subtitle_lbl.text = "Check back Dec 20 – Jan 10 for the New Year Lantern Festival, or enable Event Preview in Settings."
		progress_bar.value = 0.0
		progress_lbl.text = "Inactive"
		challenge_btn.disabled = true
		return

	var preview_tag := " [PREVIEW]" if preview_id == str(ev.get("id", "")) else ""
	title_lbl.text = "%s%s" % [str(ev.get("name", "Seasonal Event")), preview_tag]
	subtitle_lbl.text = str(ev.get("description", ""))
	var sk := SimSeasonalEvents.season_key_for_date(ev, utc["year"], utc["month"])
	var prog := SimSeasonalEvents.get_season_progress(save_mgr, sk)
	var toks := int(prog.get("tokens", 0))
	var claimed: Array = prog.get("claimed_tiers", [])
	progress_bar.value = clampf(float(toks), 0.0, 300.0)
	progress_lbl.text = "%d / 300 %s" % [toks, str(ev.get("progress_meter_name", "Tokens"))]
	challenge_btn.disabled = false

	for item in ev.get("reward_track", []):
		if not (item is Dictionary):
			continue
		var tier := int(item.get("tier", 0))
		var req := int(item.get("tokens_required", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.text = "Tier %d (%d Tokens): %s" % [tier, req, str(item.get("label", ""))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(105, 28)
		if claimed.has(tier):
			btn.text = "Claimed"
			btn.disabled = true
		elif toks >= req:
			btn.text = "Claim"
			btn.pressed.connect(_on_claim_tier.bind(tier))
		else:
			btn.text = "Locked"
			btn.disabled = true
		row.add_child(btn)
		track_vbox.add_child(row)

func _on_claim_tier(tier: int) -> void:
	if save_mgr == null:
		return
	var utc := _utc_parts()
	var preview_id := str(save_mgr.data.get("settings", {}).get("event_preview_id", ""))
	var ev := SimSeasonalEvents.get_active_event(utc["month"], utc["day"], preview_id)
	var res := SimSeasonalEvents.claim_track_tier(save_mgr, ev, tier, utc["year"], utc["month"], utc["day"], utc["unix"], preview_id)
	if bool(res.get("ok", false)):
		save_mgr.save_profile()
		status_lbl.text = "Claimed Tier %d reward!" % tier
	else:
		status_lbl.text = "Could not claim: %s" % str(res.get("reason", "error"))
	refresh()

func _on_challenge_pressed() -> void:
	if save_mgr == null:
		return
	var utc := _utc_parts()
	var preview_id := str(save_mgr.data.get("settings", {}).get("event_preview_id", ""))
	var ev := SimSeasonalEvents.get_active_event(utc["month"], utc["day"], preview_id)
	if ev.is_empty():
		return
	var mods: Dictionary = ev.get("modifiers", {})
	visible = false
	launch_event_challenge.emit(str(mods.get("challenge_map_id", "winter_rooftops")), int(mods.get("challenge_mode", 1)), str(mods.get("challenge_modifier_id", "")))
