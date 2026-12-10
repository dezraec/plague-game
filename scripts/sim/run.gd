## A single run of the game, start to finish. This is the whole game as a pure
## object: no nodes, no signals, no autoloads. The UI is a thin renderer over
## this, and tests/headless_sim.gd drives it directly for balance tuning.
##
## Turn shape:
##   setup()            -> seed patient zero, present card #1
##   choose(i)          -> apply the card's effects, step the world one month
##                         (weather -> infection -> spread -> cure), present
##                         the next card, or end the run.
class_name Run
extends RefCounted

var content: ContentDatabase
var rng := RandomNumberGenerator.new()
var world: World
var virus: Virus
var cure: CureEffort
var deck: EventDeck
var pool: UpgradePool
var balance: Dictionary = {}

var seed_value := 0
var turn := 1              ## one turn = one month
var month := 0             ## 0 = January
var ended := false
var cause := ""

var origin_id := ""
var pathogen_id := ""
var start_region_id := ""

var pending: Dictionary = {}   ## the card currently on screen
var force_upgrade := false     ## set when a tier-up should offer evolution picks
var next_upgrade_turn := 6

var headline := ""
var last_result := ""
var turn_report: Dictionary = {}
var milestones_hit: Array = []
var peak_infected := 0.0
var regions_ever := 0
var meta_unlocked: Array = []

# --- per-turn "what just changed" flags ------------------------------------
# Set at the start of every world tick and reported back through choose(), so
# the UI can celebrate / wince without having to diff state itself.
var tier_up := false
var new_milestones: Array = []
var seeded_ids: Array = []


# --- lifecycle ---------------------------------------------------------------

func setup(p_seed: int, db: ContentDatabase, opts: Dictionary = {}) -> void:
	content = db
	balance = content.balance
	seed_value = p_seed
	rng = RandomNumberGenerator.new()
	rng.seed = p_seed

	world = World.new()
	world.load_from_dict(content.regions_data)

	virus = Virus.new()
	virus.virus_name = str(opts.get("virus_name", "Unnamed"))

	deck = EventDeck.new()
	deck.load_from_array(content.events)
	pool = UpgradePool.new()
	pool.load_from_array(content.upgrades)

	cure = CureEffort.new()
	cure.setup(balance)

	origin_id = str(opts.get("origin", "bat_cave"))
	pathogen_id = str(opts.get("pathogen", "virus"))
	meta_unlocked = opts.get("meta_unlocked", [])

	if world.order.is_empty():
		ended = true
		cause = "The world failed to load. Even the map gave up."
		return

	var origin := content.find_origin(origin_id)
	if origin.is_empty():
		origin = { "start_region": "china", "effects": {} }
	start_region_id = str(origin.get("start_region", "china"))
	if not world.has_region(start_region_id):
		start_region_id = str(world.order[0])

	virus.apply_stat_effects(origin.get("effects", {}))
	var path := content.find_pathogen(pathogen_id)
	if not path.is_empty():
		virus.apply_stat_effects(path.get("effects", {}))

	# Patient zero: a couple of particles in a warm room. Barely a headline.
	var home := world.region(start_region_id)
	home.infected = maxf(3.0, home.population * 0.000002)
	home.infected_ever = true

	turn = 1
	month = 0
	ended = false
	next_upgrade_turn = int(balance.get("upgrade_interval", 7))
	peak_infected = world.total_infected()
	regions_ever = 1
	tier_up = false
	new_milestones.clear()
	seeded_ids.clear()
	_init_climate()
	_present_next()


## Give every region sane starting temperature/humidity so the map isn't blank
## before the first world step.
func _init_climate() -> void:
	for id in world.order:
		var r: Region = world.regions[id]
		WeatherSystem.update_climate(r, month, balance)
		WeatherSystem.apply_weather(r, balance)


