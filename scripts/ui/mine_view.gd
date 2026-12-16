extends Control
## Querschnitt der Mine (grauer Platzhalter): oben die Oberfläche mit Aufzug, Trennanlage,
## Schmelzofen, Händler und Lager, darunter die Ebenen. Liegt in einem ScrollContainer und wird
## senkrecht gescrollt. Alles wird mit _draw gezeichnet; die Bewegungen sind nur Anzeige,
## die Zahlen kommen aus GameState. Antippen meldet tapped(art, ebene).

signal tapped(kind: String, li: int)

const SURFACE_H := 300.0
const GROUND_Y := 290.0
const ROW_H := 150.0
const SHAFT_X := 24.0
const SHAFT_W := 84.0
const ORANGE := Color(0.95, 0.65, 0.25)

var selected_kind := ""
var selected_li := -1
var _hits: Array = []          # [Rect2, kind, li]
var _press_pos := Vector2.ZERO
var _pressed := false
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_PASS
	GameState.structure_changed.connect(_update_height)
	_update_height()


func _update_height() -> void:
	custom_minimum_size.y = SURFACE_H + (GameState.depth() + 2) * ROW_H + 20.0


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func row_y(li: int) -> float:
	return SURFACE_H + li * ROW_H


## Tippen erkennen (kurzes Antippen ohne Ziehen; Ziehen scrollt den Container).
func _gui_input(event: InputEvent) -> void:
	var pos := Vector2.INF
	var down := false
	var up := false
	# Nur Maus-Ereignisse: auf dem Handy erzeugt Godot sie aus Berührungen (sonst doppelt).
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		down = event.pressed
		up = not event.pressed
	if down:
		_press_pos = pos
		_pressed = true
	elif up and _pressed:
		_pressed = false
		if pos.distance_to(_press_pos) < 14.0:
			_tap(pos)


func _tap(pos: Vector2) -> void:
	for i in range(_hits.size() - 1, -1, -1):
		var h: Array = _hits[i]
		if (h[0] as Rect2).has_point(pos):
			tapped.emit(str(h[1]), int(h[2]))
			return


