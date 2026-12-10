## Shared look-and-feel: palette, type scale, and widget factories.
## Everything is drawn or styled from these constants, so re-skinning the whole
## game means editing this one file.
##
## Layout note: the game renders at 960x540 with the "canvas_items" stretch mode,
## so coordinates here are real design units and text stays sharp at any window
## size. (If you later want hard pixel-art scaling, switch the project back to
## "viewport" stretch and drop the type scale by half.)
class_name UIKit
extends RefCounted

# --- palette -----------------------------------------------------------------
const BG := Color("0b0f16")
const BG_EDGE := Color("131c28")
const PANEL := Color("16202e")
const PANEL_HI := Color("1e2b3d")
const BORDER := Color("2c3d55")
const BORDER_HI := Color("3d5474")

const TEXT := Color("e9f0f9")
const DIM := Color("93a7c1")
const MUTED := Color("63778f")

const ACCENT := Color("4ade80")
const ACCENT_DARK := Color("1f7a4d")
const ACCENT_SOFT := Color("2a5a41")
const DANGER := Color("ff6b6b")
const WARM := Color("ffa94d")
const GOLD := Color("ffd166")
const ICE := Color("7dd3fc")

const OCEAN := Color("0d1b2a")
const OCEAN_DEEP := Color("060d16")
const LAND := Color("22334a")

# --- type scale --------------------------------------------------------------
const T_H1 := 44
const T_H2 := 28
const T_H3 := 18
const T_BODY := 14
const T_SMALL := 12
const T_TINY := 11


static func label(text: String, font_size := T_BODY, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrapped_label(text: String, font_size := T_BODY, color := TEXT) -> Label:
	var l := label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func title(text: String, font_size := T_H1, color := TEXT) -> Label:
	var l := label(text, font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, font_size := T_BODY) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", ACCENT)
	b.add_theme_color_override("font_pressed_color", ACCENT)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_stylebox_override("normal", box(PANEL_HI, BORDER, 6, 10, 6))
	b.add_theme_stylebox_override("hover", box(Color("26374d"), ACCENT_DARK, 6, 10, 6))
	b.add_theme_stylebox_override("pressed", box(Color("31465f"), ACCENT, 6, 10, 6))
	b.add_theme_stylebox_override("disabled", box(PANEL, BORDER, 6, 10, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Every button in the game gets the same hover swell, press squash and
	# click blip from here, so screens never have to remember to add it.
	b.mouse_entered.connect(_ui_hover.bind(b, true))
	b.mouse_exited.connect(_ui_hover.bind(b, false))
	b.button_down.connect(_ui_press.bind(b, true))
	b.button_up.connect(_ui_press.bind(b, false))
	return b


static func _ui_hover(b: Control, entered: bool) -> void:
	if b is BaseButton and (b as BaseButton).disabled:
		return
	_scale_to(b, 1.02 if entered else 1.0, 0.09)


static func _ui_press(b: Control, down: bool) -> void:
	if b is BaseButton and (b as BaseButton).disabled:
		return
	if down:
		Sfx.click()
	_scale_to(b, 0.97 if down else 1.02, 0.07)


static func _scale_to(c: Control, target: float, dur: float) -> void:
	if c == null or not c.is_inside_tree():
		return
	Motion.center_pivot(c)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * target, dur) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Tight variant used when three evolution cards have to share one row of
## vertical space.
static func compact_button(text: String, font_size := 13) -> Button:
	var b := button(text, font_size)
	b.add_theme_stylebox_override("normal", box(PANEL_HI, BORDER, 4, 10, 2))
	b.add_theme_stylebox_override("hover", box(Color("26374d"), ACCENT_DARK, 4, 10, 2))
	b.add_theme_stylebox_override("pressed", box(Color("31465f"), ACCENT, 4, 10, 2))
	return b


static func panel(color := PANEL, border := BORDER, radius := 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, border, radius, 14, 10))
	return p


static func color_rect(color: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Rounded, bordered, padded stylebox. Used for buttons, panels and the drawn
## map tooltip (via CanvasItem.draw_style_box).
static func box(bg: Color, border: Color, radius := 8, pad_x := 12, pad_y := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


## Vertical gradient drawn as strips. Cheap, and avoids needing a shader.
static func draw_vertical_gradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color, strips := 32) -> void:
	var step := rect.size.y / float(strips)
	for i in range(strips):
		var t := float(i) / float(maxi(1, strips - 1))
		ci.draw_rect(Rect2(rect.position + Vector2(0, step * float(i)),
			Vector2(rect.size.x, step + 1.0)), top.lerp(bottom, t))


## Full-rect background: deep gradient plus a soft vignette-ish frame.
static func make_background(parent: Control, size := Vector2(960, 540)) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.size = size
	parent.add_child(bg)

	var band := ColorRect.new()
	band.color = BG_EDGE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(band)
	place(band, 0, 0, size.x, 6)
	return bg


## Absolute placement. The layout is designed for a fixed 960x540 canvas.
static func place(node: Control, x: float, y: float, w: float, h: float) -> Control:
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)
	return node


static func hsep(width: float, color := BORDER) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(width, 1)
	return r


## Region tint: slate when untouched, green -> amber -> red as the infection
## climbs, drifting toward a bruised purple once deaths pile up.
static func region_color(infected_frac: float, dead_frac: float) -> Color:
	if infected_frac <= 0.00001:
		return LAND
	var c: Color
	if infected_frac < 0.35:
		c = ACCENT.lerp(GOLD, infected_frac / 0.35)
	else:
		c = GOLD.lerp(DANGER, clampf((infected_frac - 0.35) / 0.5, 0.0, 1.0))
	if dead_frac > 0.0:
		c = c.lerp(Color("6b2b4a"), clampf(dead_frac * 5.0, 0.0, 0.55))
	return c


## Colour for a cure phase, used by the bar and the phase label.
static func phase_color(phase_index: int) -> Color:
	match phase_index:
		0: return ACCENT
		1: return ICE
		2: return WARM
		_: return DANGER


static func phase_name_short(phase: String) -> String:
	return phase.to_upper()
