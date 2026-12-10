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
## then re-renders. All the juice -- spark bursts, floating stat chips, toasts,
## screen shake -- reads the small outcome report Run.choose() returns and never
## feeds anything back into the simulation.
extends Control

const MAP_TOP := 78.0
const MAP_HEIGHT := 290.0
const CHIP_Y := 360.0
const CARD_CENTRE := Vector2(480.0, 452.0)

var map: MapView
var ticker: Ticker
var cure_bar: CureBar
var fx: Effects

var lbl_name: Label
var lbl_meta: Label
var lbl_cure: Label
var lbl_phase: Label
var lbl_stats: Label
var lbl_result: Label
var lbl_card: Label
var lbl_debug: Label
var mascot: VirusMascot

var toast_tier: Label
var toast_milestone: Label
var toast_phase: Label
var _toast_tweens: Dictionary = {}

var choice_box: VBoxContainer
var card_panel: PanelContainer

# Animated stat counters, so the numbers count up instead of teleporting.
var _disp_inf := 0.0
var _disp_dead := 0.0
var _stat_tween: Tween
var _last_phase := -1
var _first_refresh := true


func _ready() -> void:
	GameState.debug_panel = false
	if GameState.run == null:
		GameState.goto_menu()
		return
	_build()
	_refresh("")
	_first_refresh = false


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

	# Celebration text, stacked over the top of the map. Hidden until needed.
	toast_tier = _toast_label(22, UIKit.ACCENT, 88)
	toast_milestone = _toast_label(15, UIKit.GOLD, 118)
	toast_phase = _toast_label(13, UIKit.ICE, 142)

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

	# Last child, so every spark and flash draws over the whole screen.
	fx = Effects.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.shake_target = self
	add_child(fx)


func _toast_label(font_size: int, color: Color, y: float) -> Label:
	var l := UIKit.title("", font_size, color)
	UIKit.place(l, 0, y, 960, font_size + 8)
	l.modulate.a = 0.0
	add_child(l)
	return l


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

	_animate_stats(run, _first_refresh)

	mascot.set_tier(run.virus.tier)
	lbl_result.text = result_text
	lbl_result.visible = result_text != ""
	if result_text != "":
		Motion.fade_in(lbl_result, 0.22)
	if run.headline != "":
		ticker.set_text(run.headline)
	map.set_run(run.world, run.balance, run.virus)

	if _last_phase < 0:
		_last_phase = run.cure.phase_index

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
	Motion.pop_in(card_panel, 0.965, 0.2)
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

	Motion.stagger_fade(row, 0.05)


func _render_upgrades(offers: Array) -> void:
	for i in range(offers.size()):
		var u: Dictionary = offers[i]
		var desc := str(u.get("desc", ""))
		# The row is ~880px wide, which holds roughly 140 characters at this font
		# size. Only trim a blurb if it would genuinely overflow.
		if desc.length() > 105:
			desc = desc.substr(0, 102).strip_edges() + "..."
		var btn := UIKit.compact_button("%d.  %s   --   %s" % [
			i + 1, str(u.get("name", "?")), desc], 13)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 22)
		btn.pressed.connect(_on_choice.bind(i))
		choice_box.add_child(btn)

	Motion.stagger_fade(choice_box, 0.05)


# --- stats counter ------------------------------------------------------------

