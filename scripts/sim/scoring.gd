## Legacy score. Four contributors weighted so no single stat dominates:
## peak infected, total dead, regions reached, and lifespan -- which acts as a
## multiplier on the other three. Flat bonuses come from milestones.
## Also derives the meta-currency payout for the run.
class_name Scoring
extends RefCounted


## ctx = Run.score_ctx(); b = balance dictionary. Returns the full breakdown
## the game-over screen renders, plus the currency earned.
static func breakdown(ctx: Dictionary, b: Dictionary) -> Dictionary:
	var s: Dictionary = b.get("score", {})
	var inf_pts := float(ctx.get("peak_infected", 0.0)) / 1000000.0 \
		* float(s.get("infected_per_million", 120.0))
	var dead_pts := float(ctx.get("dead", 0.0)) / 1000000.0 \
		* float(s.get("dead_per_million", 90.0))
	var region_pts := float(ctx.get("regions_ever", 0)) * float(s.get("region_points", 900.0))

	var base := inf_pts + dead_pts + region_pts
	var lifespan_mult := 1.0 + float(ctx.get("turns", 0)) * float(s.get("lifespan_per_turn", 0.012))

	var bonus := 0.0
	var milestones: Array = []
	var hit: Array = ctx.get("milestones", [])
	for m in b.get("milestones", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("id", "")) in hit:
			var pts := float(m.get("points", 0))
			bonus += pts
			milestones.append({ "name": str(m.get("name", "")), "points": int(pts) })

	var total := base * lifespan_mult + bonus
	var divisor := maxf(1.0, float(s.get("currency_divisor", 1000.0)))

	return {
		"total": int(round(total)),
		"base": int(round(base)),
		"multiplier": lifespan_mult,
		"bonus": int(round(bonus)),
		"lines": [
			{ "label": "Peak infected", "value": int(round(inf_pts)) },
			{ "label": "Bodies (abstract)", "value": int(round(dead_pts)) },
			{ "label": "Regions reached", "value": int(round(region_pts)) },
		],
		"milestones": milestones,
		"currency": int(total / divisor),
		"epitaph": epitaph(ctx),
	}


## A BitLife-style title for the gravestone. Deterministic-ish: derived from
## run stats, so it reads like a summary rather than a random joke.
static func epitaph(ctx: Dictionary) -> String:
	var turns := int(ctx.get("turns", 0))
	var regions := int(ctx.get("regions_ever", 0))
	var peak := float(ctx.get("peak_infected", 0.0))

	if regions >= 18:
		return "The One Everyone Remembers"
	if peak >= 1000000000.0:
		return "A Billion Little Sneezes"
	if turns >= 50 and regions >= 10:
		return "The Long, Unpleasant Goodbye"
	if turns >= 40:
		return "Outlasted By A Committee"
	if regions <= 2:
		return "Local Menace, Brief Career"
	if float(ctx.get("dead", 0.0)) < 1.0:
		return "Never Killed Anyone. Deeply Embarrassing."
	if turns <= 15:
		return "Flash In The Pan(demic)"
	if regions >= 10:
		return "Global Headache, Small Print"
	return "A Perfectly Average Plague"
