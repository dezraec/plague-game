## Weather + climate system. Completely self-contained so it can be tuned (or
## replaced) without touching the infection model. Called once per turn, before
## the epidemic step, so spread reads the weather that is actually happening.
class_name WeatherSystem
extends RefCounted


## Seasonal phase for a month index (0 = January). Peaks in July for northern
## regions, so +1.0 is midsummer and -1.0 is midwinter.
static func season_phase(month: int) -> float:
	return sin(TAU * float(month - 3) / 12.0)


## Base climate for the region this month, before any weather event overlay.
static func update_climate(r: Region, month: int, balance: Dictionary) -> void:
	var base_t: float = float(balance.get("climate_temperature", {}).get(r.climate, 15.0))
	var base_h: float = float(balance.get("climate_humidity", {}).get(r.climate, 0.5))
	var swing: float = float(balance.get("seasonal_swing", 11.0))
	var h_swing: float = float(balance.get("seasonal_humidity_swing", 0.08))
	var season := season_phase(month) * float(r.hemisphere)
	r.temperature = base_t + season * swing
	# Monsoonal places swing far more in humidity than cold ones do.
	var h_mult := 1.6 if r.climate == "tropical" else 0.5
	r.humidity = clampf(base_h + season * h_swing * h_mult, 0.02, 0.98)
	# NOTE: the weather overlay and its remaining turns are NOT touched here.
	# roll_weather() owns that timer; resetting it every turn would make the
	# 1-3 turn storms last exactly one turn.


## Tick the region's weather timer and maybe roll a new overlay for 1-3 turns.
static func roll_weather(r: Region, rng: RandomNumberGenerator, balance: Dictionary) -> void:
	if r.weather_turns > 0:
		r.weather_turns -= 1
		if r.weather_turns > 0:
			return  # overlay continues this turn
		r.weather = "clear"
		return      # overlay ended this turn; no new roll until next month

	var chance: float = float(balance.get("weather_chance", 0.22))
	if rng.randf() < chance:
		r.weather = _weighted_weather(rng, balance)
		var lo: int = int(balance.get("weather_min_turns", 1))
		var hi: int = int(balance.get("weather_max_turns", 3))
		r.weather_turns = rng.randi_range(lo, hi)


static func _weighted_weather(rng: RandomNumberGenerator, balance: Dictionary) -> String:
	var table: Dictionary = balance.get("weather_table", {})
	var total := 0.0
	for k in table.keys():
		total += float(table[k].get("weight", 1.0))
	if total <= 0.0:
		return "clear"
	var roll := rng.randf() * total
	for k in table.keys():
		roll -= float(table[k].get("weight", 1.0))
		if roll <= 0.0:
			return str(k)
	return "clear"


## Push the current weather overlay's temperature/humidity deltas into the
## region. Called right after roll_weather, every turn, so a multi-turn overlay
## keeps applying.
static func apply_weather(r: Region, balance: Dictionary) -> void:
	var wd: Dictionary = r.weather_data(balance)
	if wd.is_empty():
		return
	r.temperature += float(wd.get("temp", 0.0))
	r.humidity = clampf(r.humidity + float(wd.get("humidity", 0.0)), 0.02, 0.99)


## How well the current conditions suit this virus. 0.5 = terrible, 1.5 = ideal.
## The spec's core weather knob: everything else in the sim multiplies by this.
static func transmission_multiplier(r: Region, v: Virus) -> float:
	var temp_gap := clampf(absf(r.temperature - v.ideal_temp()) / 30.0, 0.0, 1.0)
	# Tolerance widens the comfortable humidity band.
	var band := 0.8 + v.humidity_tol * 0.6
	var hum_gap := clampf(absf(r.humidity - v.humidity_pref) / maxf(0.05, band), 0.0, 1.0)

	var t_mult := lerpf(0.5, 1.5, 1.0 - temp_gap)
	var h_mult := lerpf(0.5, 1.5, 1.0 - hum_gap)
	return 0.6 * t_mult + 0.4 * h_mult


## Weather can ground flights and close ports.
static func travel_multiplier(r: Region, balance: Dictionary) -> float:
	var wd: Dictionary = r.weather_data(balance)
	return float(wd.get("travel", 1.0))


## Storms and droughts keep the local labs busy with other problems.
static func cure_factor(r: Region, balance: Dictionary) -> float:
	var wd: Dictionary = r.weather_data(balance)
	return float(wd.get("cure", 1.0))


static func icon_for(r: Region, balance: Dictionary) -> String:
	var wd: Dictionary = r.weather_data(balance)
	return str(wd.get("icon", "clear"))


static func label_for(r: Region, balance: Dictionary) -> String:
	var wd: Dictionary = r.weather_data(balance)
	return str(wd.get("label", "clear skies"))
