## Headless balance simulator.
##
##   godot --headless --path . -s res://tests/headless_sim.gd
##   godot --headless --path . -s res://tests/headless_sim.gd -- 500
##
## Plays N seeded games with RANDOM choices (a stand-in for an average player)
## and prints run length, score, spread and end-cause distribution so you can
## tune data/balance.json without touching a single script.
##
## It drives Run directly -- no scenes, no autoloads -- which is why the whole
## simulation lives in scripts/sim/ and never touches a node.
extends SceneTree

const ContentDB := preload("res://scripts/content/content_db.gd")
const RunScript := preload("res://scripts/sim/run.gd")
const ScoringScript := preload("res://scripts/sim/scoring.gd")

const MAX_TURNS := 400


func _initialize() -> void:
	var runs := 200
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and str(args[0]).is_valid_int():
		runs = maxi(1, int(args[0]))

	var db := ContentDB.new()
	db.load_all()
	if not db.errors.is_empty():
		print("DATA ERRORS: ", db.errors)

	print("Running %d simulated games (random choices)...\n" % runs)

	var turns_sum := 0.0
	var score_sum := 0.0
	var peak_sum := 0.0
	var dead_sum := 0.0
	var regions_sum := 0.0
	var cure_sum := 0.0
	var min_turns := 9999
	var max_turns := 0
	var min_score := 1.0e18
	var max_score := 0.0
	var causes: Dictionary = {}
	# Event variety: how often does the same card come up twice in one run?
	var events_sum := 0.0
	var distinct_sum := 0.0
	var repeats_sum := 0.0
	var worst_repeat_sum := 0.0
	var all_seen: Dictionary = {}

	for i in range(runs):
		var seed_value := i * 7919 + 13
		var r := RunScript.new()
		r.setup(seed_value, db, {
			"virus_name": "Sim",
			"origin": "bat_cave",
			"pathogen": "virus",
		})

		var guard := 0
		var seen: Dictionary = {}
		while not r.ended and guard < MAX_TURNS:
			guard += 1
			if str(r.pending.get("kind", "event")) == "event" and str(r.pending.get("id", "")) != "":
				var eid := str(r.pending["id"])
				seen[eid] = int(seen.get(eid, 0)) + 1
				all_seen[eid] = true
			var count := 1
			if str(r.pending.get("kind", "event")) == "upgrade":
				var offers: Array = r.pending.get("offers", [])
				count = maxi(1, offers.size())
			else:
				var choices: Array = r.pending.get("choices", [])
				count = maxi(1, choices.size())
			r.choose(r.rng.randi_range(0, count - 1))

		var ctx: Dictionary = r.score_ctx()
		var scoreboard: Dictionary = ScoringScript.breakdown(ctx, r.balance)
		var total_score := int(scoreboard.get("total", 0))

		turns_sum += float(r.turn)
		score_sum += float(total_score)
		peak_sum += float(ctx.get("peak_infected", 0.0))
		dead_sum += float(ctx.get("dead", 0.0))
		regions_sum += float(ctx.get("regions_ever", 0))
		cure_sum += r.cure.progress
		min_turns = mini(min_turns, r.turn)
		max_turns = maxi(max_turns, r.turn)
		min_score = minf(min_score, float(total_score))
		max_score = maxf(max_score, float(total_score))

		var cause := str(r.cause)
		causes[cause] = int(causes.get(cause, 0)) + 1

		var ev_total := 0
		var worst := 0
		for id in seen.keys():
			ev_total += int(seen[id])
			worst = maxi(worst, int(seen[id]))
		events_sum += float(ev_total)
		distinct_sum += float(seen.size())
		repeats_sum += float(ev_total - seen.size())
		worst_repeat_sum += float(worst)

	var n := float(runs)
	print("turns      avg %5.1f   min %d   max %d" % [turns_sum / n, min_turns, max_turns])
	print("score      avg %8.0f  min %.0f  max %.0f" % [score_sum / n, min_score, max_score])
	print("peak inf   avg %s" % Fmt.num(peak_sum / n))
	print("deaths     avg %s" % Fmt.num(dead_sum / n))
	print("regions    avg %5.1f" % (regions_sum / n))
	print("cure @ end avg %5.1f%%" % (cure_sum / n))
	print("\nevent variety (per run):")
	print("  cards drawn  avg %5.1f   distinct %5.1f   repeats %5.1f" % [events_sum / n, distinct_sum / n, repeats_sum / n])
	print("  most-repeated card shown avg %.2f times   (%d different cards seen overall)" % [worst_repeat_sum / n, all_seen.size()])

	print("\nend causes:")
	for k in causes.keys():
		print("  %4d  %s" % [int(causes[k]), k])

	print("\nTarget from the design spec: ~40-60 turns per run.")
	quit()
