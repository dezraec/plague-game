## Scrolling news headline. One Label inside a clipping Control, pushed left
## every frame and wrapped round. Set a new line each turn with set_text().
class_name Ticker
extends Control

var _label: Label
var _speed := 46.0
var _gap := "        ·        "


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UIKit.label("", 13, UIKit.GOLD)
	_label.position = Vector2(0, 1)
	add_child(_label)

	# hairline above the ticker, so it reads as a separate strip
	var line := UIKit.color_rect(Color(1, 1, 1, 0.05))
	line.position = Vector2(0, 0)
	line.size = Vector2(size.x, 1)
	add_child(line)
	set_process(true)


func set_text(text: String) -> void:
	if _label == null:
		return
	_label.text = "  " + text + _gap
	_label.position = Vector2(maxf(size.x, 1.0), 1.0)
	# A new headline brightens then settles, so the ticker reads as "news just
	# landed" rather than a permanent strip of text.
	_label.modulate = Color(1.55, 1.55, 1.45, 1.0)
	var tw := _label.create_tween()
	tw.tween_property(_label, "modulate", Color(1, 1, 1, 1), 0.7)


func set_color(c: Color) -> void:
	if _label != null:
		_label.add_theme_color_override("font_color", c)


func _process(delta: float) -> void:
	if _label == null or _label.text == "":
		return
	_label.position.x -= _speed * delta
	var w := _label.get_minimum_size().x
	if w > 0.0 and _label.position.x + w < 0.0:
		_label.position.x = maxf(size.x, 1.0)
