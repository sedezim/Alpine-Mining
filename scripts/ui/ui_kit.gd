class_name UI
extends RefCounted
## Kleine Helfer, um die Touch-UI im Code aufzubauen. Grauer Prototyp: nur Grautöne,
## Akzentfarben nur für Zustände (gut, schlecht, Engpass).

const TEXT := Color(0.93, 0.93, 0.94)
const MUTED := Color(0.68, 0.68, 0.7)
const GOOD := Color(0.6, 0.85, 0.6)
const BAD := Color(0.95, 0.55, 0.5)
const WARN := Color(0.95, 0.75, 0.4)
const CARD_BG := Color(0.2, 0.2, 0.22)
const PANEL_BG := Color(0.15, 0.15, 0.16)


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	var normal := _flat(Color(0.32, 0.32, 0.35))
	var hover := _flat(Color(0.38, 0.38, 0.42))
	var pressed := _flat(Color(0.26, 0.26, 0.28))
	var disabled := _flat(Color(0.22, 0.22, 0.23))
	for st in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled], ["focus", StyleBoxEmpty.new()]]:
		t.set_stylebox(st[0], "Button", st[1])
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.52))
	t.set_color("font_color", "Label", TEXT)
	var le := _flat(Color(0.12, 0.12, 0.13))
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", _flat(Color(0.14, 0.14, 0.16)))
	var bg := _flat(Color(0.12, 0.12, 0.13))
	var fill := _flat(Color(0.62, 0.62, 0.66))
	t.set_stylebox("background", "ProgressBar", bg)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_constant("separation", "VBoxContainer", 8)
	return t


static func _flat(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func label(text: String, font_size: int = 18, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 52)
	b.pressed.connect(cb)
	return b


static func box(border: Color = Color(0, 0, 0, 0), bg: Color = CARD_BG) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	if border.a > 0.0:
		sb.set_border_width_all(3)
		sb.border_color = border
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


static func set_border(p: PanelContainer, c: Color) -> void:
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.set_border_width_all(3 if c.a > 0.0 else 0)
	sb.border_color = c


static func bar(min_size: Vector2 = Vector2(120, 14)) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = min_size
	b.show_percentage = false
	b.max_value = 1.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func cost_str(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%s %s" % [Num.fmt(float(cost[k])), Data.item_short(k)])
	return ", ".join(parts)


## Franken pro Minute, für Anzeigen ("12 Fr./min").
static func per_min(v_per_s: float) -> String:
	return "%s Fr./min" % Num.fmt(v_per_s * 60.0)


static func rate_str(v: float) -> String:
	return "%s/s" % Num.fmt(v)
