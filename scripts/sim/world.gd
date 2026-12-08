## The world graph: ~21 regions plus aggregate queries used by the cure model,
## the event conditions and the UI. Knows nothing about scenes or rendering.
class_name World
extends RefCounted

var regions: Dictionary = {}   ## id -> Region
var order: Array = []          ## stable iteration order (draw order on the map)
var total_population := 0.0
var map_size := Vector2(480.0, 150.0)


func load_from_dict(data: Dictionary) -> void:
	regions.clear()
	order.clear()
	total_population = 0.0
	map_size = Vector2(float(data.get("map_width", 480)), float(data.get("map_height", 150)))
	for rd in data.get("regions", []):
		if typeof(rd) != TYPE_DICTIONARY:
			continue
		var r := Region.new()
		r.load_from_dict(rd)
		if r.id == "":
			continue
		regions[r.id] = r
		order.append(r.id)
		total_population += r.population


func region(id: String) -> Region:
	return regions.get(id, null)


func has_region(id: String) -> bool:
	return regions.has(id)


func random_region(rng: RandomNumberGenerator) -> Region:
	if order.is_empty():
		return null
	return regions[order[rng.randi_range(0, order.size() - 1)]]


## A random region already carrying the virus (used by events that target
## "somewhere it's happening" rather than a fixed place).
func random_infected_region(rng: RandomNumberGenerator) -> Region:
	var pool: Array = []
	for id in order:
		if regions[id].infected >= 1.0:
			pool.append(id)
	if pool.is_empty():
		return random_region(rng)
	return regions[pool[rng.randi_range(0, pool.size() - 1)]]


func total_infected() -> float:
	var t := 0.0
	for id in order:
		t += regions[id].infected
	return t


func total_dead() -> float:
	var t := 0.0
	for id in order:
		t += regions[id].dead
	return t


func total_recovered() -> float:
	var t := 0.0
	for id in order:
		t += regions[id].recovered
	return t


func infected_region_count() -> int:
	var c := 0
	for id in order:
		if regions[id].is_hit():
			c += 1
	return c


## Mean awareness across the whole world, 0..100. Used for news drift and for
## "has the world noticed at all" style flavour.
func average_awareness() -> float:
	if order.is_empty():
		return 0.0
	var t := 0.0
	for id in order:
		t += regions[id].awareness
	return t / float(order.size())


## The worst-covered region. This is what the cure effort actually reacts to:
## a cure gets funded because of the scariest headline, not the average one.
## Using the plain average here made the cure crawl, because 21 regions dilute
## the one place that is on fire.
func peak_awareness() -> float:
	var peak := 0.0
	for id in order:
		peak = maxf(peak, regions[id].awareness)
	return peak


## Average weather-driven cure friction. Storms slow labs down; clear skies help.
func weather_cure_factor(balance: Dictionary) -> float:
	if order.is_empty():
		return 1.0
	var t := 0.0
	for id in order:
		var wd: Dictionary = regions[id].weather_data(balance)
		t += float(wd.get("cure", 1.0))
	return t / float(order.size())


func region_names() -> Array:
	var out: Array = []
	for id in order:
		out.append(regions[id].display_name)
	return out
