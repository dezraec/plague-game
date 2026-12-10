## End screen: cause of death, epitaph, score breakdown, leaderboard rank and
## currency earned. Everything comes from GameState.last_score / last_context,
## filled in by GameState.finish_run() just before the scene change.
##
## Presentation: the title stamps in, the legacy score counts up, the rows
## cascade, and a podium finish gets confetti. All of it is cosmetic.
extends Control

var fx: Effects


func _ready() -> void:
	_build()


func _build() -> void:
	UIKit.make_background(self, Vector2(960, 540))

	var s: Dictionary = GameState.last_score
	var ctx: Dictionary = GameState.last_context
	var total := int(s.get("total", 0))

	var title := UIKit.title("GAME OVER", 34, UIKit.DANGER)
	UIKit.place(title, 0, 16, 960, 42)
	add_child(title)

	var cause := UIKit.wrapped_label(str(ctx.get("cause", "You ran out of story.")), 14, UIKit.TEXT)
	cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.place(cause, 120, 62, 720, 22)
	add_child(cause)

	var epitaph := UIKit.title(
		"\"%s\"" % str(s.get("epitaph", "An Average Plague")), 20, UIKit.GOLD)
	UIKit.place(epitaph, 0, 88, 960, 26)
	add_child(epitaph)

	var meta := UIKit.title(
		"%s   ·   seed %d   ·   %d months   ·   reached tier %d" % [
			str(ctx.get("virus_name", "Unnamed")),
			int(ctx.get("seed", 0)),
			int(ctx.get("turns", 0)),
			int(ctx.get("tier", 0)),
		], 11, UIKit.MUTED)
	UIKit.place(meta, 0, 116, 960, 14)
	add_child(meta)

	var score_label := UIKit.title("LEGACY  0", 38, UIKit.ACCENT)
	UIKit.place(score_label, 0, 132, 960, 48)
	add_child(score_label)

	var panel := UIKit.panel()
	UIKit.place(panel, 290, 190, 380, 172)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)

	for line in s.get("lines", []):
		box.add_child(_row(
			str(line.get("label", "")),
			Fmt.score(float(line.get("value", 0))), UIKit.TEXT))

	box.add_child(_row("x lifespan", "%.2f" % float(s.get("multiplier", 1.0)), UIKit.ICE))
	box.add_child(_row("milestone bonus", Fmt.score(float(s.get("bonus", 0))), UIKit.GOLD))
	box.add_child(_rule())

	var ms: Array = s.get("milestones", [])
	if ms.is_empty():
		box.add_child(_row("milestones", "none", UIKit.MUTED))
	else:
		var names: Array = []
		for m in ms:
			names.append(str(m.get("name", "")))
		var label := UIKit.wrapped_label(", ".join(names), 11, UIKit.GOLD)
		box.add_child(label)

	var rank := GameState.last_rank
	var rank_text := "not in the top 10"
	if rank > 0:
		rank_text = "#%d on the leaderboard" % rank
	var footer := UIKit.title(
		"%s   ·   +%d currency earned" % [rank_text, int(s.get("currency", 0))],
		14, UIKit.DIM)
	UIKit.place(footer, 0, 370, 960, 20)
	add_child(footer)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	UIKit.place(buttons, 300, 404, 360, 40)
	add_child(buttons)

	var retry := UIKit.button("TRY AGAIN", 15)
	retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry.pressed.connect(_on_retry)
	buttons.add_child(retry)

	var lab := UIKit.button("LAB", 15)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.pressed.connect(_on_lab)
	buttons.add_child(lab)

	var menu := UIKit.button("MENU", 15)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.pressed.connect(_on_menu)
	buttons.add_child(menu)

	var hint := UIKit.title("ESC also returns to the menu", 11, UIKit.MUTED)
	UIKit.place(hint, 0, 456, 960, 14)
	add_child(hint)

	# Effects go last so confetti draws over the whole screen.
	fx = Effects.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fx)

	_present(title, cause, epitaph, score_label, box, total, rank)


## The staged reveal: stamp, cascade, count up, confetti if you placed.
func _present(title: Label, cause: Label, epitaph: Label, score_label: Label,
		box: VBoxContainer, total: int, rank: int) -> void:
	# The title stamps down from oversized.
	Motion.pop_in(title, 1.55, 0.34)
	Motion.fade_in(cause, 0.3, 0.12)
	Motion.fade_in(epitaph, 0.3, 0.22)

	# Rows cascade in, then the number counts up.
	Motion.stagger_fade(box, 0.05, 0.22)
	Motion.count_up(score_label, 0.0, float(total), 1.0,
		func(v: float) -> String: return "LEGACY  " + Fmt.score(v))

	if rank == 1:
		fx.confetti(Vector2(480.0, 150.0), 90, 320.0)
		Sfx.tier_up()
	elif rank > 0 and rank <= 3:
		fx.confetti(Vector2(480.0, 150.0), 50, 260.0)
		Sfx.coin()
	else:
		Sfx.sting()


func _row(left: String, right: String, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UIKit.label(left, 13, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var r := UIKit.label(right, 13, color)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(r)
	return row


func _rule() -> Control:
	var line := ColorRect.new()
	line.color = UIKit.BORDER
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameState.goto_menu()


func _on_retry() -> void:
	GameState.retry_run()


func _on_lab() -> void:
	GameState.goto("res://scenes/meta_screen.tscn")


func _on_menu() -> void:
	GameState.goto_menu()
