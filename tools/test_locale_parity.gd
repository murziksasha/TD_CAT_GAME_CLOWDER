extends SceneTree

const ClowderLocalization = preload("res://presentation/localization.gd")

func _fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_fail("Cannot open " + path)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if not (d is Dictionary):
		_fail("Invalid JSON in " + path)
	return d

func _flatten(d: Dictionary, prefix: String = "") -> Dictionary:
	var out: Dictionary = {}
	for k in d.keys():
		var full_k := str(k) if prefix.is_empty() else "%s.%s" % [prefix, str(k)]
		var v = d[k]
		if v is Dictionary:
			var sub := _flatten(v, full_k)
			for sk in sub.keys():
				out[sk] = sub[sk]
		else:
			out[full_k] = str(v)
	return out

func _extract_tokens(s: String) -> Array[String]:
	var re := RegEx.new()
	re.compile("[{][a-zA-Z0-9_]+[}]")
	var out: Array[String] = []
	for m in re.search_all(s):
		var tok := m.get_string()
		if not (tok in out):
			out.append(tok)
	out.sort()
	return out

func _initialize() -> void:
	var en := _flatten(_load_json("res://content/locales/en.json"))
	var uk := _flatten(_load_json("res://content/locales/uk.json"))
	var ru := _flatten(_load_json("res://content/locales/ru.json"))

	for name_pair in [["uk", uk], ["ru", ru]]:
		var lname: String = name_pair[0]
		var loc: Dictionary = name_pair[1]
		for k in en.keys():
			if not loc.has(k):
				_fail("Locale %s missing key: %s" % [lname, k])
			if str(loc[k]).strip_edges().is_empty():
				_fail("Locale %s has empty value for key: %s" % [lname, k])
			var en_toks := _extract_tokens(str(en[k]))
			var loc_toks := _extract_tokens(str(loc[k]))
			if en_toks != loc_toks:
				_fail("Placeholder mismatch in %s for %s: expected %s got %s" % [lname, k, str(en_toks), str(loc_toks)])
		for k in loc.keys():
			if not en.has(k):
				_fail("Locale %s has extra key not in en: %s" % [lname, k])

	# Verify ClowderLocalization loads & cycles en -> uk -> ru -> en
	var loc_mgr := ClowderLocalization.new()
	loc_mgr.setup("en")
	if loc_mgr.language != "en":
		_fail("Expected en")
	loc_mgr.toggle()
	if loc_mgr.language != "uk":
		_fail("Expected uk after 1st toggle")
	loc_mgr.toggle()
	if loc_mgr.language != "ru":
		_fail("Expected ru after 2nd toggle")
	if loc_mgr.text("story.ch1.title", "") != "Глава 1: Солнечные переулки":
		_fail("Russian story title lookup failed: " + loc_mgr.text("story.ch1.title", ""))
	loc_mgr.toggle()
	if loc_mgr.language != "en":
		_fail("Expected en after 3rd toggle")

	print("[PASS] 3-locale parity verified across en, uk, and ru (%d flattened keys, all tokens matched)." % en.size())
	quit(0)
