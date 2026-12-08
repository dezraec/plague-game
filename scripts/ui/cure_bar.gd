## The global cure bar. Drawn rather than a ProgressBar so it can carry the
## phase ticks, a leading-edge glow and a per-phase colour.
class_name CureBar
extends Control

var progress := 0.0
var phase_index := 0
var phase_name := "Detection"

var _bg: StyleBoxFlat
var _fill: StyleBoxFlat
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = UIKit.box(Color("0d1420"), UIKit.BORDER, 7, 0, 0)
	_fill = UIKit.box(UIKit.ACCENT, UIKit.ACCENT, 7, 0, 0)
	set_process(true)


func set_state(value: float, index: int, name: String) -> void:
	progress = clampf(value, 0.0, 100.0)
	phase_index = index
	phase_name = name
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var h := size.y
	if h <= 1.0:
		return
	draw_style_box(_bg, Rect2(0.0, 0.0, size.x, h))

	var col := UIKit.phase_color(phase_index)
	var w := size.x * (progress / 100.0)
	if w > 1.0:
		var drawn := maxf(w, 12.0)
		_fill.bg_color = col
		_fill.border_color = col
		draw_style_box(_fill, Rect2(0.0, 0.0, drawn, h))
		# top sheen
		draw_rect(Rect2(3.0, 2.0, maxf(drawn - 6.0, 0.0), h * 0.34),
			Color(1, 1, 1, 0.10))
		# pulsing leading edge
		var pulse := 0.45 + 0.25 * sin(_t * 4.0)
		draw_circle(Vector2(w, h * 0.5), h * 0.75, Color(col, 0.10 * pulse))

	# phase thresholds
	var thresholds := [25.0, 50.0, 75.0]
	for t in thresholds:
		var x := size.x * float(t) / 100.0
		draw_line(Vector2(x, 2.0), Vector2(x, h - 2.0), Color(1, 1, 1, 0.22), 1.0)
