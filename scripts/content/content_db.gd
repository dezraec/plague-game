## Loads every data/*.json file into memory once. Deliberately a plain
## RefCounted (not an autoload) so the headless simulator can build its own
## copy without booting the whole game.
##
## To add content: edit the JSON, no code changes needed. If a file is missing
## or malformed the game still boots and reports it in `errors`.
class_name ContentDatabase
extends RefCounted

const DATA_DIR := "res://data/"

var balance: Dictionary = {}
var regions_data: Dictionary = {}
var events: Array = []
var upgrades: Array = []
var origins: Array = []
var pathogens: Array = []
var errors: Array = []


func load_all() -> void:
	errors.clear()
	balance = _read_dict("balance.json")
	regions_data = _read_dict("regions.json")
	events = _read_array("events.json", "events")
	upgrades = _read_array("upgrades.json", "upgrades")
	var origins_file := _read_dict("origins.json")
	origins = origins_file.get("origins", [])
	pathogens = origins_file.get("pathogens", [])

	if balance.is_empty():
		errors.append("balance.json missing or empty -- using script defaults.")
	if regions_data.is_empty():
		errors.append("regions.json missing or empty -- the world will be empty.")


func find_origin(id: String) -> Dictionary:
	for o in origins:
		if typeof(o) == TYPE_DICTIONARY and str(o.get("id", "")) == id:
			return o
	return {}


func find_pathogen(id: String) -> Dictionary:
	for p in pathogens:
		if typeof(p) == TYPE_DICTIONARY and str(p.get("id", "")) == id:
			return p
	return {}


func origin_ids() -> Array:
	var out: Array = []
	for o in origins:
		out.append(str(o.get("id", "")))
	return out


func pathogen_ids() -> Array:
	var out: Array = []
	for p in pathogens:
		out.append(str(p.get("id", "")))
	return out


# --- internals ---------------------------------------------------------------

func _read_dict(file_name: String) -> Dictionary:
	# NOTE: no `:=` here -- _read_json returns Variant on purpose, and newer
	# Godot versions treat inference-from-Variant as an error.
	var parsed = _read_json(file_name)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _read_array(file_name: String, key: String) -> Array:
	var parsed = _read_json(file_name)
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var dict: Dictionary = parsed
	var arr = dict.get(key, [])
	if typeof(arr) == TYPE_ARRAY:
		return arr
	return []


func _read_json(file_name: String) -> Variant:
	var path := DATA_DIR + file_name
	if not FileAccess.file_exists(path):
		push_error("ContentDatabase: missing %s" % path)
		errors.append("Missing file: " + file_name)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("ContentDatabase: cannot open %s" % path)
		errors.append("Cannot open: " + file_name)
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("ContentDatabase: %s is not valid JSON" % path)
		errors.append("Invalid JSON: " + file_name)
		return {}
	return parsed
