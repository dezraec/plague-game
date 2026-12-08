## Glue between the pure simulation (Run) and the screens. Owns the content
## database, the current run, and the last scoring result, and is the only place
## that changes scenes.
extends Node

var content: ContentDatabase
var run: Run = null
var last_score: Dictionary = {}
var last_context: Dictionary = {}
var last_rank := 0
var last_options: Dictionary = {}

var debug_panel := false


func _ready() -> void:
	content = ContentDatabase.new()
	content.load_all()
	for e in content.errors:
		push_warning("Content: " + str(e))


func has_active_run() -> bool:
	return run != null


func start_run(opts: Dictionary) -> void:
	var seed_text := str(opts.get("seed", "")).strip_edges()
	var s := 0
	if seed_text != "" and seed_text.is_valid_int():
		s = int(seed_text)
	else:
		s = int(Time.get_unix_time_from_system() * 1000.0) % 2000000000

	var o := opts.duplicate(true)
	o["seed_used"] = s
	# Meta-unlocked evolution cards join the pool for this run.
	o["meta_unlocked"] = SaveSystem.unlocked_upgrade_ids()

	run = Run.new()
	run.setup(s, content, o)

	last_score = {}
	last_context = {}
	last_rank = 0
	last_options = o
	goto("res://scenes/game.tscn")


func finish_run() -> void:
	if run == null:
		return
	var ctx := run.score_ctx()
	last_score = Scoring.breakdown(ctx, run.balance)
	last_context = ctx
	var entry := {
		"name": run.virus.virus_name,
		"score": int(last_score.get("total", 0)),
		"cause": run.cause,
		"seed": run.seed_value,
		"turns": run.turn,
		"epitaph": str(last_score.get("epitaph", "")),
		"date": Time.get_date_string_from_system(),
	}
	last_rank = SaveSystem.record_run(entry, int(last_score.get("currency", 0)))


func retry_run() -> void:
	var opts := last_options.duplicate(true)
	# Same origin/pathogen/name, fresh seed unless the player typed one.
	opts["seed"] = str(last_options.get("seed", ""))
	start_run(opts)


func goto(path: String) -> void:
	get_tree().change_scene_to_file(path)


func goto_menu() -> void:
	run = null
	goto("res://scenes/main_menu.tscn")