## The player picked option `index` of the current card.
## Returns a small report of what happened:
##   { result: String, game_over: bool, effects: Dictionary, gambled: String,
##     tier_up: bool, milestones: Array, seeded: Array, cure_delta: float,
##     infected_delta: float, dead_delta: float }
## The UI uses this to react; nothing in the sim itself depends on it.
func choose(index: int) -> Dictionary:
	if ended or pending.is_empty():
		return _outcome("", {}, "", 0.0, 0.0, 0.0)

	var card := pending
	pending = {}
	var result_text := ""
	var fx: Dictionary = {}
	var gambled := ""
	var kind := str(card.get("kind", "event"))

	if kind == "upgrade":
		var offers: Array = card.get("offers", [])
		if index >= 0 and index < offers.size():
			var u: Dictionary = offers[index]
			fx = u.get("effects", {})
			result_text = _take_upgrade(u)
	else:
		var choices: Array = card.get("choices", [])
		if index >= 0 and index < choices.size():
			var resolved := _resolve_choice(choices[index])
			result_text = str(resolved.get("result", ""))
			fx = resolved.get("effects", {})
			gambled = str(resolved.get("gambled", ""))

	last_result = result_text
	if ended:
		return _outcome(result_text, fx, gambled, 0.0, 0.0, 0.0)

	# Snapshot the numbers the juice layer animates.
	var infected_before := world.total_infected()
	var dead_before := world.total_dead()
	var cure_before := cure.progress

	_advance_world()
	if ended:
		return _outcome(result_text, fx, gambled,
			world.total_infected() - infected_before,
			world.total_dead() - dead_before,
			cure.progress - cure_before)

	var report := _outcome(result_text, fx, gambled,
		world.total_infected() - infected_before,
		world.total_dead() - dead_before,
		cure.progress - cure_before)

	_present_next()
	return report


func _outcome(result_text: String, fx: Dictionary, gambled: String,
		infected_delta: float, dead_delta: float, cure_delta: float) -> Dictionary:
	var out := {
		"result": result_text,
		"effects": fx,
		"gambled": gambled,
		"game_over": ended,
		"tier_up": tier_up,
		"milestones": new_milestones.duplicate(),
		"seeded": seeded_ids.duplicate(),
		"infected_delta": infected_delta,
		"dead_delta": dead_delta,
		"cure_delta": cure_delta,
	}
	return out


# --- the month tick ----------------------------------------------------------

func _advance_world() -> void:
	turn += 1
	month = (month + 1) % 12

	tier_up = false
	new_milestones.clear()
	seeded_ids.clear()

	turn_report = Epidemic.step(world, virus, balance, rng, month)
	turn_report["cure_rate"] = cure.advance(world, virus, balance)

	peak_infected = maxf(peak_infected, world.total_infected())
	regions_ever = maxi(regions_ever, world.infected_region_count())

	var tier_before := virus.tier
	var milestones_before := milestones_hit.size()

	_update_tier()
	_award_milestones()

	tier_up = virus.tier > tier_before
	for i in range(milestones_before, milestones_hit.size()):
		new_milestones.append(str(milestones_hit[i]))

	var seeded = turn_report.get("seeded_ids", [])
	if typeof(seeded) == TYPE_ARRAY:
		seeded_ids = seeded

	headline = Headlines.generate(_ctx(), rng)
	_check_end()


func _update_tier() -> void:
	var thresholds: Array = balance.get("tier_thresholds", [0.0, 25000.0, 5000000.0, 400000000.0])
	var inf := world.total_infected()
	var wanted := 0
	for i in range(thresholds.size()):
		if inf >= float(thresholds[i]):
			wanted = i
	if wanted > virus.tier:
		virus.set_tier(wanted, balance)
		force_upgrade = true


