## The global cure effort. Advances every turn and never stops; the player can
## only slow it down, with harsh diminishing returns, so every run ends.
## Four phases: Detection -> Research -> Trials -> Rollout.
class_name CureEffort
extends RefCounted

var progress := 0.0        ## 0..100
var phase_index := 0
var phase_name := "Detection"
var delay_stacks := 0      ## how many times the player has slowed the cure
var rate_this_turn := 0.0
var recent_rates: Array = []  ## last few turns, for the debug readout


func setup(balance: Dictionary) -> void:
	progress = 0.0
	phase_index = 0
	delay_stacks = 0
	rate_this_turn = 0.0
	recent_rates.clear()
	phase_name = str(_phase_names(balance)[0])


func _phase_names(balance: Dictionary) -> Array:
	return balance.get("cure_phase_names", ["Detection", "Research", "Trials", "Rollout"])


## Advance one month and return how many percentage points were added.
func advance(world: World, virus: Virus, balance: Dictionary) -> float:
	var awareness := world.peak_awareness()
	var regions_hit := float(world.infected_region_count())
	var death_ratio := world.total_dead() / maxf(1.0, world.total_population)

	var rate := float(balance.get("cure_base_rate", 0.72))
	# Everyone knowing about you is the single biggest accelerator.
	rate *= 0.4 + (awareness / 100.0) * float(balance.get("cure_awareness_weight", 1.3))
	rate *= 1.0 + regions_hit * float(balance.get("cure_region_weight", 0.06))
	rate *= 1.0 + death_ratio * float(balance.get("cure_death_weight", 9.0))
	# Stealth hides you from the researchers for a while.
	rate *= 1.0 - clampf(virus.stealth, 0.0, 0.9) * float(balance.get("cure_stealth_weight", 0.45))
	# Bad weather in the field slows the labs too.
	rate *= world.weather_cure_factor(balance)
	rate *= _phase_mult(balance)

	rate_this_turn = rate
	progress = clampf(progress + rate, 0.0, 100.0)
	recent_rates.append(rate)
	if recent_rates.size() > 8:
		recent_rates.pop_front()
	update_phase(balance)
	return rate


func _phase_mult(balance: Dictionary) -> float:
	var arr: Array = balance.get("cure_phase_mult", [0.8, 1.05, 1.35, 1.7])
	return float(arr[clampi(phase_index, 0, arr.size() - 1)])


## Player tools that buy time. First delay is strong, later ones are weak.
## A negative `points` means the cure got a free boost (a bad event outcome).
func apply_delay(points: float, balance: Dictionary) -> float:
	if points < 0.0:
		var boost := absf(points)
		progress = clampf(progress + boost, 0.0, 100.0)
		update_phase(balance)
		return -boost
	var decay := float(balance.get("delay_decay", 0.62))
	var effective := points * pow(decay, float(delay_stacks))
	progress = clampf(progress - effective, 0.0, 100.0)
	delay_stacks += 1
	update_phase(balance)
	return effective


func update_phase(balance: Dictionary) -> void:
	var thresholds: Array = balance.get("cure_phase_thresholds", [25.0, 50.0, 75.0])
	var idx := 0
	for i in range(thresholds.size()):
		if progress >= float(thresholds[i]):
			idx = i + 1
	phase_index = clampi(idx, 0, _phase_names(balance).size() - 1)
	phase_name = str(_phase_names(balance)[phase_index])


func is_complete() -> bool:
	return progress >= 100.0
