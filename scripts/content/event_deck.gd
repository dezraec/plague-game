## Weighted event deck. An event is offered only when its conditions pass
## against the current run "context" (a plain Dictionary, so this class never
## needs to know what a Run is). Text placeholders like {region} are filled in
## at draw time from the context, which is what makes the cards feel alive.
class_name EventDeck
extends RefCounted

var events: Array = []

## How many times each event id has been offered THIS run (a deck lives exactly
## as long as its Run). Every repeat multiplies the card's weight by
## REPEAT_DECAY, so a seen card is far less likely to come back -- but it can
## still come back if nothing else qualifies, so the deck never runs dry.
const REPEAT_DECAY := 0.02
var _seen: Dictionary = {}


func load_from_array(arr: Array) -> void:
	events.clear()
	_seen.clear()
	for e in arr:
		if typeof(e) == TYPE_DICTIONARY and e.has("choices"):
			events.append(e)


## ctx = { turn, month, infected, dead, regions, awareness, tier,
##         phase, phase_index, region_name }
## Conditions understood: min_turn, max_turn, min_infected, max_infected,
## min_dead, max_dead, min_regions, max_regions, min_awareness, max_awareness,
## min_tier, max_tier, phase (String or Array).
## Returns a ready-to-render card, or {} if nothing qualifies.
func draw(ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	var total := 0.0
	for e in events:
		if not _passes(e, ctx):
			continue
		var w := float(e.get("weight", 10))
		# Anti-repeat: the more often this card has already shown up this run,
		# the less likely it is to be drawn again (so never twice in a row either).
		var times_seen := int(_seen.get(str(e.get("id", "")), 0))
		if times_seen > 0:
			w *= pow(REPEAT_DECAY, float(times_seen))
		if w <= 0.0:
			continue
		pool.append({ "event": e, "weight": w })
		total += w

	if pool.is_empty() or total <= 0.0:
		return {}

	var roll := rng.randf() * total
	var picked: Dictionary = pool[pool.size() - 1]["event"]
	for entry in pool:
		roll -= float(entry["weight"])
		if roll <= 0.0:
			picked = entry["event"]
			break

	var picked_id := str(picked.get("id", ""))
	_seen[picked_id] = int(_seen.get(picked_id, 0)) + 1
	return _instantiate(picked, ctx)


## Fill {region} (and friends) from the context so event text adapts.
func _instantiate(e: Dictionary, ctx: Dictionary) -> Dictionary:
	var region_name := str(ctx.get("region_name", "somewhere"))
	var text := str(e.get("text", "")).replace("{region}", region_name)
	var choices: Array = []
	for c in e.get("choices", []):
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var choice := {
			"label": str(c.get("label", "Continue")).replace("{region}", region_name),
			"effects": c.get("effects", {}).duplicate(true),
			"result": str(c.get("result", "")).replace("{region}", region_name),
		}
		if c.has("gamble"):
			choice["gamble"] = c["gamble"].duplicate(true)
		choices.append(choice)

	return {
		"kind": "event",
		"id": str(e.get("id", "")),
		"text": text,
		"choices": choices,
		"weight": float(e.get("weight", 10)),
	}


func _passes(e: Dictionary, ctx: Dictionary) -> bool:
	var cond: Dictionary = e.get("conditions", {})
	if cond.is_empty():
		return true
	if cond.has("min_turn") and int(ctx.get("turn", 0)) < int(cond["min_turn"]):
		return false
	if cond.has("max_turn") and int(ctx.get("turn", 0)) > int(cond["max_turn"]):
		return false
	if cond.has("min_infected") and float(ctx.get("infected", 0.0)) < float(cond["min_infected"]):
		return false
	if cond.has("max_infected") and float(ctx.get("infected", 0.0)) > float(cond["max_infected"]):
		return false
	if cond.has("min_dead") and float(ctx.get("dead", 0.0)) < float(cond["min_dead"]):
		return false
	if cond.has("max_dead") and float(ctx.get("dead", 0.0)) > float(cond["max_dead"]):
		return false
	if cond.has("min_regions") and int(ctx.get("regions", 0)) < int(cond["min_regions"]):
		return false
	if cond.has("max_regions") and int(ctx.get("regions", 0)) > int(cond["max_regions"]):
		return false
	if cond.has("max_tier") and int(ctx.get("tier", 0)) > int(cond["max_tier"]):
		return false
	if cond.has("min_awareness") and float(ctx.get("awareness", 0.0)) < float(cond["min_awareness"]):
		return false
	if cond.has("max_awareness") and float(ctx.get("awareness", 0.0)) > float(cond["max_awareness"]):
		return false
	if cond.has("min_tier") and int(ctx.get("tier", 0)) < int(cond["min_tier"]):
		return false
	if cond.has("phase"):
		var phases = cond["phase"]
		var current := str(ctx.get("phase", "Detection"))
		if typeof(phases) == TYPE_ARRAY:
			if not (current in phases):
				return false
		elif typeof(phases) == TYPE_STRING and current != phases:
			return false
	return true
