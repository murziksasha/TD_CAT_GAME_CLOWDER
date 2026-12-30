# Clowder: Alley Siege - First-Time Interactive Tutorial State Machine
# Pure deterministic state persisted in SimSaveManager; replayable from Settings.
class_name SimTutorial
extends RefCounted

const SimSaveManager = preload("res://sim/save_manager.gd")

const STEPS: Array[Dictionary] = [
	{"id": "place_cat", "title_key": "ui.tut_place_title", "desc_key": "ui.tut_place_desc", "fallback_title": "1/5 Place a Cat", "fallback_desc": "Pick Pip from the bottom dock and place them beside the alley path."},
	{"id": "start_wave", "title_key": "ui.tut_wave_title", "desc_key": "ui.tut_wave_desc", "fallback_title": "2/5 Start the Wave", "fallback_desc": "Press Play / Start Wave to send the first mice down the alley."},
	{"id": "upgrade_cat", "title_key": "ui.tut_upgrade_title", "desc_key": "ui.tut_upgrade_desc", "fallback_title": "3/5 Upgrade a Cat", "fallback_desc": "Click your cat and buy any Path A or Path B upgrade."},
	{"id": "use_trick", "title_key": "ui.tut_trick_title", "desc_key": "ui.tut_trick_desc", "fallback_title": "4/5 Use a Trick", "fallback_desc": "Trigger a Trick or Hero ability from the bottom bar during battle."},
	{"id": "sell_cat", "title_key": "ui.tut_sell_title", "desc_key": "ui.tut_sell_desc", "fallback_title": "5/5 Sell a Cat", "fallback_desc": "Select a cat and press Sell to recover 70% of its Kibble cost."}
]

static func _get_state(save_mgr: SimSaveManager) -> Dictionary:
	var st: Dictionary = save_mgr.data.get("tutorial", {})
	if not st.has("completed"):
		st["completed"] = false
	if not st.has("skipped"):
		st["skipped"] = false
	if not st.has("step"):
		st["step"] = 0
	save_mgr.data["tutorial"] = st
	return st

static func is_active(save_mgr: SimSaveManager) -> bool:
	if save_mgr == null:
		return false
	var st := _get_state(save_mgr)
	return not bool(st.get("completed", false)) and not bool(st.get("skipped", false)) and int(st.get("step", 0)) < STEPS.size()

static func get_current_step(save_mgr: SimSaveManager) -> Dictionary:
	if not is_active(save_mgr):
		return {}
	var st := _get_state(save_mgr)
	var idx := clampi(int(st.get("step", 0)), 0, STEPS.size() - 1)
	var out := STEPS[idx].duplicate(true)
	out["index"] = idx
	out["total"] = STEPS.size()
	return out

static func advance_if_matches(save_mgr: SimSaveManager, action_id: String) -> Dictionary:
	if not is_active(save_mgr):
		return {"advanced": false, "completed": false}
	var st := _get_state(save_mgr)
	var idx := int(st.get("step", 0))
	if idx < 0 or idx >= STEPS.size():
		return {"advanced": false, "completed": true}
	if str(STEPS[idx]["id"]) != action_id:
		return {"advanced": false, "completed": false}
	idx += 1
	st["step"] = idx
	var done := idx >= STEPS.size()
	if done:
		st["completed"] = true
	save_mgr.data["tutorial"] = st
	save_mgr.save_profile()
	return {"advanced": true, "completed": done, "step": idx}

static func skip(save_mgr: SimSaveManager) -> void:
	if save_mgr == null:
		return
	var st := _get_state(save_mgr)
	st["skipped"] = true
	save_mgr.data["tutorial"] = st
	save_mgr.save_profile()

static func reset(save_mgr: SimSaveManager) -> void:
	if save_mgr == null:
		return
	save_mgr.data["tutorial"] = {
		"completed": false,
		"skipped": false,
		"step": 0
	}
	save_mgr.save_profile()