func _text(pos: Vector2, s: String, size: int = 17, color: Color = UI.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(_font, pos, s, align, w, size, color)


# =====================================================================
#  Zeichnen
# =====================================================================

func _draw() -> void:
	_hits.clear()
	var gs := GameState
	var w := size.x
	var t := Time.get_ticks_msec() / 1000.0
	var bn := gs.bottleneck()
	_draw_surface(w, t, bn)
	var bottom := row_y(gs.depth())
	# Schacht
	draw_rect(Rect2(SHAFT_X, GROUND_Y, SHAFT_W, bottom - GROUND_Y), Color(0.1, 0.1, 0.11))
	for li in gs.depth():
		_draw_level(li, w, t, bn)
	_draw_next(w)
	_draw_shaft(t, bottom, bn)


func _draw_surface(w: float, t: float, bn: Dictionary) -> void:
	var gs := GameState
	draw_rect(Rect2(0, 0, w, GROUND_Y), Color(0.42, 0.43, 0.45))
	# Berge im Hintergrund
	var pts := PackedVector2Array([Vector2(0, GROUND_Y - 70), Vector2(w * 0.18, 40), Vector2(w * 0.32, 120),
		Vector2(w * 0.5, 20), Vector2(w * 0.68, 130), Vector2(w * 0.85, 60), Vector2(w, 150), Vector2(w, GROUND_Y), Vector2(0, GROUND_Y)])
	draw_colored_polygon(pts, Color(0.5, 0.51, 0.53))
	var snow := PackedVector2Array([Vector2(w * 0.5, 20), Vector2(w * 0.45, 60), Vector2(w * 0.55, 60)])
	draw_colored_polygon(snow, Color(0.78, 0.78, 0.8))
	draw_rect(Rect2(0, GROUND_Y - 6, w, 12), Color(0.33, 0.33, 0.34))
	# Fördergerüst über dem Schacht (= Aufzug)
	var cx := SHAFT_X + SHAFT_W * 0.5
	var col := Color(0.2, 0.2, 0.22)
	draw_line(Vector2(SHAFT_X + 4, GROUND_Y), Vector2(cx, 110), col, 5)
	draw_line(Vector2(SHAFT_X + SHAFT_W - 4, GROUND_Y), Vector2(cx, 110), col, 5)
	draw_line(Vector2(SHAFT_X + 16, 200), Vector2(SHAFT_X + SHAFT_W - 16, 200), col, 4)
	draw_arc(Vector2(cx, 110), 16, 0, TAU, 20, col, 4)
	draw_line(Vector2(cx, 110), Vector2(cx, 110) + Vector2(cos(t * 3), sin(t * 3)) * 14, col, 3)
	var head := Rect2(SHAFT_X - 6, 92, SHAFT_W + 12, GROUND_Y - 92)
	_hits.append([head, "aufzug", -1])
	_text(Vector2(SHAFT_X - 4, 84), "Aufzug St. %d" % gs.lvl("aufzug"), 15)
	if str(bn.id) == "aufzug":
		draw_rect(head, ORANGE, false, 3)
	if selected_kind == "aufzug":
		draw_rect(head.grow(3), Color.WHITE, false, 2)
	# Gebäude
	var ids := ["trenn", "ofen", "haendler", "lager"]
	var x0 := SHAFT_X + SHAFT_W + 16.0
	var slot := (w - x0 - 8.0) / ids.size()
	for i in ids.size():
		var r := Rect2(x0 + i * slot + 4, 176, slot - 10, 108)
		_draw_building(ids[i], r, bn)


func _draw_building(id: String, r: Rect2, bn: Dictionary) -> void:
	var gs := GameState
	var d := Data.station(id)
	var built := gs.built(id)
	var fill := Color(0.6, 0.6, 0.62) if built else Color(0.36, 0.36, 0.38)
	# Dach
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(-4, 22), r.position + Vector2(r.size.x * 0.5, 0),
		r.position + Vector2(r.size.x + 4, 22)]), fill.darkened(0.3))
	var body := Rect2(r.position + Vector2(0, 22), r.size - Vector2(0, 22))
	draw_rect(body, fill)
	var tw := r.size.x - 8
	_text(r.position + Vector2(4, 44), str(d.name), 15, Color(0.08, 0.08, 0.09), HORIZONTAL_ALIGNMENT_CENTER, tw)
	var line2 := ""
	var line3 := ""
	if not built:
		if gs.can_build(id):
			line2 = "Bauen"
			line3 = "%s Fr." % Num.fmt(float(gs.build_cost(id).franken))
		else:
			line2 = "ab Ebene %d" % int(d.get("needs_depth", 1))
	elif id == "lager":
		line2 = "St. %d" % gs.lvl(id)
		line3 = "Platz %s" % Num.fmt(gs.lager_cap())
	else:
		line2 = "St. %d · %d Arb." % [gs.lvl(id), gs.workers(id)]
		line3 = UI.rate_str(float(gs.flow.get(id, 0.0)))
		if id == "haendler":
			line3 = UI.per_min(gs.income)
	_text(r.position + Vector2(4, 66), line2, 14, Color(0.12, 0.12, 0.13), HORIZONTAL_ALIGNMENT_CENTER, tw)
	_text(r.position + Vector2(4, 86), line3, 14, Color(0.12, 0.12, 0.13), HORIZONTAL_ALIGNMENT_CENTER, tw)
	# arbeitende Anlage: kleine Rauchwolke
	if built and float(gs.flow.get(id, 0.0)) > 0.01 and id in ["trenn", "ofen"]:
		var t := Time.get_ticks_msec() / 1000.0
		for k in 3:
			var p := fmod(t * 0.5 + k / 3.0, 1.0)
			draw_circle(r.position + Vector2(r.size.x * 0.75, 18 - p * 40), 4 + p * 6, Color(0.8, 0.8, 0.82, 0.6 * (1.0 - p)))
	_hits.append([r, id, -1])
	if str(bn.id) == id:
		draw_rect(r.grow(2), ORANGE, false, 3)
	if selected_kind == id:
		draw_rect(r.grow(4), Color.WHITE, false, 2)


