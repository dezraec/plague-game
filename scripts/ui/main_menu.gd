## Main menu: name your virus, pick an origin + pathogen from what the Lab has
## unlocked, optionally paste a seed for a reproducible run, then go.
extends Control

var name_edit: LineEdit
var seed_edit: LineEdit
var origin_opt: OptionButton
var pathogen_opt: OptionButton
var origin_ids: Array = []
var pathogen_ids: Array = []
var error_label: Label
var mascot: VirusMascot
var _t := 0.0


func _ready() -> void:
	_build()
	var db := GameState.content
	if db != null and not db.errors.is_empty():
		error_label.text = "Data warning: " + str(db.errors[0])
	set_process(true)


## Cycle the mascot through the evolution tiers so the menu shows off all four.
func _process(delta: float) -> void:
	_t += delta
	if mascot != null:
		mascot.set_tier(int(_t / 3.5) % 4)


func _build() -> void:
	UIKit.make_background(self, Vector2(960, 540))

	mascot = VirusMascot.new()
	UIKit.place(mascot, 400, 14, 160, 160)
	add_child(mascot)

	var title := UIKit.title("PLAGUE INC-ISH", 34, UIKit.ACCENT)
	UIKit.place(title, 0, 168, 960, 42)
	add_child(title)
	Motion.pop_in(title, 0.86, 0.36)

	var sub := UIKit.title(
		"Plague Inc meets BitLife.  Be the virus.  Regret it.", 14, UIKit.DIM)
	UIKit.place(sub, 0, 212, 960, 18)
	add_child(sub)

	var hint := UIKit.title(
		"Each turn is one month.  The cure always wins eventually -- the score is what you leave behind.",
		12, UIKit.MUTED)
	UIKit.place(hint, 0, 232, 960, 16)
	add_child(hint)

	var panel := UIKit.panel()
	UIKit.place(panel, 250, 256, 460, 206)
	add_child(panel)
	Motion.pop_in(panel, 0.95, 0.3, 0.06)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	name_edit = LineEdit.new()
	name_edit.text = "Viral McCoughface"
	name_edit.max_length = 24
	name_edit.add_theme_font_size_override("font_size", 14)
	box.add_child(_row("NAME", name_edit))

	origin_opt = OptionButton.new()
	origin_opt.add_theme_font_size_override("font_size", 14)
	_fill_options(origin_opt, "origins", origin_ids)
	box.add_child(_row("ORIGIN", origin_opt))

	pathogen_opt = OptionButton.new()
	pathogen_opt.add_theme_font_size_override("font_size", 14)
	_fill_options(pathogen_opt, "pathogens", pathogen_ids)
	box.add_child(_row("PATHOGEN", pathogen_opt))

	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "random"
	seed_edit.max_length = 12
	seed_edit.add_theme_font_size_override("font_size", 14)
	box.add_child(_row("SEED", seed_edit))

	var start := UIKit.button("START INFECTION", 16)
	start.custom_minimum_size = Vector2(0, 42)
	start.pressed.connect(_on_start)
	box.add_child(start)

	error_label = UIKit.label("", 12, UIKit.DANGER)
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.place(error_label, 0, 470, 960, 16)
	add_child(error_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	UIKit.place(row, 300, 490, 360, 32)
	add_child(row)

	var lab := UIKit.button("LAB", 14)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.pressed.connect(_on_lab)
	row.add_child(lab)

	var scores := UIKit.button("SCORES", 14)
	scores.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scores.pressed.connect(_on_scores)
	row.add_child(scores)

	var quit := UIKit.button("QUIT", 14)
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(_on_quit)
	row.add_child(quit)

	var best := UIKit.title(
		"best score %s   ·   runs %d   ·   currency %d" % [
			Fmt.score(float(SaveSystem.meta.get("best_score", 0))),
			int(SaveSystem.meta.get("runs", 0)),
			int(SaveSystem.meta.get("currency", 0)),
		], 11, UIKit.MUTED)
	UIKit.place(best, 0, 526, 960, 14)
	add_child(best)


## Caption on the left, control on the right.
func _row(caption: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var cap := UIKit.label(caption, 12, UIKit.DIM)
	cap.custom_minimum_size = Vector2(96, 0)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cap)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


## Only unlocked entries are selectable; the Lab is where you buy the rest.
func _fill_options(opt: OptionButton, kind: String, id_sink: Array) -> void:
	id_sink.clear()
	var source: Array = []
	if GameState.content != null:
		source = GameState.content.origins if kind == "origins" else GameState.content.pathogens
	for item in source:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", ""))
		if not SaveSystem.is_unlocked(kind, id):
			continue
		id_sink.append(id)
		var extra := ""
		if kind == "origins":
			extra = "  (%s)" % _region_title(str(item.get("start_region", "")))
		opt.add_item(str(item.get("name", id)) + extra)
	if id_sink.is_empty():
		opt.add_item("none available")
		id_sink.append("")


func _region_title(region_id: String) -> String:
	if GameState.content == null:
		return region_id
	for rd in GameState.content.regions_data.get("regions", []):
		if str(rd.get("id", "")) == region_id:
			return str(rd.get("name", region_id))
	return region_id


func _selected_id(opt: OptionButton, ids: Array) -> String:
	var idx := opt.selected
	if idx < 0 or idx >= ids.size():
		return ""
	return str(ids[idx])


func _on_start() -> void:
	Sfx.fanfare()
	var typed := name_edit.text.strip_edges()
	var opts := {
		"virus_name": typed if typed != "" else "Unnamed",
		"origin": _selected_id(origin_opt, origin_ids),
		"pathogen": _selected_id(pathogen_opt, pathogen_ids),
		"seed": seed_edit.text,
	}
	GameState.start_run(opts)


func _on_lab() -> void:
	GameState.goto("res://scenes/meta_screen.tscn")


func _on_scores() -> void:
	GameState.goto("res://scenes/leaderboard.tscn")


func _on_quit() -> void:
	get_tree().quit()
