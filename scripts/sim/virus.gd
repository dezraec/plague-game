## The player. A named pathogen with a handful of stats and climate affinities.
## Stats are additive and clamped; upgrades are the only thing that touches them.
class_name Virus
extends RefCounted

var virus_name := "Unnamed"
var pathogen := "virus"
var tier := 0

var infectivity := 0.55     ## spreads faster
var severity := 0.18        ## kills faster (score, but also panic)
var stealth := 0.25         ## hides you from awareness + the cure effort
var heat_tol := 0.5         ## 0..1, pushes the ideal temperature up
var cold_tol := 0.5         ## 0..1, pushes the ideal temperature down
var humidity_pref := 0.55   ## the humidity you like best, 0..1
var humidity_tol := 0.25    ## widens the acceptable humidity band

var upgrades: Array = []    ## ids of taken upgrades, for the UI + no duplicates


## Temperature at which this virus is happiest. Neutral (0.5/0.5) lands on 20C,
## i.e. a pleasant temperate day, which is where most people live.
func ideal_temp() -> float:
	return clampf(20.0 + heat_tol * 14.0 - cold_tol * 14.0, -10.0, 42.0)


## Apply only the stat-shaped keys of an effects dictionary. Anything else
## (cure delays, awareness, seeding, ...) is the Run's job.
func apply_stat_effects(effects: Dictionary) -> void:
	for k in effects.keys():
		var key := str(k)
		var val := float(effects[k])
		match key:
			"infectivity": infectivity += val
			"severity": severity += val
			"stealth": stealth += val
			"heat_tol": heat_tol += val
			"cold_tol": cold_tol += val
			"humidity_pref": humidity_pref += val
			"humidity_tol": humidity_tol += val
			_:
				pass  # not a stat key -- Run handles it
	_clamp()


func _clamp() -> void:
	infectivity = clampf(infectivity, 0.05, 1.6)
	severity = clampf(severity, 0.0, 0.6)
	stealth = clampf(stealth, 0.0, 0.92)
	heat_tol = clampf(heat_tol, 0.0, 1.0)
	cold_tol = clampf(cold_tol, 0.0, 1.0)
	humidity_pref = clampf(humidity_pref, 0.0, 1.0)
	humidity_tol = clampf(humidity_tol, 0.0, 1.0)


## Called when the run crosses an infection milestone. Tier is mostly cosmetic
## (sprite + name) with a small, deliberate power bump.
func set_tier(new_tier: int, balance: Dictionary) -> void:
	if new_tier <= tier:
		return
	var bump := float(balance.get("tier_infectivity_bonus", 0.03))
	infectivity += bump * float(new_tier - tier)
	tier = new_tier
	_clamp()


func tier_name(balance: Dictionary) -> String:
	var names: Array = balance.get("tier_names", ["Hatchling", "Pest", "Plague", "Apex"])
	return str(names[clampi(tier, 0, names.size() - 1)])


## One-line summary for the debug panel / tooltips.
func summary() -> String:
	return "inf %.2f  sev %.2f  stl %.2f  ideal %s  hum %.2f" % [
		infectivity, severity, stealth, Fmt.temp(ideal_temp()), humidity_pref
	]
