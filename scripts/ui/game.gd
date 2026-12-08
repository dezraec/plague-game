## The game screen: a renderer over GameState.run.
##
## Layout (960x540 design canvas):
##   y   10-40   virus name / turn / seed (left)   cure % / phase (right)
##   y   56-70   cure bar
##   y   78-396  world map
##   y  400-418  world stats
##   y  420-440  headline ticker
##   y  444-532  event or evolution card with choices
##
## Nothing here mutates the simulation: it reads Run, calls Run.choose(index),
## then re-renders.
extends Control

const MAP_TOP := 78.0
const MAP_HEIGHT := 290.0

var map: MapView
var ticker: Ticker
var cure_bar: CureBar

var lbl_name: Label
var lbl_meta: Label
var lbl_cure: Label
var lbl_phase: Label
var lbl_stats: Label
var lbl_result: Label
var lbl_card: Label
var lbl_debug: Label
var mascot: VirusMascot

var choice_box: VBoxContainer
var card_panel: PanelContainer


func _ready() -> void:
	GameState.debug_panel = false
	if GameState.run == null:
		GameState.goto_menu()
		return
	_build()
	_refresh("")


# --- construction ------------------------------------------------------------

func _build() -> void:
	UIKit.make_background(self, Vector2(960, 540))

	lbl_name = UIKit.label("", 18, UIKit.TEXT)
	UIKit.place(lbl_name, 20, 8, 520, 24)
	add_child(lbl_name)

	lbl_meta = UIKit.label("", 12, UIKit.DIM)
	UIKit.place(lbl_meta, 20, 33, 520, 16)
	add_child(lbl_meta)

	lbl_cure = UIKit.label("", 20, UIKit.ACCENT)
	lbl_cure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UIKit.place(lbl_cure, 540, 8, 400, 24)
	add_child(lbl_cure)

	lbl_phase = UIKit.label("", 12, UIKit.DIM)
	lbl_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UIKit.place(lbl_phase, 540, 33, 400, 16)
	add_child(lbl_phase)

	cure_bar = CureBar.new()
	UIKit.place(cure_bar, 20, 56, 920, 14)
	add_child(cure_bar)

	map = MapView.new()
	UIKit.place(map, 0, MAP_TOP, 960, MAP_HEIGHT)
	add_child(map)
	map.set_run(GameState.run.world, GameState.run.balance, GameState.run.virus)
	map.region_clicked.connect(_on_region_clicked)

	# Small mascot sitting in the empty Pacific corner of the map, changing with
	# your evolution tier.
	mascot = VirusMascot.new()
	UIKit.place(mascot, 24, 292, 64, 64)
	add_child(mascot)

	lbl_stats = UIKit.label("", 12, UIKit.DIM)
	UIKit.place(lbl_stats, 20, 372, 920, 16)
	add_child(lbl_stats)

	ticker = Ticker.new()
	UIKit.place(ticker, 0, 392, 960, 18)
	add_child(ticker)

	card_panel = UIKit.panel()
	UIKit.place(card_panel, 16, 414, 928, 118)
	add_child(card_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card_panel.add_child(vbox)

	lbl_result = UIKit.label("", 11, UIKit.MUTED)
	vbox.add_child(lbl_result)

	lbl_card = UIKit.wrapped_label("", 14, UIKit.TEXT)
	lbl_card.custom_minimum_size = Vector2(0, 20)
	lbl_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(lbl_card)

	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 3)
	choice_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(choice_box)

	lbl_debug = UIKit.label("", 11, UIKit.ICE)
	UIKit.place(lbl_debug, 640, 84, 300, 150)
	lbl_debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_debug.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	lbl_debug.visible = false
	add_child(lbl_debug)


# --- rendering ---------------------------------------------------------------

