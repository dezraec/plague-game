## Local top-10. Stored in user://leaderboard.json by SaveSystem.
extends Control


func _ready() -> void:
	_build()


func _build() -> void:
	UIKit.make_background(self, Vector2(960, 540))

	var title := UIKit.title("LEADERBOARD", 28, UIKit.GOLD)
	UIKit.place(title, 0, 12, 960, 34)
	add_child(title)

	var entries: Array = SaveSystem.leaderboard
	if entries.is_empty():
		var empty := UIKit.title(
			"No runs yet. Somebody has to go first.", 15, UIKit.DIM)
		UIKit.place(empty, 0, 240, 960, 20)
		add_child(empty)
	else:
		var y := 58.0
		for i in range(entries.size()):
			add_child(_row(i + 1, entries[i], y))
			y += 38.0

	var back := UIKit.button("BACK", 14)
	UIKit.place(back, 400, 486, 160, 32)
	back.pressed.connect(_on_back)
	add_child(back)


func _row(rank: int, e: Dictionary, y: float) -> Control:
	var panel := UIKit.panel(
		UIKit.PANEL_HI if rank == 1 else UIKit.PANEL,
		UIKit.GOLD if rank == 1 else UIKit.BORDER)
	UIKit.place(panel, 140, y, 680, 34)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var rank_label := UIKit.label("%d" % rank, 15, UIKit.GOLD if rank <= 3 else UIKit.MUTED)
	rank_label.custom_minimum_size = Vector2(28, 0)
	rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(rank_label)

	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", 0)
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_child(UIKit.label(str(e.get("name", "Unnamed")), 14, UIKit.TEXT))
	var sub := "%s  ·  %d turns  ·  seed %d" % [
		str(e.get("cause", "")), int(e.get("turns", 0)), int(e.get("seed", 0))]
	name_col.add_child(UIKit.label(sub, 10, UIKit.DIM))
	row.add_child(name_col)

	var score := UIKit.label(Fmt.score(float(e.get("score", 0))), 15, UIKit.ACCENT)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score.custom_minimum_size = Vector2(110, 0)
	score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(score)
	return panel


func _on_back() -> void:
	Sfx.click()
	GameState.goto_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameState.goto_menu()
