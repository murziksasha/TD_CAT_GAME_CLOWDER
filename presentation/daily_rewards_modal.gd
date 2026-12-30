# Clowder: Alley Siege - Daily Play Rewards & Daily Challenge Modal
class_name DailyRewardsModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimDailyRewards = preload("res://sim/daily_rewards.gd")
const WoodTheme = preload("res://presentation/wood_theme.gd")

signal closed
signal launch_daily_challenge(map_id: String, mode: int, modifier_id: String)
signal rewards_claimed(result: Dictionary)

var save_mgr: SimSaveManager
var config: Dictionary = {}

var status_lbl: Label
var streak_lbl: Label
var progress_lbl: Label
var claim_btn: Button
var feedback_lbl: Label
var calendar_hbox: HBoxContainer
var challenge_desc_lbl: Label
var challenge_launch_btn: Button
var challenge_claim_btn: Button

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	config = SimDailyRewards.load_config()
	_build_ui()
	refresh()

func _current_utc_ts() -> int:
	return int(Time.get_unix_time_from_system())

func _build_ui() -> void:
	custom_minimum_size = Vector2(820, 560)
	offset_left = 230.0
	offset_top = 80.0
	offset_right = 1050.0
	offset_bottom = 640.0
	add_theme_stylebox_override("panel", WoodTheme.panel_style())

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# Header
	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	var title := Label.new()
	title.text = "Daily Golden Bones & Alley Challenge"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	root.add_child(HSeparator.new())

	# Streak summary
	streak_lbl = Label.new()
	streak_lbl.add_theme_font_size_override("font_size", 15)
	streak_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	root.add_child(streak_lbl)

	progress_lbl = Label.new()
	progress_lbl.add_theme_font_size_override("font_size", 14)
	progress_lbl.add_theme_color_override("font_color", Color(0.82, 0.92, 0.86))
	root.add_child(progress_lbl)

	# 7-Day Cycle Cards
	calendar_hbox = HBoxContainer.new()
	calendar_hbox.add_theme_constant_override("separation", 8)
	root.add_child(calendar_hbox)

	# Claim row
	var claim_row := HBoxContainer.new()
	claim_row.add_theme_constant_override("separation", 12)
	root.add_child(claim_row)

	claim_btn = Button.new()
	claim_btn.text = "Claim Daily Golden Bones"
	claim_btn.custom_minimum_size = Vector2(260, 42)
	claim_btn.pressed.connect(_on_claim_daily)
	claim_row.add_child(claim_btn)

	status_lbl = Label.new()
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	claim_row.add_child(status_lbl)

	feedback_lbl = Label.new()
	feedback_lbl.add_theme_color_override("font_color", Color(0.55, 0.98, 0.62))
	root.add_child(feedback_lbl)

	root.add_child(HSeparator.new())

	# Daily Challenge Card
	var ch_panel := PanelContainer.new()
	ch_panel.add_theme_stylebox_override("panel", WoodTheme.card_style(false))
	root.add_child(ch_panel)

	var ch_vbox := VBoxContainer.new()
	ch_vbox.add_theme_constant_override("separation", 8)
	ch_panel.add_child(ch_vbox)

	var ch_title := Label.new()
	ch_title.text = "Today's Daily Alley Challenge"
	ch_title.add_theme_font_size_override("font_size", 17)
	ch_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.40))
	ch_vbox.add_child(ch_title)

	challenge_desc_lbl = Label.new()
	challenge_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ch_vbox.add_child(challenge_desc_lbl)

	var ch_btns := HBoxContainer.new()
	ch_btns.add_theme_constant_override("separation", 10)
	ch_vbox.add_child(ch_btns)

	challenge_launch_btn = Button.new()
	challenge_launch_btn.text = "Play Daily Challenge"
	challenge_launch_btn.custom_minimum_size = Vector2(200, 38)
	challenge_launch_btn.pressed.connect(_on_launch_challenge)
	ch_btns.add_child(challenge_launch_btn)

	challenge_claim_btn = Button.new()
	challenge_claim_btn.text = "Claim Challenge Reward"
	challenge_claim_btn.custom_minimum_size = Vector2(200, 38)
	challenge_claim_btn.pressed.connect(_on_claim_challenge)
	ch_btns.add_child(challenge_claim_btn)