func _refresh(result_text: String) -> void:
	var run: Run = GameState.run
	if run == null:
		return

	lbl_name.text = run.virus.virus_name.to_upper()
	lbl_meta.text = "Turn %d   ·   %s   ·   seed %d" % [
		run.turn, run.tier_name(), run.seed_value]

	lbl_cure.text = "CURE %d%%" % int(round(run.cure.progress))
	lbl_cure.add_theme_color_override("font_color", UIKit.phase_color(run.cure.phase_index))
	lbl_phase.text = "%s   ·   +%.2f/turn   ·   %d delays" % [
		run.cure.phase_name, run.cure.rate_this_turn, run.cure.delay_stacks]

	cure_bar.set_state(run.cure.progress, run.cure.phase_index, run.cure.phase_name)

	lbl_stats.text = "INFECTED %s      DEAD %s      REGIONS %d/%d      AWARENESS %d%%" % [
		Fmt.num(run.world.total_infected()),
		Fmt.num(run.world.total_dead()),
		run.world.infected_region_count(),
		run.world.order.size(),
		int(round(run.world.peak_awareness())),
	]

	mascot.set_tier(run.virus.tier)
	lbl_result.text = result_text
	lbl_result.visible = result_text != ""
	if run.headline != "":
		ticker.set_text(run.headline)
	map.set_run(run.world, run.balance, run.virus)

	_render_card(run)
	_update_debug(run)


func _render_card(run: Run) -> void:
	for c in choice_box.get_children():
		choice_box.remove_child(c)
		c.queue_free()

	var card := run.pending
	if card.is_empty():
		lbl_card.text = "..." if not run.ended else "The run is over."
		return

	var kind := str(card.get("kind", "event"))
	if kind == "upgrade":
		lbl_result.visible = false
		lbl_card.text = "EVOLUTION  --  " + str(card.get("text", ""))
		_render_upgrades(card.get("offers", []))
	else:
		lbl_card.text = str(card.get("text", ""))
		_render_choices(card.get("choices", []))


func _render_choices(choices: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choice_box.add_child(row)

	for i in range(choices.size()):
		var c: Dictionary = choices[i]
		var btn := UIKit.button("%d.  %s" % [i + 1, str(c.get("label", "?"))], 14)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(_on_choice.bind(i))
		row.add_child(btn)


func _render_upgrades(offers: Array) -> void:
	for i in range(offers.size()):
		var u: Dictionary = offers[i]
		var desc := str(u.get("desc", ""))
		if desc.length() > 74:
			desc = desc.substr(0, 72) + "..."
		var btn := UIKit.compact_button("%d.  %s   --   %s" % [
			i + 1, str(u.get("name", "?")), desc], 13)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 22)
		btn.pressed.connect(_on_choice.bind(i))
		choice_box.add_child(btn)


func _update_debug(run: Run) -> void:
	lbl_debug.visible = GameState.debug_panel
	if not GameState.debug_panel:
		return
	var v := run.virus
	var lines := [
		"SEED %d   turn %d   month %d" % [run.seed_value, run.turn, run.month + 1],
		"tier %s" % v.tier_name(run.balance),
		v.summary(),
		"peak %s   regions_ever %d" % [Fmt.num(run.peak_infected), run.regions_ever],
		"cure %.1f%%  rate %.2f  delays %d" % [
			run.cure.progress, run.cure.rate_this_turn, run.cure.delay_stacks],
		"new inf %s   cured +%.1f" % [
			Fmt.num(float(run.turn_report.get("new_infections", 0.0))),
			float(run.turn_report.get("cure_rate", 0.0))],
		"F1 close  ·  ESC menu",
	]
	lbl_debug.text = "\n".join(PackedStringArray(lines))


# --- input -------------------------------------------------------------------

func _on_choice(index: int) -> void:
	var run: Run = GameState.run
	if run == null:
		return
	Sfx.click()
	run.choose(index)
	if run.ended:
		Sfx.jingle_down()
		GameState.finish_run()
		GameState.goto("res://scenes/game_over.tscn")
		return
	_refresh(run.last_result)


func _on_region_clicked(_id: String) -> void:
	Sfx.blip(660.0, 0.03)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameState.goto_menu()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_F1:
			GameState.debug_panel = not GameState.debug_panel
			if GameState.run != null:
				_update_debug(GameState.run)
			return
		var slot := -1
		match key:
			KEY_1: slot = 0
			KEY_2: slot = 1
			KEY_3: slot = 2
			KEY_4: slot = 3
		if slot >= 0 and GameState.run != null:
			var card: Dictionary = GameState.run.pending
			if not card.is_empty():
				var n := 0
				if str(card.get("kind", "event")) == "upgrade":
					var offers: Array = card.get("offers", [])
					n = offers.size()
				else:
					var choices: Array = card.get("choices", [])
					n = choices.size()
				if slot < n:
					_on_choice(slot)
