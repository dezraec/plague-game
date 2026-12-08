## The virus mascot, drawn with primitives so it needs no art. It bobs, blinks,
## and its mouth gets progressively less innocent as the evolution tier rises.
## Used on the menu and (small) in the corner of the map.
class_name VirusMascot
extends Control

var tier := 0
var t := 0.0
var tint := Color(0, 0, 0, 0)  ## optional override; alpha 0 = use tier colour


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func set_tier(value: int) -> void:
	tier = clampi(value, 0, 3)
	queue_redraw()


func set_tint(color: Color) -> void:
	tint = color
	queue_redraw()


func _draw() -> void:
	var unit := minf(size.x, size.y)
	if unit <= 1.0:
		return
	var r := unit * 0.34
	var c := size * 0.5
	c.y += sin(t * 1.6) * r * 0.055

	var body := tint
	if body.a <= 0.0:
		match tier:
			0: body = UIKit.ACCENT
			1: body = Color("6ee89a")
			2: body = Color("8ce8b0")
			_: body = Color("9ff5d0")
	var spike := body.darkened(0.32)
	var ink := Color(0.04, 0.07, 0.09)

	# soft halo
	for i in range(3):
		draw_circle(c, r * (1.55 - 0.16 * float(i)), Color(body, 0.05))

	# spikes: more of them, and longer, at higher tiers
	var spikes := 9 + tier * 3
	for i in range(spikes):
		var a := TAU * float(i) / float(spikes) + t * 0.35
		var wobble := 1.0 + 0.04 * sin(t * 3.0 + float(i) * 1.7)
		var inner := c + Vector2(cos(a), sin(a)) * (r * 0.9)
		var outer := c + Vector2(cos(a), sin(a)) * (r * 1.2 * wobble)
		draw_line(inner, outer, spike, unit * 0.02)
		draw_circle(outer, unit * 0.016, body)

	# body + highlight
	draw_circle(c, r, body)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.32), r * 0.4, Color(1, 1, 1, 0.13))

	# eyes (blink every few seconds)
	var blink := fmod(t, 3.7) > 3.52
	var eye_dx := r * 0.33
	var eye_y := c.y - r * 0.1
	var er := r * 0.17
	for idx in range(2):
		var s := -1.0 if idx == 0 else 1.0
		var ep := Vector2(c.x + eye_dx * s, eye_y)
		if blink:
			draw_line(ep - Vector2(er, 0.0), ep + Vector2(er, 0.0), ink, unit * 0.022)
		else:
			draw_circle(ep, er, Color(0.97, 0.99, 1.0))
			draw_circle(ep + Vector2(0.0, er * 0.18), er * 0.52, ink)

	# mouth: innocent -> smug -> grinning
	var mouth_y := c.y + r * 0.36
	match tier:
		0:
			draw_arc(Vector2(c.x, mouth_y - r * 0.08), r * 0.25, 0.4, PI - 0.4, 16, ink, unit * 0.02)
		1:
			draw_line(Vector2(c.x - r * 0.2, mouth_y), Vector2(c.x + r * 0.24, mouth_y - r * 0.06), ink, unit * 0.02)
		_:
			draw_circle(Vector2(c.x, mouth_y + r * 0.02), r * 0.19, ink)
			draw_circle(Vector2(c.x, mouth_y + r * 0.09), r * 0.09, Color("c2456b"))
