## News headline ticker. Pure flavour, generated from run state so it comments on
## what actually just happened (new regions, deaths, cure phase) and stays funny
## rather than gory. Templates use {region}, {virus}, {tier}, {cure}, {n}.
class_name Headlines
extends RefCounted


static func generate(ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var pool := _pool_for(ctx)
	if pool.is_empty():
		return "..."
	var tpl := str(_pick(rng, pool))
	return _fill(tpl, ctx, rng)


static func _pool_for(ctx: Dictionary) -> Array:
	var p: Array = []
	var phase := str(ctx.get("phase", "Detection"))
	var regions := int(ctx.get("regions", 1))
	var infected := float(ctx.get("infected", 0.0))

	# Always-available silliness.
	p.append_array([
		"{region} reports {n} new cases. Local man insists it is 'just allergies'.",
		"WHO upgrades {virus} from 'a sniffle' to 'a problem'.",
		"Toilet paper sales up 400% in {region} as residents prepare for nothing in particular.",
		"Scientists confirm {virus} is 'not a vibe', decline to elaborate.",
		"{region} opens a new hospital. It is already full of people who 'are not sick'.",
		"Man in {region} claims garlic cured him. Garlic has declined to comment.",
		"Our reporter in {region} is now reporting from home. Forever.",
		"{virus} has been named 'Pathogen of the Month' by a magazine that will fold on Friday.",
		"Local pharmacy sells out of everything except homeopathic water.",
	])

	if regions >= 3:
		p.append_array([
			"{regions} regions now affected. The map is getting colourful in a bad way.",
			"Airline stocks down again. So is everyone's immune system, in {region}.",
			"'{virus} travel' is trending. It is not a package holiday.",
		])
	if regions >= 8:
		p.append_array([
			"{regions} regions affected. Somebody has started a conspiracy about the map itself.",
			"Global summit scheduled for next month. Catering for {regions} delegations, plus one virus.",
		])
	if infected >= 100000000.0:
		p.append_array([
			"{n} infected. The word 'unprecedented' has been retired for overuse.",
			"Economists describe the situation as '{tier}-shaped'.",
		])
	match phase:
		"Detection":
			p.append_array([
				"A lab in {region} has 'noticed something'. Rude.",
				"Health officials urge calm. Health officials are, personally, not calm.",
			])
		"Research":
			p.append_array([
				"Researchers in {region} have grown {virus} in a dish and described it as 'cheeky'.",
				"Cure research is 12% funded and 100% optimistic.",
			])
		"Trials":
			p.append_array([
				"A vaccine trial in {region} is looking for volunteers. The biscuits are reportedly excellent.",
				"Phase II results are 'promising', which is science for 'please keep funding us'.",
			])
		"Rollout":
			p.append_array([
				"Vaccine rollout reaches {region}. The queue is long and the mood is smug.",
				"{virus} described as 'on the back foot' by a man with a clipboard.",
				"Final push against {virus} announced. Somebody has printed a banner.",
			])
	return p


static func _fill(tpl: String, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var infected := float(ctx.get("infected", 0.0))
	var fake_n := maxf(1.0, infected * rng.randf_range(0.02, 0.18))
	var text := tpl
	text = text.replace("{region}", str(ctx.get("region_name", "somewhere")))
	text = text.replace("{virus}", str(ctx.get("virus_name", "the virus")))
	text = text.replace("{tier}", str(ctx.get("tier_name", "Hatchling")).to_lower())
	text = text.replace("{regions}", str(int(ctx.get("regions", 1))))
	text = text.replace("{cure}", str(int(float(ctx.get("cure", 0.0)))))
	text = text.replace("{n}", Fmt.num(fake_n))
	return text


static func _pick(rng: RandomNumberGenerator, arr: Array):
	return arr[rng.randi_range(0, arr.size() - 1)]