func refresh() -> void:
	if save_mgr == null or calendar_hbox == null:
		return
	var utc_ts := _current_utc_ts()
	var st := SimDailyRewards.get_status(save_mgr, utc_ts, config)
	var milestone_mod := int(st["total_claims"]) % 28
	streak_lbl.text = "Streak: %d days  |  Freezes: %d/2  |  28-Day Milestone: %d/28" % [
		int(st["streak"]), int(st["freezes"]), milestone_mod
	]
	var ch_str := "Completed!" if bool(st["challenge_completed_today"]) else "Not yet"
	progress_lbl.text = "Today's Eligibility: Finish %d/%d rounds OR Daily Challenge (%s)" % [
		int(st["rounds_played_today"]), int(st["rounds_required"]), ch_str
	]

	for c in calendar_hbox.get_children():
		calendar_hbox.remove_child(c)
		c.queue_free()

	var cycle: Array = st["cycle_rewards"]
	var cur_cycle_day := int(st["cycle_day"])
	for i in range(cycle.size()):
		var day_num := i + 1
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(96, 86)
		var is_today := (day_num == cur_cycle_day)
		card.add_theme_stylebox_override("panel", WoodTheme.card_style(is_today))
		calendar_hbox.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)

		var dl := Label.new()
		dl.text = "Day %d" % day_num
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.add_theme_font_size_override("font_size", 13)
		cv.add_child(dl)

		var bl := Label.new()
		bl.text = "+%d Bones" % int(cycle[i])
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_font_size_override("font_size", 15)
		bl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
		cv.add_child(bl)

	if bool(st["clock_rollback"]):
		claim_btn.disabled = true
		status_lbl.text = "System clock moved backward; daily claim paused."
	elif bool(st["claimed_today"]):
		claim_btn.disabled = true
		status_lbl.text = "Claimed for today! Return after UTC midnight."
	elif bool(st["eligible"]):
		claim_btn.disabled = false
		status_lbl.text = "Ready to claim +%d Golden Bones!" % int(st["next_reward_bones"])
	else:
		claim_btn.disabled = true
		status_lbl.text = "Play %d more round(s) or clear the Daily Challenge to unlock today's claim." % maxi(0, int(st["rounds_required"]) - int(st["rounds_played_today"]))

	# Daily Challenge card
	var ch := save_mgr.get_daily_challenge()
	challenge_desc_lbl.text = "Date: %s  |  Map: %s  |  Modifier: %s  |  Reward: +%d Fishcoin, +%d Golden Bone" % [
		str(ch["date"]),
		str(ch["map"]).replace("_", " ").capitalize(),
		str(ch["modifier"]).replace("_", " ").capitalize(),
		int(ch["reward_fishcoin"]),
		int(ch["reward_golden_bones"])
	]
	challenge_claim_btn.disabled = bool(ch["claimed"])
	challenge_claim_btn.text = "Challenge Claimed" if bool(ch["claimed"]) else "Claim Challenge Reward"

func _on_claim_daily() -> void:
	var res := SimDailyRewards.claim_daily_reward(save_mgr, _current_utc_ts(), config)
	if bool(res.get("success", false)):
		feedback_lbl.text = "Claimed +%d Golden Bones! Streak: %d days." % [int(res["golden_bones"]), int(res["streak"])]
		if str(res.get("milestone_cosmetic", "")) != "":
			feedback_lbl.text += " Unlocked 28-day milestone: %s!" % str(res["milestone_cosmetic"])
		rewards_claimed.emit(res)
	else:
		feedback_lbl.text = "Cannot claim yet (%s)." % str(res.get("reason", "error"))
	refresh()

func _on_launch_challenge() -> void:
	var ch := save_mgr.get_daily_challenge()
	visible = false
	launch_daily_challenge.emit(str(ch["map"]), int(ch["mode"]), str(ch["modifier"]))

func _on_claim_challenge() -> void:
	var res := save_mgr.claim_daily_challenge()
	if bool(res.get("success", false)):
		SimDailyRewards.record_daily_challenge_completed(save_mgr, _current_utc_ts(), config)
		save_mgr.save_profile()
		feedback_lbl.text = "Daily Challenge claimed: +%d Fishcoin, +%d Golden Bone!" % [int(res["fishcoin"]), int(res["golden_bones"])]
		rewards_claimed.emit(res)
	else:
		feedback_lbl.text = "Daily Challenge already claimed today."
	refresh()
