# Clowder: Alley Siege - Daily Quests Panel Modal
class_name DailyQuestsModal
extends PanelContainer

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimDailyQuests = preload("res://sim/daily_quests.gd")

signal closed

var save_mgr: SimSaveManager = null
var list_vbox: VBoxContainer = null
var bonus_btn: Button = null
var status_lbl: Label = null

func setup(p_save_mgr: SimSaveManager) -> void:
	save_mgr = p_save_mgr
	_build_ui()
	refresh()

func _build_ui() -> void:
	custom_minimum_size = Vector2(600, 400)
	offset_left = 340.0
	offset_top = 150.0
	offset_right = 940.0
	offset_bottom = 550.0

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	add_child(root_vbox)

	var hdr := HBoxContainer.new()
	root_vbox.add_child(hdr)
	var title := Label.new()
	title.text = "Daily Quests (3 per UTC Day)"
	title.add_theme_font_size_override("font_size", 20)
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

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 8)
	root_vbox.add_child(list_vbox)

	bonus_btn = Button.new()
	bonus_btn.text = "Claim 3/3 Bonus (+1 Golden Bone)"
	bonus_btn.custom_minimum_size = Vector2(0, 34)
	bonus_btn.pressed.connect(_on_claim_bonus)
	root_vbox.add_child(bonus_btn)

	status_lbl = Label.new()
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 0.7))
	root_vbox.add_child(status_lbl)

func _utc_date() -> String:
	return Time.get_date_string_from_system(true)

func refresh() -> void:
	if save_mgr == null:
		return
	for ch in list_vbox.get_children():
		ch.queue_free()
	var today := _utc_date()
	var dq := SimDailyQuests.ensure_today_quests(save_mgr, today)
	var slots: Array = dq.get("slots", [])
	var can_rr := int(dq.get("rerolls_used", 0)) < 1
	var all_claimed := true

	for i in range(slots.size()):
		var q: Dictionary = slots[i]
		var prog := int(q.get("progress", 0))
		var tgt := int(q.get("target", 1))
		var claimed := bool(q.get("claimed", false))
		if not claimed:
			all_claimed = false
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := Label.new()
		info.text = "%s — %s (%d/%d) [+%d FC]" % [str(q.get("title", "")), str(q.get("description", "")), prog, tgt, int(q.get("fishcoin_reward", 40))]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)

		var rr_btn := Button.new()
		rr_btn.text = "Reroll"
		rr_btn.disabled = (not can_rr) or claimed
		rr_btn.pressed.connect(_on_reroll.bind(i))
		row.add_child(rr_btn)

		var c_btn := Button.new()
		c_btn.text = "Claimed" if claimed else ("Claim" if prog >= tgt else "In Progress")
		c_btn.disabled = claimed or prog < tgt
		c_btn.pressed.connect(_on_claim.bind(i))
		row.add_child(c_btn)
		list_vbox.add_child(row)

	var bonus_done := bool(dq.get("all_bonus_claimed", false))
	bonus_btn.text = "3/3 Golden Bone Claimed" if bonus_done else "Claim 3/3 Bonus (+1 Golden Bone)"
	bonus_btn.disabled = bonus_done or (not all_claimed)

func _on_reroll(idx: int) -> void:
	var res := SimDailyQuests.reroll_quest(save_mgr, idx, _utc_date())
	if bool(res.get("ok", false)):
		save_mgr.save_profile()
		status_lbl.text = "Rerolled quest slot %d!" % (idx + 1)
	else:
		status_lbl.text = "Reroll unavailable: %s" % str(res.get("reason", ""))
	refresh()

func _on_claim(idx: int) -> void:
	var res := SimDailyQuests.claim_quest(save_mgr, idx, _utc_date())
	if bool(res.get("ok", false)):
		save_mgr.save_profile()
		status_lbl.text = "Claimed +%d Fishcoin!" % int(res.get("fishcoin", 0))
	refresh()

func _on_claim_bonus() -> void:
	var res := SimDailyQuests.claim_all_complete_bonus(save_mgr, _utc_date())
	if bool(res.get("ok", false)):
		save_mgr.save_profile()
		status_lbl.text = "Claimed +%d Golden Bone!" % int(res.get("golden_bones", 1))
	refresh()