func _animate_stats(run: Run, instant := false) -> void:
	var target_inf := run.world.total_infected()
	var target_dead := run.world.total_dead()

	if instant:
		_disp_inf = target_inf
		_disp_dead = target_dead
		_set_stats_text(run)
		return

	if _stat_tween != null and _stat_tween.is_valid():
		_stat_tween.kill()
	var from_inf := _disp_inf
	var from_dead := _disp_dead
	_stat_tween = create_tween()
	_stat_tween.tween_method(
		Callable(self, "_tween_stats").bind(from_inf, target_inf, from_dead, target_dead),
		0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _tween_stats(t: float, from_inf: float, to_inf: float,
		from_dead: float, to_dead: float) -> void:
	_disp_inf = lerpf(from_inf, to_inf, t)
	_disp_dead = lerpf(from_dead, to_dead, t)
	_set_stats_text(GameState.run)


func _set_stats_text(run: Run) -> void:
	if run == null:
		return
	lbl_stats.text = "INFECTED %s      DEAD %s      REGIONS %d/%d      AWARENESS %d%%" % [
		Fmt.num(_disp_inf),
		Fmt.num(_disp_dead),
		run.world.infected_region_count(),
		run.world.order.size(),
		int(round(run.world.peak_awareness())),
	]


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
	if run == null or run.pending.is_empty():
		return

	var outcome := run.choose(index)

	if run.ended:
		Sfx.jingle_down()
		GameState.finish_run()
		GameState.goto("res://scenes/game_over.tscn")
		return

	_refresh(run.last_result)
	_react(run, outcome)


func _on_region_clicked(id: String) -> void:
	Sfx.blip(660.0, 0.035, "sine")
	var p := _region_screen_pos(id)
	if p.x >= 0.0:
		fx.ring(p, UIKit.GOLD, 40.0, 1.6, 0.4)


# --- the juice ---------------------------------------------------------------

## Turn Run.choose()'s report into things the player can see and hear.
func _react(run: Run, outcome: Dictionary) -> void:
	var effects: Dictionary = outcome.get("effects", {})

	# 1. One floating chip per stat the choice moved.
	var chips := _chips(effects)
	if not chips.is_empty():
		_pop_chips(chips)
		Sfx.pop()

	# 2. Gamble outcomes get their own reaction.
	match str(outcome.get("gambled", "")):
		"success":
			fx.spark_burst(CARD_CENTRE, UIKit.GOLD, 30, 200.0)
			fx.float_text(CARD_CENTRE + Vector2(0, -26), "IT WORKED", UIKit.GOLD, 15, 1.2)
			Sfx.fanfare()
		"fail":
			fx.flash(UIKit.DANGER, 0.16)
			fx.shake(3.5, 16.0)
			fx.float_text(CARD_CENTRE + Vector2(0, -26), "IT DID NOT WORK", UIKit.DANGER, 15, 1.2)
			Sfx.thud()

	# 3. The cure bar always reacts to a delay, up or down.
	if effects.has("cure_delay"):
		var cd := float(effects["cure_delay"])
		cure_bar.flash(UIKit.ACCENT if cd > 0.0 else UIKit.DANGER)
	elif float(outcome.get("cure_delta", 0.0)) >= 2.0:
		cure_bar.flash(UIKit.DANGER)

	# 4. New regions: ring + sparks on the map, so spread is felt, not read.
	var seeded: Array = outcome.get("seeded", [])
	if not seeded.is_empty():
		Sfx.whoosh()
		for id in seeded:
			var p := _region_screen_pos(str(id))
			if p.x < 0.0:
				continue
			fx.ring(p, UIKit.ACCENT, 74.0, 2.4, 0.6)
			fx.spark_burst(p, UIKit.ACCENT, 12, 95.0, 2.2)
			fx.float_text(p + Vector2(0, -18), _region_name(str(id)).to_upper(),
				UIKit.ACCENT, 12, 1.15)

	# 5. Cure phase changes are bad news and should feel like it.
	var phase := run.cure.phase_index
	if _last_phase >= 0 and phase > _last_phase:
		var col := UIKit.phase_color(phase)
		_toast(toast_phase, "CURE PHASE  ·  %s" % run.cure.phase_name.to_upper(), col)
		fx.flash(col, 0.18)
		fx.shake(4.0, 14.0)
		Sfx.alarm()
	_last_phase = phase

	# 6. Tier-ups are the game's biggest moments.
	if bool(outcome.get("tier_up", false)):
		_toast(toast_tier, "EVOLVED  ·  %s" % run.tier_name().to_upper(), UIKit.ACCENT)
		var mp := mascot.position + mascot.size * 0.5
		fx.confetti(mp, 36, 210.0)
		fx.ring(mp, UIKit.ACCENT, 96.0, 3.0, 0.7)
		fx.flash(UIKit.ACCENT, 0.12)
		fx.shake(6.0, 12.0)
		Motion.punch(mascot, 0.24, 0.5)
		Sfx.tier_up()

	# 7. Milestones, collected into one toast so they can't overwrite each other.
	var ms: Array = outcome.get("milestones", [])
	if not ms.is_empty():
		var parts: Array = []
		for id in ms:
			var info := _milestone_info(run, str(id))
			parts.append("%s  +%d" % [str(info[0]), int(info[1])])
		_toast(toast_milestone, "MILESTONE  ·  " + "   ·   ".join(parts), UIKit.GOLD)
		fx.confetti(Vector2(480.0, 120.0), 30, 190.0)
		fx.ring(Vector2(480.0, 120.0), UIKit.GOLD, 120.0, 2.0, 0.8)
		Sfx.coin()


func _chips(effects: Dictionary) -> Array:
	var out: Array = []
	for k in effects.keys():
		var chip := _chip_for(str(k), float(effects[k]))
		if not chip.is_empty():
			out.append(chip)
	return out


func _chip_for(key: String, v: float) -> Array:
	var sign_txt := "+" if v >= 0.0 else ""
	match key:
		"infectivity":
			return ["INFECT " + sign_txt + String.num(v, 2), UIKit.ACCENT]
		"severity":
			return ["SEVERITY " + sign_txt + String.num(v, 2), UIKit.DANGER]
		"stealth":
			return ["STEALTH " + sign_txt + String.num(v, 2), UIKit.ICE]
		"heat_tol":
			return ["HEAT " + sign_txt + String.num(v, 2), UIKit.WARM]
		"cold_tol":
			return ["COLD " + sign_txt + String.num(v, 2), UIKit.ICE]
		"humidity_tol":
			return ["HUMID " + sign_txt + String.num(v, 2), UIKit.ICE]
		"humidity_pref":
			return ["HUMID PREF " + sign_txt + String.num(v, 2), UIKit.ICE]
		"cure_delay":
			if v > 0.0:
				return ["CURE DELAY", UIKit.ACCENT]
			return ["CURE SURGE", UIKit.DANGER]
		"awareness":
			if v > 0.0:
				return ["AWARENESS +" + String.num(v, 0), UIKit.DANGER]
			return ["AWARENESS " + String.num(v, 0), UIKit.ACCENT]
		"infect_random":
			return ["NEW OUTBREAK", UIKit.ACCENT]
		"infect_origin":
			return ["HOMELAND SURGE", UIKit.ACCENT]
		"kill_random":
			return ["DEATHS", UIKit.DANGER]
	return []


func _pop_chips(chips: Array) -> void:
	var n := chips.size()
	var span := 150.0
	var left := 480.0 - span * float(n - 1) * 0.5
	for i in range(n):
		var c: Array = chips[i]
		var p := Vector2(left + span * float(i), CHIP_Y)
		fx.float_text(p, str(c[0]), c[1], 12, 1.15, -46.0)


func _toast(label: Label, text: String, color: Color) -> void:
	if label == null:
		return
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.pivot_offset = label.size * 0.5

	var old = _toast_tweens.get(label, null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()

	label.modulate.a = 0.0
	label.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(label, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.5)
	tw.tween_property(label, "modulate:a", 0.0, 0.45)
	_toast_tweens[label] = tw


func _region_screen_pos(id: String) -> Vector2:
	var run: Run = GameState.run
	if run == null or not run.world.has_region(id):
		return Vector2(-1.0, -1.0)
	return map.position + map.region_screen_pos(id)


func _region_name(id: String) -> String:
	var run: Run = GameState.run
	if run == null:
		return id
	var r := run.world.region(id)
	return r.display_name if r != null else id


func _milestone_info(run: Run, id: String) -> Array:
	for m in run.balance.get("milestones", []):
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == id:
			return [str(m.get("name", id)), int(m.get("points", 0))]
	return [id, 0]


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
