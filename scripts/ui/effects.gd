## One overlay that draws every transient "juice" effect in the game screen:
## spark bursts, expanding rings, floating stat text, screen flashes and the
## shake offset. Everything is hand-drawn with primitives, so it needs no art
## and no particles scene.
##
## It is deliberately dumb: callers push effects in by screen position, it ages
## them and draws them. It never reads the simulation, so it stays on the UI
## side of the sim/UI line.
class_name Effects
extends Control

## Optional node to translate when shake() is called -- the game screen passes
## its own root so a big moment wobbles the whole frame.
var shake_target: Control = null

var enabled := true

var _parts: Array = []   ## { p, v, grav, life, max, color, size }
var _rings: Array = []   ## { p, radius, life, max, color, width }
var _texts: Array = []   ## { p, vy, life, max, text, color, size }

var _flash := 0.0
var _flash_color := Color(1, 1, 1)
var _shake := 0.0
var _shake_decay := 12.0
var _shake_active := false
var _was_active := false
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size.x <= 0.0:
		set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	set_process(true)


# --- emitters ----------------------------------------------------------------

func spark_burst(pos: Vector2, color: Color, count := 14, speed := 110.0,
		size := 2.4, gravity := 220.0) -> void:
	if not enabled:
		return
	for i in count:
		var a := randf() * TAU
		var s := speed * randf_range(0.35, 1.0)
		_parts.append({
			"p": pos,
			"v": Vector2(cos(a), sin(a)) * s,
			"grav": gravity,
			"life": randf_range(0.35, 0.8),
			"max": 0.8,
			"color": color,
			"size": size * randf_range(0.6, 1.4),
		})
	queue_redraw()


## A single expanding outline. Good for "a new region just lit up".
func ring(pos: Vector2, color: Color, radius := 64.0, width := 2.0, dur := 0.55) -> void:
	if not enabled:
		return
	_rings.append({
		"p": pos, "radius": radius, "life": dur, "max": dur,
		"color": color, "width": width,
	})
	queue_redraw()


## Floating label that drifts upward and fades. The main way stat changes are
## communicated -- one chip per effect key.
func float_text(pos: Vector2, text: String, color: Color, size := 13,
		life := 1.05, vy := -38.0) -> void:
	if not enabled:
		return
	_texts.append({
		"p": pos, "vy": vy, "life": life, "max": life,
		"text": text, "color": color, "size": size,
	})
	queue_redraw()


func flash(color: Color, strength := 0.3) -> void:
	if not enabled:
		return
	_flash_color = color
	_flash = maxf(_flash, strength)


func shake(strength := 5.0, decay := 12.0) -> void:
	if not enabled:
		return
	_shake = maxf(_shake, strength)
	_shake_decay = decay


## Celebratory confetti from a point, in the palette rather than one colour.
func confetti(pos: Vector2, count := 40, speed := 260.0) -> void:
	if not enabled:
		return
	var palette := [UIKit.ACCENT, UIKit.GOLD, UIKit.ICE, UIKit.WARM, UIKit.DANGER]
	for i in count:
		var a := randf() * TAU
		var s := speed * randf_range(0.4, 1.0)
		_parts.append({
			"p": pos,
			"v": Vector2(cos(a), sin(a)) * s,
			"grav": 480.0,
			"life": randf_range(0.8, 1.6),
			"max": 1.6,
			"color": palette[randi() % palette.size()],
			"size": randf_range(2.0, 3.6),
		})
	queue_redraw()


func clear_all() -> void:
	_parts.clear()
	_rings.clear()
	_texts.clear()
	_flash = 0.0
	_shake = 0.0
	if _shake_active and shake_target != null:
		shake_target.position = Vector2.ZERO
	_shake_active = false
	queue_redraw()


func is_busy() -> bool:
	return not (_parts.is_empty() and _rings.is_empty() and _texts.is_empty())


# --- ageing ------------------------------------------------------------------

func _process(delta: float) -> void:
	var was_busy := _was_active

	if not _parts.is_empty():
		var keep: Array = []
		for p in _parts:
			p["life"] = float(p["life"]) - delta
			if float(p["life"]) <= 0.0:
				continue
			var v: Vector2 = p["v"]
			v.y += float(p["grav"]) * delta
			v *= 1.0 - 1.8 * delta
			p["v"] = v
			p["p"] = Vector2(p["p"]) + v * delta
			keep.append(p)
		_parts = keep

	if not _rings.is_empty():
		var keep_rings: Array = []
		for r in _rings:
			r["life"] = float(r["life"]) - delta
			if float(r["life"]) > 0.0:
				keep_rings.append(r)
		_rings = keep_rings

	if not _texts.is_empty():
		var keep_texts: Array = []
		for t in _texts:
			t["life"] = float(t["life"]) - delta
			if float(t["life"]) <= 0.0:
				continue
			t["p"] = Vector2(t["p"]) + Vector2(0.0, float(t["vy"]) * delta)
			keep_texts.append(t)
		_texts = keep_texts

	_flash = maxf(0.0, _flash - delta * 2.4)

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * _shake_decay)
		if shake_target != null:
			shake_target.position = Vector2(
				randf_range(-_shake, _shake), randf_range(-_shake, _shake))
			_shake_active = true
	elif _shake_active:
		if shake_target != null:
			shake_target.position = Vector2.ZERO
		_shake_active = false

	# Draw while anything is alive, plus one extra frame afterwards so the last
	# effect is actually cleared instead of being frozen on the canvas.
	_was_active = is_busy() or _flash > 0.0 or _shake > 0.0
	if _was_active or was_busy:
		queue_redraw()


# --- drawing -----------------------------------------------------------------

func _draw() -> void:
	if _flash > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(_flash_color, _flash))

	for r in _rings:
		var k: float = 1.0 - clampf(float(r["life"]) / float(r["max"]), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - k, 2.0)
		var p: Vector2 = r["p"]
		var rad: float = float(r["radius"]) * eased
		if rad <= 0.5:
			continue
		var col: Color = r["color"]
		draw_arc(p, rad, 0.0, TAU, 48, Color(col, (1.0 - k) * 0.9),
			maxf(0.6, float(r["width"]) * (1.0 - k * 0.5)), true)

	for p in _parts:
		var k: float = clampf(float(p["life"]) / float(p["max"]), 0.0, 1.0)
		var col: Color = p["color"]
		draw_circle(p["p"], float(p["size"]) * (0.4 + 0.6 * k), Color(col, k))

	for t in _texts:
		var k: float = 1.0 - clampf(float(t["life"]) / float(t["max"]), 0.0, 1.0)
		var col: Color = t["color"]
		col.a = clampf(1.0 - k * k * 1.5, 0.0, 1.0)
		var fsize: int = int(t["size"])
		var text := str(t["text"])
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var pos: Vector2 = t["p"] - Vector2(w * 0.5, 0.0)
		draw_string(_font, pos + Vector2(1.0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, fsize, Color(0.0, 0.0, 0.0, col.a * 0.65))
		draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
