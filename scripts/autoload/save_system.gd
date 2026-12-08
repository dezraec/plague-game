## Local persistence: top-10 leaderboard and meta-progression unlocks.
## Both live in user:// so they survive rebuilds. JSON on purpose -- you can
## open and edit them while tuning.
extends Node

const LEADERBOARD_PATH := "user://leaderboard.json"
const META_PATH := "user://meta.json"
const MAX_ENTRIES := 10

var leaderboard: Array = []
var meta: Dictionary = {}


func _ready() -> void:
	load_all()


func load_all() -> void:
	leaderboard = _read_array(LEADERBOARD_PATH)
	meta = _read_dict(META_PATH)
	if meta.is_empty():
		meta = default_meta()
	_sanitise_meta()


func default_meta() -> Dictionary:
	return {
		"currency": 0,
		"unlocked_origins": ["bat_cave"],
		"unlocked_pathogens": ["virus"],
		"unlocked_upgrades": [],
		"runs": 0,
		"best_score": 0,
	}


func _sanitise_meta() -> void:
	var d := default_meta()
	for k in d.keys():
		if not meta.has(k):
			meta[k] = d[k]
	# bat_cave / virus must always be owned.
	if not ("bat_cave" in meta["unlocked_origins"]):
		meta["unlocked_origins"].append("bat_cave")
	if not ("virus" in meta["unlocked_pathogens"]):
		meta["unlocked_pathogens"].append("virus")


## Saves a finished run. Returns the 1-based leaderboard rank, or 0 if it
## didn't make the top 10.
func record_run(entry: Dictionary, currency: int) -> int:
	leaderboard.append(entry)
	leaderboard.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	while leaderboard.size() > MAX_ENTRIES:
		leaderboard.pop_back()

	var rank := 0
	for i in range(leaderboard.size()):
		if leaderboard[i] == entry:
			rank = i + 1
			break

	meta["currency"] = int(meta.get("currency", 0)) + maxi(0, currency)
	meta["runs"] = int(meta.get("runs", 0)) + 1
	meta["best_score"] = maxi(int(meta.get("best_score", 0)), int(entry.get("score", 0)))

	save_all()
	return rank


func spend(amount: int) -> bool:
	if int(meta.get("currency", 0)) < amount:
		return false
	meta["currency"] = int(meta.get("currency", 0)) - amount
	save_meta()
	return true


func is_unlocked(kind: String, id: String) -> bool:
	var key := "unlocked_" + kind
	var arr: Array = meta.get(key, [])
	return id in arr


func unlock(kind: String, id: String) -> void:
	var key := "unlocked_" + kind
	if not meta.has(key):
		meta[key] = []
	var arr: Array = meta[key]
	if not (id in arr):
		arr.append(id)
	meta[key] = arr
	save_meta()


func unlocked_upgrade_ids() -> Array:
	return meta.get("unlocked_upgrades", [])


func save_all() -> void:
	_write_json(LEADERBOARD_PATH, leaderboard)
	save_meta()


func save_meta() -> void:
	_write_json(META_PATH, meta)


# --- file helpers ------------------------------------------------------------

func _write_json(path: String, data) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot write %s" % path)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


func _read_dict(path: String) -> Dictionary:
	# NOTE: no `:=` here -- _read_json returns Variant on purpose, and newer
	# Godot versions treat inference-from-Variant as an error.
	var parsed = _read_json(path)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _read_array(path: String) -> Array:
	var parsed = _read_json(path)
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	return []


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	return JSON.parse_string(text)


func clear_leaderboard() -> void:
	leaderboard.clear()
	_write_json(LEADERBOARD_PATH, leaderboard)