func _award_milestones() -> void:
	for m in balance.get("milestones", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var id := str(m.get("id", ""))
		if id == "" or id in milestones_hit:
			continue
		var stat := str(m.get("stat", ""))
		var threshold := float(m.get("threshold", 0.0))
		var value := 0.0
		match stat:
			"regions": value = float(regions_ever)
			"infected": value = peak_infected
			"dead": value = world.total_dead()
			"turn": value = float(turn)
			_: value = 0.0
		if value >= threshold:
			milestones_hit.append(id)


func _check_end() -> void:
	if cure.is_complete():
		ended = true
		var causes: Array = balance.get("causes_of_death", ["Wiped out by a vaccine rollout."])
		cause = str(causes[0])
		pending = {}
		return
	if world.total_infected() < 1.0:
		ended = true
		cause = "Nobody is susceptible any more. You are yesterday's pathogen."
		pending = {}


func _present_next() -> void:
	if ended:
		pending = {}
		return

	var ctx := _ctx()

	if force_upgrade or turn >= next_upgrade_turn:
		var offers := pool.offer(ctx, rng, int(balance.get("upgrade_offer_count", 3)))
		if offers.size() >= 2:
			pending = {
				"kind": "upgrade",
				"text": "A mutation is knocking. Pick one:",
				"offers": offers,
			}
			force_upgrade = false
			next_upgrade_turn = turn + int(balance.get("upgrade_interval", 7))
			return
	force_upgrade = false

	var card := deck.draw(ctx, rng)
	if card.is_empty():
		pending = {
			"kind": "event",
			"text": "A quiet month. Somebody sneezed responsibly and everyone went home.",
			"choices": [ { "label": "Continue", "effects": {}, "result": "" } ],
		}
	else:
		pending = card


# --- card resolution ---------------------------------------------------------

## Returns { result, effects, gambled } -- `gambled` is "success", "fail" or ""
## so the UI can play a jackpot or a groan without re-rolling anything.
func _resolve_choice(c: Dictionary) -> Dictionary:
	var result := str(c.get("result", ""))
	var fx: Dictionary = c.get("effects", {})
	var gambled := ""
	if c.has("gamble"):
		var g: Dictionary = c["gamble"]
		if rng.randf() < float(g.get("chance", 0.5)):
			fx = g.get("success", {})
			result = str(g.get("success_result", result))
			gambled = "success"
		else:
			fx = g.get("fail", {})
			result = str(g.get("fail_result", result))
			gambled = "fail"
	_apply_effects(fx)
	return { "result": result, "effects": fx, "gambled": gambled }


func _take_upgrade(u: Dictionary) -> String:
	var id := str(u.get("id", ""))
	if id != "" and not (id in virus.upgrades):
		virus.upgrades.append(id)
	_apply_effects(u.get("effects", {}))
	return "Evolution acquired: %s" % str(u.get("name", id))


## Single funnel for every stat change in the game, so events, evolution picks
## and origin bonuses all behave identically.
func _apply_effects(fx: Dictionary) -> void:
	if fx.is_empty():
		return
	virus.apply_stat_effects(fx)
	for k in fx.keys():
		var key := str(k)
		var val := float(fx[k])
		match key:
			"cure_delay":
				cure.apply_delay(val, balance)
			"awareness":
				_bump_awareness(val)
			"infect_random":
				_infect_random(val)
			"infect_origin":
				var home := world.region(start_region_id)
				if home != null:
					home.infected += minf(home.population * val, home.susceptible())
					home.infected_ever = true
			"kill_random":
				var r := world.random_infected_region(rng)
				if r != null:
					var killed := minf(r.infected * val, r.infected)
					r.infected -= killed
					r.dead += killed
			_:
				pass  # stat keys already handled by the virus


func _bump_awareness(amount: float) -> void:
	for id in world.order:
		var r: Region = world.regions[id]
		r.awareness = clampf(r.awareness + amount, 0.0, 100.0)


func _infect_random(frac: float) -> void:
	var r := world.random_region(rng)
	if r == null:
		return
	r.infected += minf(r.population * frac, r.susceptible())
	r.infected_ever = true


# --- read-only views for the UI ---------------------------------------------

func _ctx() -> Dictionary:
	var r := world.random_infected_region(rng)
	return {
		"turn": turn,
		"month": month,
		"infected": world.total_infected(),
		"dead": world.total_dead(),
		"regions": world.infected_region_count(),
		"awareness": world.peak_awareness(),
		"tier": virus.tier,
		"phase": cure.phase_name,
		"phase_index": cure.phase_index,
		"cure": cure.progress,
		"region_name": r.display_name if r != null else "somewhere",
		"upgrades": virus.upgrades,
		"meta_unlocked": meta_unlocked,
		"world_pop": world.total_population,
		"virus_name": virus.virus_name,
		"tier_name": virus.tier_name(balance),
	}


func tier_name() -> String:
	return virus.tier_name(balance)


func summary_line() -> String:
	return "Turn %d  %s  infected %s  dead %s  cure %.1f%%" % [
		turn, tier_name(), Fmt.num(world.total_infected()),
		Fmt.num(world.total_dead()), cure.progress
	]


## Everything the scoring screen needs, and nothing else.
func score_ctx() -> Dictionary:
	return {
		"seed": seed_value,
		"turns": turn,
		"peak_infected": peak_infected,
		"dead": world.total_dead(),
		"regions_ever": regions_ever,
		"milestones": milestones_hit,
		"virus_name": virus.virus_name,
		"tier": virus.tier,
		"cause": cause,
		"origin": origin_id,
		"pathogen": pathogen_id,
	}
