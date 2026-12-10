## Tiny tween helpers shared by every screen. Cosmetic only -- nothing here
## reads or writes game state, so the pure simulation is untouched.
##
## A note on scaling: a Control scales around its pivot_offset, so anything we
## pop or punch has its pivot centred first. Containers set a child's position
## and size but never its scale or modulate, which is why those two properties
## are the safe ones to animate inside a layout.
class_name Motion
extends RefCounted


static func center_pivot(c: Control) -> void:
	var s := c.size
	if s.x <= 0.0 or s.y <= 0.0:
		s = c.get_combined_minimum_size()
	c.pivot_offset = s * 0.5


## Scale up from slightly-too-small with a little overshoot. Reads as "this
## thing just arrived and wants you to look at it".
static func pop_in(c: Control, from_scale := 0.92, dur := 0.24, delay := 0.0) -> Tween:
	if c == null or not c.is_inside_tree():
		return null
	center_pivot(c)
	c.scale = Vector2(from_scale, from_scale)
	var tw := c.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(c, "scale", Vector2.ONE, dur) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


## Quick squash-and-release, for "yes, that one".
static func punch(c: Control, amount := 0.06, dur := 0.18) -> void:
	if c == null or not c.is_inside_tree():
		return
	center_pivot(c)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 + amount), dur * 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, dur * 0.65) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fade a node in from transparent, optionally leaving it there.
static func fade_in(c: CanvasItem, dur := 0.2, delay := 0.0) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.modulate.a = 0.0
	var tw := c.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(c, "modulate:a", 1.0, dur)


## Fade children in one after another. Alpha only: inside a container the
## position is owned by the layout, so moving things would fight it.
static func stagger_fade(parent: Node, step := 0.045, dur := 0.18, from_alpha := 0.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var i := 0
	for child in parent.get_children():
		if not (child is CanvasItem):
			continue
		var ci: CanvasItem = child
		ci.modulate.a = from_alpha
		var tw := ci.create_tween()
		if i > 0:
			tw.tween_interval(float(i) * step)
		tw.tween_property(ci, "modulate:a", 1.0, dur)
		i += 1


## Count a label's number up from `from` to `to`. Used for the legacy score.
static func count_up(label: Label, from: float, to: float, dur := 0.9,
		fmt: Callable = Callable()) -> Tween:
	if label == null or not label.is_inside_tree():
		return null
	var tw := label.create_tween()
	tw.tween_method(
		func(v: float) -> void:
			label.text = str(fmt.call(v)) if fmt.is_valid() else str(int(round(v))),
		from, to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw
