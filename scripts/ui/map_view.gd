## The world map, drawn with primitives so it needs no art assets.
##
## Visual approach: an ocean gradient, soft "landmass" halos behind the region
## nodes, curved connection arcs, and a glowing disc per region whose colour and
## glow track the local infection. Region data is in a 480x150 design space and
## is scaled up to whatever size the control is given, so the map can be
## re-laid-out (or replaced with real art) without touching data/regions.json.
class_name MapView
extends Control

signal region_clicked(id: String)

var world: World
var balance: Dictionary = {}
var virus: Virus
var selected_id := ""
var hover_id := ""

var _t := 0.0
var _tip: StyleBoxFlat
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(960, 324)
	_tip = UIKit.box(Color(0.05, 0.07, 0.10, 0.96), UIKit.BORDER_HI, 8, 10, 8)
	_font = ThemeDB.fallback_font
	set_process(true)


func set_run(w: World, b: Dictionary, v: Virus) -> void:
	world = w
	balance = b
	virus = v
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


# --- coordinate helpers ------------------------------------------------------

## Fit the 480x150 design space into the control, preserving aspect ratio, so
## the map can be any size without the regions clipping.
func _design_size() -> Vector2:
	if world == null:
		return Vector2(480, 150)
	return world.map_size


func _scale() -> float:
	var design := _design_size()
	if design.x <= 0.0 or design.y <= 0.0:
		return 1.0
	return minf(size.x / design.x, size.y / design.y)


func _to_screen(p: Vector2) -> Vector2:
	var s := _scale()
	return p * s + (size - _design_size() * s) * 0.5


func _radius(scr: float) -> float:
	return scr * _scale() * 0.95


## Where a region's disc sits, in this control's local coordinates. The game
## screen adds the map's own position to turn this into screen space for the
## effects overlay. Returns (-1, -1) if the region doesn't exist.
func region_screen_pos(id: String) -> Vector2:
	if world == null or not world.has_region(id):
		return Vector2(-1.0, -1.0)
	return _to_screen(world.regions[id].map_pos)


# --- drawing -----------------------------------------------------------------

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	UIKit.draw_vertical_gradient(self, full, UIKit.OCEAN, UIKit.OCEAN_DEEP, 24)

	# faint graticule
	for i in range(1, 5):
		var y := size.y * float(i) / 5.0
		draw_line(Vector2(0.0, y), Vector2(size.x, y), Color(1, 1, 1, 0.022), 1.0)
	for i in range(1, 8):
		var x := size.x * float(i) / 8.0
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), Color(1, 1, 1, 0.022), 1.0)

	if world == null:
		return

	# 1. landmass halo: overlapping translucent discs read as continents.
	for id in world.order:
		var r: Region = world.regions[id]
		var p := _to_screen(r.map_pos)
		var rad := _radius(r.radius())
		draw_circle(p, rad * 2.9, Color(0.16, 0.24, 0.35, 0.055))
		draw_circle(p, rad * 1.9, Color(0.18, 0.27, 0.39, 0.06))

	# 2. connections, drawn as gentle arcs so the graph looks like routes.
	for id in world.order:
		var a: Region = world.regions[id]
		for c in a.conns:
			if typeof(c) != TYPE_DICTIONARY:
				continue
			var b: Region = world.regions.get(str(c.get("to", "")), null)
			if b == null or id > b.id:
				continue
			var hot := a.is_hit() and b.is_hit()
			var col: Color = Color(0.36, 0.86, 0.56, 0.22) if hot else Color(1, 1, 1, 0.055)
			_draw_arc_link(_to_screen(a.map_pos), _to_screen(b.map_pos), col,
				1.6 if hot else 1.0)

	# 3. region discs.
	for id in world.order:
		var r: Region = world.regions[id]
		var p := _to_screen(r.map_pos)
		var rad := _radius(r.radius())
		var frac := r.infected_frac()
		var col := UIKit.region_color(frac, r.dead_frac())

		if r.is_hit():
			var pulse := 0.5 + 0.5 * sin(_t * 2.2 + float(r.map_pos.x) * 0.02)
			draw_circle(p, rad * (1.9 + 0.12 * pulse), Color(col, 0.07))
			draw_circle(p, rad * 1.35, Color(col, 0.16))

		draw_circle(p, rad, col)
		draw_circle(p + Vector2(-rad * 0.25, -rad * 0.3), rad * 0.55,
			Color(1, 1, 1, 0.06))
		draw_arc(p, rad, 0.0, TAU, 28, Color(0.0, 0.0, 0.0, 0.35), 1.2)

		if r.dead_frac() > 0.001:
			draw_circle(p + Vector2(rad * 0.62, rad * 0.62), rad * 0.22,
				Color(0.42, 0.13, 0.28, 0.9))

		# A couple of orbiting specks so a badly infected region looks alive
		# rather than merely coloured.
		if frac > 0.02:
			var specks := 1 if frac < 0.5 else 3
			for s in specks:
				var a := _t * (0.9 + 0.35 * float(s)) + float(s) * 2.1 \
					+ float(r.map_pos.x) * 0.03
				var orbit := rad * (1.25 + 0.18 * sin(_t * 1.7 + float(s)))
				draw_circle(p + Vector2(cos(a), sin(a)) * orbit,
					maxf(1.1, 1.5 * _scale()), Color(col.lightened(0.35), 0.55))

	# 4. weather markers.
	for id in world.order:
		var r: Region = world.regions[id]
		var p := _to_screen(r.map_pos)
		var rad := _radius(r.radius())
		_draw_weather(p + Vector2(rad * 0.82, -rad * 0.82),
			WeatherSystem.icon_for(r, balance), maxf(2.0, 3.0 * _scale()))

	# 5. labels.
	for id: String in world.order:
		var r: Region = world.regions[id]
		var p := _to_screen(r.map_pos)
		var rad := _radius(r.radius())
		var is_focus: bool = id == hover_id or id == selected_id
		var lcol: Color = UIKit.TEXT if is_focus else Color(0.72, 0.79, 0.89, 0.62 if r.is_hit() else 0.4)
		var fsize: int = 12 if is_focus else 10
		var tw := _font.get_string_size(r.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var tp := p + Vector2(-tw * 0.5, rad + 15.0)
		draw_string(_font, tp + Vector2(1, 1), r.display_name, HORIZONTAL_ALIGNMENT_LEFT,
			-1, fsize, Color(0, 0, 0, 0.55))
		draw_string(_font, tp, r.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, lcol)

	# 6. selection ring on top.
	var focus: String = selected_id if selected_id != "" else hover_id
	if focus != "":
		var r: Region = world.regions.get(focus, null)
		if r != null:
			var p := _to_screen(r.map_pos)
			var rad := _radius(r.radius())
			draw_arc(p, rad + 5.0, 0.0, TAU, 40,
				UIKit.GOLD if focus == selected_id else Color(1, 1, 1, 0.55), 1.5)

	if focus != "":
		var r2: Region = world.regions.get(focus, null)
		if r2 != null:
			_draw_tooltip(r2)


func _draw_arc_link(a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var mid := (a + b) * 0.5
	var dir := b - a
	var perp := Vector2(-dir.y, dir.x).normalized()
	var bow := perp * dir.length() * 0.10
	var pts := PackedVector2Array()
	for i in range(13):
		var t := float(i) / 12.0
		pts.append(a.lerp(b, t) + bow * (4.0 * t * (1.0 - t)))
	draw_polyline(pts, col, width, true)


func _draw_weather(p: Vector2, icon: String, s: float) -> void:
	match icon:
		"heat":
			draw_circle(p, s * 0.7, Color("ffb454"))
			for i in range(5):
				var a := TAU * float(i) / 5.0
				draw_line(p + Vector2(cos(a), sin(a)) * s * 0.95,
					p + Vector2(cos(a), sin(a)) * s * 1.5, Color("ffb454"), 1.0)
		"cold":
			for i in range(3):
				var a := PI * float(i) / 3.0
				var d := Vector2(cos(a), sin(a)) * s
				draw_line(p - d, p + d, Color("bfe6ff"), 1.0)
		"rain":
			for i in range(3):
				var x := p.x + (float(i) - 1.0) * s * 0.6
				draw_line(Vector2(x, p.y - s * 0.7), Vector2(x - s * 0.3, p.y + s * 0.7),
					Color("7dd3fc"), 1.2)
		"storm":
			var bolt := PackedVector2Array([
				p + Vector2(-s * 0.5, -s * 0.8), p + Vector2(s * 0.15, -s * 0.1),
				p + Vector2(-s * 0.15, -s * 0.1), p + Vector2(s * 0.4, s * 0.9),
			])
			draw_polyline(bolt, UIKit.GOLD, 1.3, true)
		"drought":
			draw_line(p + Vector2(-s * 0.8, 0.0), p + Vector2(s * 0.8, 0.0),
				Color("c99a63"), 1.0)
			draw_line(p + Vector2(-s * 0.8, s * 0.6), p + Vector2(s * 0.2, s * 0.6),
				Color("c99a63"), 1.0)
		_:
			draw_circle(p, s * 0.32, Color(1, 1, 1, 0.22))


func _draw_tooltip(r: Region) -> void:
	var weather_label := WeatherSystem.label_for(r, balance)
	var lines := [
		r.display_name,
		"population  %s      wealth  %d%%" % [
			Fmt.num(r.population), int(round(r.wealth * 100.0))],
		"infected    %s  (%s)" % [Fmt.num(r.infected), Fmt.pct(r.infected_frac())],
		"dead        %s      awareness %d%%" % [Fmt.num(r.dead), int(round(r.awareness))],
		"%s - %s, %s humidity" % [weather_label, Fmt.temp(r.temperature), Fmt.pct(r.humidity)],
	]
	var w := 268.0
	var h := 16.0 + 16.0 * float(lines.size())
	var anchor := _to_screen(r.map_pos)
	var pos := anchor + Vector2(_radius(r.radius()) + 12.0, -h * 0.5)
	pos.x = clampf(pos.x, 6.0, size.x - w - 6.0)
	pos.y = clampf(pos.y, 6.0, size.y - h - 6.0)

	draw_style_box(_tip, Rect2(pos, Vector2(w, h)))
	for i in range(lines.size()):
		var fsize: int = 13 if i == 0 else 11
		var col: Color = UIKit.GOLD if i == 0 else UIKit.DIM
		draw_string(_font, pos + Vector2(10.0, 18.0 + 16.0 * float(i)),
			str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


# --- input -------------------------------------------------------------------

func _region_at(p: Vector2) -> String:
	if world == null:
		return ""
	var best := ""
	var best_d := 1.0e9
	for id in world.order:
		var r: Region = world.regions[id]
		var d := _to_screen(r.map_pos).distance_to(p)
		if d <= _radius(r.radius()) + 10.0 and d < best_d:
			best_d = d
			best = id
	return best


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id := _region_at(event.position)
		if id != hover_id:
			hover_id = id
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var id := _region_at(mb.position)
			if id != "":
				selected_id = id
				region_clicked.emit(id)
				queue_redraw()
