## One node of the world graph. Holds static geography plus the live epidemic
## numbers for that place. Pure data + tiny helpers -- no UI, no scene access,
## so the balance simulator can run thousands of these headlessly.
class_name Region
extends RefCounted

# --- static geography (loaded from data/regions.json) ---
var id := ""
var display_name := ""
var population := 0.0
var wealth := 0.5           ## 0..1, drives resistance to infection
var climate := "temperate"  ## tropical | arid | temperate | cold
var hemisphere := 1         ## 1 = north, -1 = south (opposite seasons)
var map_pos := Vector2.ZERO
var conns: Array = []       ## [{ "to": String, "type": "land"|"sea"|"air" }]

# --- live epidemic state ---
var infected := 0.0
var recovered := 0.0
var dead := 0.0
var awareness := 0.0        ## 0..100, regional news pressure
var temperature := 15.0     ## current, after season + weather
var humidity := 0.5         ## 0..1, after season + weather
var weather := "clear"
var weather_turns := 0
var infected_ever := false

var _radius := 10.0


func load_from_dict(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	display_name = str(d.get("name", id))
	population = float(d.get("population", 1000000))
	wealth = clampf(float(d.get("wealth", 0.5)), 0.0, 1.0)
	climate = str(d.get("climate", "temperate"))
	hemisphere = 1 if int(d.get("hemisphere", 1)) >= 0 else -1
	map_pos = Vector2(float(d.get("map_x", 0.0)), float(d.get("map_y", 0.0)))
	conns = d.get("connections", [])
	# Visual size scales with the square root of population so big regions read
	# as big without dwarfing the small ones.
	_radius = clampf(4.0 + pow(population / 100000000.0, 0.4) * 2.2, 4.0, 11.0)


func radius() -> float:
	return _radius


func susceptible() -> float:
	return maxf(0.0, population - infected - recovered - dead)


func infected_frac() -> float:
	return infected / maxf(1.0, population)


func dead_frac() -> float:
	return dead / maxf(1.0, population)


## Wealth buys healthcare, so rich regions transmit less of whatever shows up.
func resistance() -> float:
	return 1.0 - wealth * 0.55


func is_hit() -> bool:
	return infected >= 0.5 or dead >= 0.5


func weather_data(balance: Dictionary) -> Dictionary:
	var table: Dictionary = balance.get("weather_table", {})
	return table.get(weather, table.get("clear", {}))


func reset_epidemic() -> void:
	infected = 0.0
	recovered = 0.0
	dead = 0.0
	awareness = 0.0
	weather = "clear"
	weather_turns = 0
	infected_ever = false