func _draw_level(li: int, w: float, t: float, bn: Dictionary) -> void:
	var gs := GameState
	var L: Dictionary = gs.levels[li]
	var d := Data.level_def(li)
	var y0 := row_y(li)
	var rock := Color(0.3, 0.3, 0.31).darkened(minf(li * 0.025, 0.5))
	draw_rect(Rect2(0, y0, SHAFT_X, ROW_H), rock)
	draw_rect(Rect2(SHAFT_X + SHAFT_W, y0, w - SHAFT_X - SHAFT_W, ROW_H), rock)
	var depleted := float(L.deposit) <= 0.0
	var tx := SHAFT_X + SHAFT_W
	var tun := Rect2(tx, y0 + 38, w - tx - 14, 92)
	draw_rect(tun, Color(0.19, 0.19, 0.2))
	var floor_y := tun.end.y - 6
	# Abbauwand mit Farbe des Rohstoffs
	var face := Rect2(tun.end.x - 30, tun.position.y, 30, tun.size.y)
	var fc := Data.item_color(str(d.res))
	draw_rect(face, fc.darkened(0.6) if depleted else fc)
	# Beschriftung und Vorkommen
	_text(Vector2(tx + 8, y0 + 26), "Ebene %d · %s" % [li + 1, Data.item_name(str(d.res))], 18)
	var frac := clampf(float(L.deposit) / maxf(float(d.deposit), 1.0), 0.0, 1.0)
	var bw := 110.0
	var bx := w - 14 - bw
	draw_rect(Rect2(bx, y0 + 12, bw, 12), Color(0.12, 0.12, 0.13))
	draw_rect(Rect2(bx, y0 + 12, bw * frac, 12), Color(0.65, 0.65, 0.68))
	_text(Vector2(bx - 160, y0 + 24), "erschöpft" if depleted else "%s übrig" % Num.fmt(float(L.deposit)), 14, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 150)
	# Hauer
	var accent := Shop.color("accent")
	var nh := mini(gs.workers("hauer", li), 5)
	var hx0 := face.position.x - 18
	for k in nh:
		var x := hx0 - k * 26
		var swing := 0.0 if depleted else sin(t * 7.0 + k * 1.3)
		_draw_dwarf(Vector2(x, floor_y), accent, swing)
	# Haufen der Ebene
	var buf: float = gs._sum(L.buffer)
	var cap := gs.buffer_cap(li)
	var px := hx0 - 5 * 26 - 14
	var ph := 6.0 + 30.0 * clampf(buf / maxf(cap, 1.0), 0.0, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(px - 22, floor_y), Vector2(px, floor_y - ph), Vector2(px + 22, floor_y)]), fc.darkened(0.2))
	_text(Vector2(px - 40, floor_y - ph - 6), Num.fmt(buf), 13, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER, 80)
	# Loren pendeln zwischen Haufen und Schacht
	var nl := mini(gs.workers("lore", li), 3)
	var lr := gs.rate("lore", li)
	var speed := 0.08 + 0.12 * clampf(lr, 0.0, 3.0) / 3.0
	var cart_col := Shop.color("cart")
	for k in nl:
		var ph2 := fmod(t * speed + float(k) / maxf(nl, 1), 1.0)
		var p := ph2 * 2.0 if ph2 < 0.5 else 2.0 - ph2 * 2.0
		var cx := lerpf(px - 40, tx + 14, p)
		var loaded := ph2 < 0.5 and buf > 0.5
		var cr := Rect2(cx - 17, floor_y - 18, 34, 16)
		if loaded:
			draw_rect(Rect2(cr.position + Vector2(3, -6), Vector2(28, 8)), fc)
		draw_rect(cr, cart_col)
		draw_circle(Vector2(cr.position.x + 7, floor_y), 4, Color(0.15, 0.15, 0.16))
		draw_circle(Vector2(cr.end.x - 7, floor_y), 4, Color(0.15, 0.15, 0.16))
	# Engpass und Auswahl
	if str(bn.id) == "lore" and gs.rate("lore", li) + 0.0001 < gs.rate("hauer", li) and not depleted:
		draw_rect(tun, ORANGE, false, 3)
		_text(Vector2(tx + 8, tun.position.y + 22), "Loren zu langsam", 14, ORANGE)
	if depleted:
		draw_rect(tun, Color(0, 0, 0, 0.35))
	var hit := Rect2(0, y0, w, ROW_H)
	_hits.append([hit, "level", li])
	if selected_kind == "level" and selected_li == li:
		draw_rect(tun.grow(3), Color.WHITE, false, 2)


