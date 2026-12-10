## The epidemic model: one turn = one month.
##   1. Climate + weather update for every region.
##   2. Local SIR-style update inside each infected region.
##   3. Seeding of connected regions along land / sea / air links.
## Everything here is deterministic given the seeded RNG, so a run is
## reproducible from its seed (used by the headless balance simulator).
class_name Epidemic
extends RefCounted


static func step(world: World, virus: Virus, balance: Dictionary,
		rng: RandomNumberGenerator, month: int) -> Dictionary:
	var report := {
		"new_infections": 0.0,
		"new_deaths": 0.0,
		"regions_seeded": 0,
		"seeded_ids": [],
	}

	# 1. Weather first -- spread this turn reads this month's conditions.
	for id in world.order:
		var r: Region = world.regions[id]
		WeatherSystem.update_climate(r, month, balance)
		WeatherSystem.roll_weather(r, rng, balance)
		WeatherSystem.apply_weather(r, balance)

	# 2. Local epidemic curve.
	for id in world.order:
		var r: Region = world.regions[id]
		if r.infected <= 0.0:
			continue
		var res := _step_region(r, virus, balance)
		report["new_infections"] += float(res["new_inf"])
		report["new_deaths"] += float(res["dead"])

	# 3. Uninfected places slowly learn about you from the news.
	var global_awareness := world.average_awareness()
	var drift := 0.02 * global_awareness * (1.0 - clampf(virus.stealth, 0.0, 0.9) * 0.5)
	for id in world.order:
		var r: Region = world.regions[id]
		if r.infected <= 0.0 and drift > 0.0:
			r.awareness = clampf(r.awareness + drift, 0.0, 100.0)

	# 4. Jump the graph.
	report["regions_seeded"] = _spread(world, virus, balance, rng, report)
	return report


## One region, one month: logistic growth limited by susceptibles, minus
## recovery and deaths. Returns the raw numbers for the turn report.
static func _step_region(r: Region, v: Virus, b: Dictionary) -> Dictionary:
	var pop := maxf(1.0, r.population)
	var susc_frac := r.susceptible() / pop
	var climate_mult := WeatherSystem.transmission_multiplier(r, v)
	var contact := float(b.get("base_contact_rate", 0.62))
	var resistance := r.resistance()

	var inf_rate := contact * v.infectivity * climate_mult * resistance * susc_frac
	var new_inf := r.infected * inf_rate

	var recovery := r.infected * float(b.get("recovery_rate", 0.105))
	var deaths := r.infected * v.severity * float(b.get("severity_death_rate", 0.055))
	deaths = minf(deaths, r.infected)
	recovery = minf(recovery, maxf(0.0, r.infected - deaths))

	r.infected = maxf(0.0, r.infected + new_inf - recovery - deaths)
	r.recovered += recovery
	r.dead += deaths
	r.infected_ever = true

	# Visible illness and visible deaths drive awareness. Stealth delays it.
	var pressure := r.infected_frac() * float(b.get("awareness_infection_weight", 60.0)) \
		+ r.dead_frac() * float(b.get("awareness_death_weight", 400.0))
	var gain := float(b.get("awareness_growth", 0.35)) \
		+ pressure * 0.15 * (1.0 - clampf(v.stealth, 0.0, 0.9) * 0.5)
	r.awareness = clampf(r.awareness + gain, 0.0, 100.0)

	return { "new_inf": new_inf, "dead": deaths }


## Seed connected regions. A connection is a per-turn probability, not a
## certainty: pressure is driven by how saturated the source is, how infectious
## the virus is, the link type, and how well the destination suits the virus.
static func _spread(world: World, v: Virus, b: Dictionary,
		rng: RandomNumberGenerator, report: Dictionary = {}) -> int:
	var conn_mults: Dictionary = b.get("connection_multipliers", { "land": 1.0, "sea": 0.55, "air": 0.8 })
	var pressure_scale := float(b.get("spread_pressure", 0.30))
	var seeded := 0

	for id in world.order:
		var src: Region = world.regions[id]
		if src.infected < 1.0:
			continue
		# Saturation of the source: 100% infected -> max export pressure.
		var src_frac := clampf(src.infected_frac() * 25.0, 0.0, 1.0)
		var travel := WeatherSystem.travel_multiplier(src, b)
		for c in src.conns:
			if typeof(c) != TYPE_DICTIONARY:
				continue
			var dst: Region = world.regions.get(str(c.get("to", "")), null)
			if dst == null or dst.infected > 0.0:
				continue
			var link := str(c.get("type", "land"))
			var conn_mult := float(conn_mults.get(link, 1.0))
			var pressure := src_frac * v.infectivity * conn_mult * travel \
				* dst.resistance() * WeatherSystem.transmission_multiplier(dst, v) * pressure_scale
			if rng.randf() < pressure:
				dst.infected = maxf(2.0, dst.population * 0.00002)
				dst.awareness = clampf(dst.awareness + 1.5, 0.0, 100.0)
				dst.infected_ever = true
				seeded += 1
				if report.has("seeded_ids"):
					report["seeded_ids"].append(dst.id)
	return seeded
