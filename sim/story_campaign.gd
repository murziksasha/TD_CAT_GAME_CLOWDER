# Clowder: Alley Siege - Story Campaign Manager
class_name SimStoryCampaign
extends RefCounted

const CHAPTERS_PATH: String = "res://content/story/chapters.json"

var data: Dictionary = {}

func _init() -> void:
	load_data()

func load_data() -> Dictionary:
	var file := FileAccess.open(CHAPTERS_PATH, FileAccess.READ)
	if file == null:
		data = {"version": 1, "chapters": []}
		return data
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		data = parsed
	else:
		data = {"version": 1, "chapters": []}
	return data

func get_chapters() -> Array:
	var chs = data.get("chapters", [])
	return chs if chs is Array else []

func get_all_scenes() -> Array:
	var out: Array = []
	for ch in get_chapters():
		if not (ch is Dictionary):
			continue
		var scenes = ch.get("scenes", [])
		if scenes is Array:
			for sc in scenes:
				if sc is Dictionary:
					var item: Dictionary = sc.duplicate(true)
					item["chapter_id"] = str(ch.get("id", ""))
					item["chapter_number"] = int(ch.get("number", 1))
					out.append(item)
	return out

func get_scene(scene_id: String) -> Dictionary:
	for sc in get_all_scenes():
		if str(sc.get("id", "")) == scene_id:
			return sc
	return {}

func _ensure_progress(save_mgr) -> Dictionary:
	if save_mgr == null:
		return {"seen_scenes": [], "completed_chapters": [], "last_scene_id": ""}
	var sp = save_mgr.data.get("story_progress", null)
	if not (sp is Dictionary):
		sp = {"seen_scenes": [], "completed_chapters": [], "last_scene_id": ""}
		save_mgr.data["story_progress"] = sp
	if not (sp.get("seen_scenes", null) is Array):
		sp["seen_scenes"] = []
	if not (sp.get("completed_chapters", null) is Array):
		sp["completed_chapters"] = []
	if not sp.has("last_scene_id"):
		sp["last_scene_id"] = ""
	return sp

func is_scene_seen(scene_id: String, save_mgr) -> bool:
	var sp := _ensure_progress(save_mgr)
	return scene_id in (sp["seen_scenes"] as Array)

func is_chapter_completed(chapter_id: String, save_mgr) -> bool:
	var sp := _ensure_progress(save_mgr)
	return chapter_id in (sp["completed_chapters"] as Array)

func mark_scene_seen(scene_id: String, save_mgr) -> bool:
	if scene_id.is_empty() or save_mgr == null:
		return false
	var sp := _ensure_progress(save_mgr)
	var seen: Array = sp["seen_scenes"]
	var changed := false
	if not (scene_id in seen):
		seen.append(scene_id)
		changed = true
	sp["last_scene_id"] = scene_id
	save_mgr.data["story_progress"] = sp
	return changed

func get_pending_scene(map_id: String, trigger: String, save_mgr) -> Dictionary:
	for sc in get_all_scenes():
		if str(sc.get("map_id", "")) == map_id and str(sc.get("trigger", "")) == trigger:
			var sid := str(sc.get("id", ""))
			if not is_scene_seen(sid, save_mgr):
				return sc
	return {}

func complete_chapter_for_map(map_id: String, save_mgr) -> Dictionary:
	var result := {
		"completed_chapter": "",
		"unlocked_cat": "",
		"unlocked_hero": "",
		"post_scene": {}
	}
	if save_mgr == null:
		return result
	var sp := _ensure_progress(save_mgr)
	var completed: Array = sp["completed_chapters"]
	for ch in get_chapters():
		if not (ch is Dictionary):
			continue
		if str(ch.get("boss_map", "")) == map_id:
			var cid := str(ch.get("id", ""))
			if not (cid in completed):
				completed.append(cid)
				result["completed_chapter"] = cid
			var u_cat := str(ch.get("unlock_cat", ""))
			if not u_cat.is_empty():
				var cats: Array = save_mgr.data.get("unlocked_cats", [])
				if not (u_cat in cats):
					cats.append(u_cat)
					save_mgr.data["unlocked_cats"] = cats
					result["unlocked_cat"] = u_cat
			var u_hero := str(ch.get("unlock_hero", ""))
			if not u_hero.is_empty():
				var heroes: Array = save_mgr.data.get("unlocked_heroes", [])
				if not (u_hero in heroes):
					heroes.append(u_hero)
					save_mgr.data["unlocked_heroes"] = heroes
					result["unlocked_hero"] = u_hero
			var post_sc := get_pending_scene(map_id, "post_chapter", save_mgr)
			if not post_sc.is_empty():
				result["post_scene"] = post_sc
			break
	save_mgr.data["story_progress"] = sp
	return result

func get_completion_summary(save_mgr) -> Dictionary:
	var sp := _ensure_progress(save_mgr)
	var all_sc := get_all_scenes()
	var chs := get_chapters()
	return {
		"seen": (sp["seen_scenes"] as Array).size(),
		"total_scenes": all_sc.size(),
		"completed_chapters": (sp["completed_chapters"] as Array).size(),
		"total_chapters": chs.size()
	}
