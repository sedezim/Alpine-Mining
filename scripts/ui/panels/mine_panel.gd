extends BasePanel
## Reiter «Mine»: zeigt die angetippte Ebene oder Anlage mit Ausbau und Anheuern.
## Ohne Auswahl: Übersicht mit Engpass, Löhnen, nächster Ebene und allen Anlagen.

var kind := ""     # "" = Übersicht, "level" oder Anlagen-ID
var li := -1


func select(k: String, level: int) -> void:
	kind = k
	li = level
	rebuild()


func _build() -> void:
	match kind:
		"level":
			if li >= 0 and li < GameState.depth():
				_build_level()
				return
		"aufzug", "trenn", "ofen", "haendler", "lager":
			_build_plant(kind)
			return
	_build_overview()


func _back_row() -> void:
	var b := UI.button("◀ Übersicht", func() -> void: main.select_station("", -1), 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(b)


# --- Übersicht ---------------------------------------------------------------

func _build_overview() -> void:
	var gs := GameState
	header("Mine")
	var bn_box := UI.box()
	add_child(bn_box)
	var v := VBoxContainer.new()
	bn_box.add_child(v)
	live_text(v, 19, UI.WARN, func() -> String: return str(gs.bottleneck().text))
	live_text(v, 16, UI.MUTED, func() -> String:
		var s := "Einkommen %s · Löhne %s" % [UI.per_min(gs.income), UI.per_min(gs.wage_total())]
		if gs.pay_speed < 0.98:
			s += "\nZu wenig Geld für die Löhne: Alle arbeiten mit %s Tempo." % Num.pct(gs.pay_speed)
		return s)
	info("Tippe im Querschnitt auf eine Ebene oder ein Gebäude, um es auszubauen.")
	# Nächste Ebene
	var nb := UI.box()
	add_child(nb)
	var nv := VBoxContainer.new()
	nb.add_child(nv)
	live_text(nv, 18, UI.TEXT, func() -> String:
		var d := Data.level_def(gs.depth())
		return "Nächste Ebene %d: %s (%s Fr. pro Einheit)" % [gs.depth() + 1, Data.item_name(str(d.res)), Num.fmt(gs.sell_price(str(d.res)))])
	buy_button(nv, "Ebene öffnen", gs.next_level_cost, gs.unlock_level)
	# Anlagen kurz
	for id in ["aufzug", "haendler", "trenn", "ofen", "lager"]:
		var row := UI.button("", func() -> void: main.select_station(id, -1), 0)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_child(row)
		on_refresh(func() -> void: row.text = _plant_line(id))
	var lv := UI.label("Ebenen", 20)
	add_child(lv)
	for i in gs.depth():
		var row := UI.button("", func() -> void: main.select_station("level", i), 0)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_child(row)
		on_refresh(func() -> void:
			var L: Dictionary = gs.levels[i]
			row.text = "Ebene %d · %s · Hauer St. %d (%d) · Loren St. %d (%d) · %s" % [i + 1, Data.item_name(str(Data.level_def(i).res)),
				gs.lvl("hauer", i), gs.workers("hauer", i), gs.lvl("lore", i), gs.workers("lore", i),
				"erschöpft" if float(L.deposit) <= 0.0 else Num.fmt(float(L.deposit)) + " übrig"])


func _plant_line(id: String) -> String:
	var gs := GameState
	var d := Data.station(id)
	if not gs.built(id):
		if gs.can_build(id):
			return "%s · bauen für %s Fr." % [d.name, Num.fmt(float(gs.build_cost(id).franken))]
		return "%s · ab Ebene %d" % [d.name, int(d.get("needs_depth", 1))]
	if id == "lager":
		return "Lager · St. %d · Platz %s je Ware" % [gs.lvl(id), Num.fmt(gs.lager_cap())]
	return "%s · St. %d · %d Arbeiter · %s von %s" % [d.name, gs.lvl(id), gs.workers(id),
		UI.rate_str(float(gs.flow.get(id, 0.0))), UI.rate_str(gs.rate(id))]


# --- Ebene -------------------------------------------------------------------

func _build_level() -> void:
	var gs := GameState
	var d := Data.level_def(li)
	_back_row()
	header("Ebene %d · %s" % [li + 1, Data.item_name(str(d.res))])
	var mix: Dictionary = d.get("mix", {})
	var extra := ""
	if not mix.is_empty():
		var parts: Array[String] = []
		for k in mix:
			parts.append("%s %s" % [Num.pct(float(mix[k])), Data.item_name(k)])
		extra = " Dazu etwas " + ", ".join(parts) + "."
	info("%s bringt %s Fr. pro Einheit.%s" % [Data.item_name(str(d.res)), Num.fmt(gs.sell_price(str(d.res))), extra])
	var dep := UI.box()
	add_child(dep)
	var dv := VBoxContainer.new()
	dep.add_child(dv)
	live_text(dv, 17, UI.TEXT, func() -> String:
		var L: Dictionary = gs.levels[li]
		if float(L.deposit) <= 0.0:
			return "Vorkommen erschöpft. Grabe tiefer!"
		var r: float = float(gs.flow.get("hauer:%d" % li, 0.0))
		var eta := ("  ·  noch etwa " + Num.fmt_time(float(L.deposit) / r)) if r > 0.001 else ""
		return "Vorkommen: %s von %s%s" % [Num.fmt(float(L.deposit)), Num.fmt(float(d.deposit)), eta])
	var bar := UI.bar()
	dv.add_child(bar)
	on_refresh(func() -> void: bar.value = float(gs.levels[li].deposit) / maxf(float(d.deposit), 1.0))
	live_label(dv, func() -> String:
		return "Haufen auf der Ebene: %s von %s" % [Num.fmt(gs._sum(gs.levels[li].buffer)), Num.fmt(gs.buffer_cap(li))])
	_station_card("hauer", li)
	_station_card("lore", li)


# --- Anlage ------------------------------------------------------------------

func _build_plant(id: String) -> void:
	var gs := GameState
	var d := Data.station(id)
	_back_row()
	header(str(d.name))
	info(str(d.desc))
	if Data.recipes.has(id):
		var parts: Array[String] = []
		for input in Data.recipes[id]:
			var outs: Array[String] = []
			for o in Data.recipes[id][input]:
				outs.append("%s %s" % [Num.pct(float(Data.recipes[id][input][o])), Data.item_name(o)])
			parts.append("%s → %s" % [Data.item_name(input), ", ".join(outs)])
		info("\n".join(parts))
	if not gs.built(id):
		if gs.can_build(id):
			buy_button(self, "Bauen", func() -> Dictionary: return gs.build_cost(id), func() -> bool: return gs.build(id))
		else:
			info("Wird ab Ebene %d freigeschaltet." % int(d.get("needs_depth", 1)))
		return
	if id == "lager":
		var c := UI.box()
		add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		live_text(v, 18, UI.TEXT, func() -> String: return "Lager Stufe %d · Platz für %s Einheiten je Ware" % [gs.lvl("lager"), Num.fmt(gs.lager_cap())])
		var h := HBoxContainer.new()
		v.add_child(h)
		buy_button(h, "Ausbauen", func() -> Dictionary: return gs.upgrade_cost("lager"), func() -> bool: return gs.upgrade("lager"))
		buy_button(h, "+10 Stufen", func() -> Dictionary: return gs.upgrade_cost("lager"),
			func() -> bool: return gs.upgrade_many("lager", -1, 10) > 0)
		return
	_station_card(id, -1)
	if id == "aufzug":
		live_label(self, func() -> String: return "Am Schachtfuss warten %s von %s Einheiten." % [Num.fmt(gs._sum(gs.shaft)), Num.fmt(gs.shaft_cap())])


## Karte einer Station: Stufe, Arbeiter, Leistung, Lohn, Ausbauen und Anheuern.
func _station_card(sid: String, level: int) -> void:
	var gs := GameState
	var d := Data.station(sid)
	var c := UI.box()
	add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	live_text(v, 19, UI.TEXT, func() -> String:
		return "%s · Stufe %d · %d/%d %s" % [d.name, gs.lvl(sid, level), gs.workers(sid, level),
			gs.max_workers(sid, level), "Arbeiter" if str(d.job) == "" else str(d.job)])
	var key := sid if level < 0 else "%s:%d" % [sid, level]
	live_label(v, func() -> String:
		var s := "Leistung %s (läuft gerade %s) · Lohn %s" % [UI.rate_str(gs.rate(sid, level)),
			UI.rate_str(float(gs.flow.get(key, 0.0))), UI.per_min(gs.wage(sid, level))]
		var nl := gs.lvl(sid, level) + 1
		if nl <= gs.max_level():
			s += "\nNächste Stufe: ×%s Leistung" % ("%.2f" % (gs.lvl_mult(sid, nl) / maxf(gs.lvl_mult(sid, nl - 1), 0.0001)))
		return s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	buy_button(h, "Ausbauen", func() -> Dictionary: return gs.upgrade_cost(sid, level), func() -> bool: return gs.upgrade(sid, level))
	buy_button(h, "Anheuern", func() -> Dictionary: return gs.hire_cost(sid, level), func() -> bool: return gs.hire(sid, level),
		"Alle Plätze voll")
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	buy_button(h2, "+10 Stufen (soweit Geld reicht)", func() -> Dictionary: return gs.upgrade_cost(sid, level),
		func() -> bool: return gs.upgrade_many(sid, level, 10) > 0)
	var hint := UI.label("", 14, UI.MUTED)
	v.add_child(hint)
	on_refresh(func() -> void:
		var every := int(d.get("workers_every", 10))
		hint.text = "Alle %d Stufen ein Arbeitsplatz mehr (höchstens %d)." % [every, int(d.get("max_workers", 30))])
