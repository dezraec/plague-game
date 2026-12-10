## UI smoke test: drives a whole run through the real screens and checks that
## nothing throws. Covers the parts headless_sim.gd cannot -- scene changes,
## the fade, the effects overlay, toasts, the game-over reveal.
##
##   godot --path . -s res://tests/ui_smoke.gd
##
## Run it WITHOUT --headless: headless uses a dummy renderer, so no _draw() code
## ever executes and drawing bugs would slip through. A window opens for a few
## seconds and closes itself.
extends SceneTree

const SEED := "12345"


func _initialize() -> void:
	_run.call_deferred()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _run() -> void:
	var gs = root.get_node("GameState")

	# 1. Boot through the normal flow: menu -> Start -> game screen.
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _wait(0.5)
	var menu = current_scene
	if menu == null or not menu.has_method("_on_start"):
		print("FAIL: main menu did not load")
		quit(1)
		return
	menu.name_edit.text = "Smoke Test"
	menu.seed_edit.text = SEED
	menu._on_start()
	await _wait(0.6)

	var game = current_scene
	if game == null or not game.has_method("_on_choice"):
		print("FAIL: game screen did not open")
		quit(1)
		return

	# 2. Play it out. Cycling choices exercises every juice path: stat chips,
	#    gambles, seeded-region rings, tier-ups, milestones, phase changes.
	var turns := 0
	for i in range(300):
		if gs.run == null or gs.run.ended:
			break
		if not is_instance_valid(game):
			print("FAIL: game screen vanished at turn ", gs.run.turn)
			quit(1)
			return
		var card: Dictionary = gs.run.pending
		var n := 0
		if str(card.get("kind", "event")) == "upgrade":
			n = (card.get("offers", []) as Array).size()
		else:
			n = (card.get("choices", []) as Array).size()
		if n <= 0:
			print("FAIL: no choices at turn ", gs.run.turn)
			quit(1)
			return
		game._on_choice(i % n)
		turns += 1
		await _wait(0.02)

	print("played %d turns · ended=%s · tier=%s · cause=%s" % [
		turns, str(gs.run.ended), gs.run.tier_name(), gs.run.cause])
	if turns < 5:
		print("FAIL: run collapsed almost immediately")
		quit(1)
		return

	# 3. End screen.
	if not gs.run.ended:
		gs.run.ended = true
		gs.run.cause = "Smoke test."
	gs.finish_run()
	change_scene_to_file("res://scenes/game_over.tscn")
	await _wait(0.9)
	print("game over screen: ", current_scene)

	# 4. Retry must produce a fresh run on the game screen.
	current_scene._on_retry()
	await _wait(0.7)
	if gs.run == null or gs.run.ended:
		print("FAIL: retry did not start a fresh run")
		quit(1)
		return

	print("UI smoke test passed.")
	quit(0)
