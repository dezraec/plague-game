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

# A full-screen fade that lives above every scene (on its own CanvasLayer) so
# scene changes read as a cut rather than a jump. Owned here because this is the
# only script allowed to change scenes.
var _fade: ColorRect
var _fade_busy := false
var _pending_path := ""


func _ready() -> void:
	content = ContentDatabase.new()
	content.load_all()
	for e in content.errors:
		push_warning("Content: " + str(e))
	_build_fade()


func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)

	_fade = ColorRect.new()
	_fade.color = Color(UIKit.BG, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)

	# The first scene fades in from black rather than appearing.
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.4)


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


## Fade out, swap, fade back in. A call made mid-fade is queued rather than
## dropped, so a fast double-press can never leave the player on a dead screen.
func goto(path: String) -> void:
	if _fade == null:
		get_tree().change_scene_to_file(path)
		return
	if _fade_busy:
		_pending_path = path
		return
	_fade_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.14)
	tw.tween_callback(func() -> void:
		get_tree().change_scene_to_file(path))
	tw.tween_interval(0.02)
	tw.tween_property(_fade, "color:a", 0.0, 0.24)
	tw.tween_callback(_on_fade_done)


func _on_fade_done() -> void:
	_fade_busy = false
	if _pending_path != "":
		var next := _pending_path
		_pending_path = ""
		goto(next)


func goto_menu() -> void:
	run = null
	goto("res://scenes/main_menu.tscn")