func _draw_dwarf(foot: Vector2, hat: Color, swing: float) -> void:
	var body := Color(0.55, 0.55, 0.58)
	draw_circle(foot + Vector2(0, -16), 9, body)
	draw_circle(foot + Vector2(0, -31), 7, Color(0.75, 0.75, 0.77))
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-7, -35), foot + Vector2(7, -35), foot + Vector2(2, -50)]), hat)
	# Pickel
	var hand := foot + Vector2(6, -20)
	var a := -0.6 + swing * 0.7
	var tip := hand + Vector2(cos(a), sin(a) - 0.3) * 16
	draw_line(hand, tip, Color(0.35, 0.3, 0.27), 3)
	draw_line(tip + Vector2(-4, -4), tip + Vector2(4, 4), Color(0.2, 0.2, 0.22), 3)


func _draw_next(w: float) -> void:
	var gs := GameState
	var li := gs.depth()
	var y0 := row_y(li)
	var d := Data.level_def(li)
	draw_rect(Rect2(0, y0, w, ROW_H * 2), Color(0.17, 0.17, 0.18))
	var r := Rect2(SHAFT_X + SHAFT_W + 10, y0 + 30, w - SHAFT_X - SHAFT_W - 24, 90)
	var cost := gs.next_level_cost()
	var ok := gs.can_afford(cost)
	draw_rect(r, Color(0.3, 0.42, 0.3) if ok else Color(0.25, 0.25, 0.26))
	draw_rect(r, Color(0.5, 0.5, 0.52), false, 2)
	_text(r.position + Vector2(12, 32), "Ebene %d öffnen: %s" % [li + 1, Data.item_name(str(d.res))], 19)
	_text(r.position + Vector2(12, 62), "%s Fr." % Num.fmt(float(cost.franken)), 18, UI.GOOD if ok else UI.MUTED)
	_hits.append([r, "unlock", li])
	_text(Vector2(0, y0 + ROW_H + 60), "?", 40, Color(0.3, 0.3, 0.32), HORIZONTAL_ALIGNMENT_CENTER, w)


func _draw_shaft(t: float, bottom: float, bn: Dictionary) -> void:
	var gs := GameState
	var cx := SHAFT_X + SHAFT_W * 0.5
	var top := GROUND_Y - 60.0
	var low := maxf(bottom - ROW_H * 0.5 - 30.0, top)
	var spd := 0.9 / sqrt(maxf(gs.depth(), 1))
	var p := (1.0 - cos(t * spd * TAU * 0.25)) * 0.5
	var y := lerpf(top, low, p)
	draw_line(Vector2(cx, 110), Vector2(cx, y), Color(0.6, 0.6, 0.62), 2)
	var cage := Rect2(cx - 30, y, 60, 48)
	draw_rect(cage, Shop.color("cage"))
	draw_rect(cage, Color(0.15, 0.15, 0.16), false, 2)
	var sh: float = gs._sum(gs.shaft)
	_text(Vector2(SHAFT_X - 10, bottom - 8), "Schacht %s" % Num.fmt(sh), 13, ORANGE if str(bn.id) == "aufzug" else UI.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER, SHAFT_W + 20)
