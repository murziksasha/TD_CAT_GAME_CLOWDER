extends SceneTree

const SimSaveManager = preload("res://sim/save_manager.gd")
const SimStoryCampaign = preload("res://sim/story_campaign.gd")
const DialogueOverlay = preload("res://presentation/dialogue_overlay.gd")
const StoryModal = preload("res://presentation/story_modal.gd")

func _fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)

func _initialize() -> void:
	var story := SimStoryCampaign.new()
	var chapters := story.get_chapters()
	if chapters.size() < 5:
		_fail("Expected at least 5 chapters, got %d" % chapters.size())

	var scene_ids: Dictionary = {}
	var valid_triggers := ["pre_chapter", "pre_boss", "post_chapter"]
	for ch in chapters:
		if str(ch.get("id", "")).is_empty():
			_fail("Chapter missing id")
		var scenes: Array = ch.get("scenes", [])
		if scenes.size() < 3:
			_fail("Chapter %s expected >= 3 scenes" % str(ch.get("id", "")))
		for sc in scenes:
			var sid := str(sc.get("id", ""))
			if sid.is_empty() or scene_ids.has(sid):
				_fail("Duplicate or empty scene id: " + sid)
			scene_ids[sid] = true
			if not (str(sc.get("trigger", "")) in valid_triggers):
				_fail("Invalid trigger in scene " + sid)
			var lines: Array = sc.get("lines", [])
			if lines.is_empty():
				_fail("Scene %s has no lines" % sid)
			for ln in lines:
				if str(ln.get("speaker_fallback", "")).is_empty() or str(ln.get("text_fallback", "")).is_empty():
					_fail("Empty speaker or text in scene " + sid)
				if str(ln.get("portrait_id", "")).is_empty():
					_fail("Empty portrait_id in scene " + sid)

	# Test save migration from legacy profile missing story_progress
	var save_mgr := SimSaveManager.new()
	var legacy := save_mgr.get_default_profile()
	legacy.erase("story_progress")
	var migrated := save_mgr._migrate_profile_schema(legacy)
	if not migrated.has("story_progress"):
		_fail("story_progress missing after migration")
	save_mgr.data = migrated

	# Pending scene & marking seen
	var pending := story.get_pending_scene("sunny_gutter", "pre_chapter", save_mgr)
	if str(pending.get("id", "")) != "ch1_pre":
		_fail("Expected pending ch1_pre for sunny_gutter, got " + str(pending.get("id", "")))
	story.mark_scene_seen("ch1_pre", save_mgr)
	if not story.get_pending_scene("sunny_gutter", "pre_chapter", save_mgr).is_empty():
		_fail("ch1_pre should no longer be pending after mark_scene_seen")

	# Chapter completion & campaign unlocks (ch2 -> cinder, ch3 -> clover, ch4 -> vesper)
	var r2 := story.complete_chapter_for_map("grand_bazaar", save_mgr)
	if str(r2.get("completed_chapter", "")) != "chapter_2" or str(r2.get("unlocked_cat", "")) != "cinder":
		_fail("Chapter 2 completion did not unlock cinder: " + str(r2))
	if not ("cinder" in save_mgr.data["unlocked_cats"]):
		_fail("cinder not added to unlocked_cats")

	var r3 := story.complete_chapter_for_map("harbor_docks_tide", save_mgr)
	if str(r3.get("unlocked_hero", "")) != "clover" or not ("clover" in save_mgr.data["unlocked_heroes"]):
		_fail("Chapter 3 completion did not unlock clover: " + str(r3))

	var r4 := story.complete_chapter_for_map("rooftop_crossing", save_mgr)
	if str(r4.get("unlocked_cat", "")) != "vesper" or not ("vesper" in save_mgr.data["unlocked_cats"]):
		_fail("Chapter 4 completion did not unlock vesper: " + str(r4))

	# UI smoke check: DialogueOverlay typewriter, advance, skip
	var overlay := DialogueOverlay.new()
	root.add_child(overlay)
	overlay.setup(null)
	var finished_ids: Array[String] = []
	overlay.dialogue_finished.connect(func(sid: String): finished_ids.append(sid))
	overlay.play_scene(story.get_scene("ch1_pre"))
	if not overlay.is_active:
		_fail("DialogueOverlay should be active after play_scene")
	overlay.advance() # completes typewriter
	overlay.advance() # moves to line 2
	overlay._finish_scene()
	if finished_ids.size() != 1 or finished_ids[0] != "ch1_pre":
		_fail("DialogueOverlay did not emit dialogue_finished for ch1_pre")

	var modal := StoryModal.new()
	root.add_child(modal)
	modal.setup(save_mgr, story, null)
	modal.refresh()

	print("[PASS] Story campaign data, save migration, unlocks, and dialogue UI validated (%d chapters, %d scenes)." % [chapters.size(), scene_ids.size()])
	quit(0)
