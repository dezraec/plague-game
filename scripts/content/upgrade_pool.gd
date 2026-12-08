## Evolution picks: three cards, choose one. The pool filters by tier, removes
## duplicates you already own, and honours Lab unlocks (cards marked "meta").
class_name UpgradePool
extends RefCounted

var upgrades: Array = []


func load_from_array(arr: Array) -> void:
	upgrades.clear()
	for u in arr:
		if typeof(u) == TYPE_DICTIONARY and str(u.get("id", "")) != "":
			upgrades.append(u)


## ctx = { tier, upgrades: Array[String], meta_unlocked: Array[String] }
func offer(ctx: Dictionary, rng: RandomNumberGenerator, count: int) -> Array:
	var owned: Array = ctx.get("upgrades", [])
	var unlocked: Array = ctx.get("meta_unlocked", [])
	var tier := int(ctx.get("tier", 0))

	var candidates: Array = []
	for u in upgrades:
		var id := str(u.get("id", ""))
		if id in owned:
			continue
		if bool(u.get("meta", false)) and not (id in unlocked):
			continue
		if int(u.get("tier", 0)) > tier:
			continue
		candidates.append(u)

	var picked: Array = []
	var pool := candidates.duplicate()
	while picked.size() < count and not pool.is_empty():
		var total := 0.0
		for u in pool:
			total += float(u.get("weight", 10))
		if total <= 0.0:
			break
		var roll := rng.randf() * total
		var idx := pool.size() - 1
		for i in range(pool.size()):
			roll -= float(pool[i].get("weight", 10))
			if roll <= 0.0:
				idx = i
				break
		var chosen: Dictionary = pool[idx]
		picked.append(chosen.duplicate(true))
		pool.remove_at(idx)

	return picked


func find(id: String) -> Dictionary:
	for u in upgrades:
		if str(u.get("id", "")) == id:
			return u
	return {}
