class_name ClowderLocalization
extends RefCounted

const EN_PATH := "res://content/locales/en.json"
const UK_PATH := "res://content/locales/uk.json"
const RU_PATH := "res://content/locales/ru.json"
const SUPPORTED_LANGUAGES: Array[String] = ["en", "uk", "ru"]

var language := "en"
var english: Dictionary = {}
var selected: Dictionary = {}

func setup(preferred_language: String = "en") -> void:
	english = _read_catalogue(EN_PATH)
	var lang := preferred_language.to_lower()
	if not (lang in SUPPORTED_LANGUAGES):
		lang = "en"
	language = lang
	var path := EN_PATH
	if language == "uk":
		path = UK_PATH
	elif language == "ru":
		path = RU_PATH
	selected = _read_catalogue(path)

func toggle() -> void:
	var idx := SUPPORTED_LANGUAGES.find(language)
	var next_idx := (idx + 1) % SUPPORTED_LANGUAGES.size()
	setup(SUPPORTED_LANGUAGES[next_idx])

func text(key: String, fallback: String = "", replacements: Dictionary = {}) -> String:
	var value := str(selected.get(key, english.get(key, fallback)))
	for token in replacements:
		value = value.replace("{%s}" % token, str(replacements[token]))
	return value

func _read_catalogue(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	return json.data if json.parse(file.get_as_text()) == OK and json.data is Dictionary else {}
