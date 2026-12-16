extends BasePanel
## Reiter «Mehr»: Statistik, Spielstand, Testhilfen (nur im Prototyp/Debug-Build).

var _confirm_reset := false

const STAT_NAMES := [
	["mined_total", "Abgebaut (Einheiten)"], ["sold_units", "Verkauft (Einheiten)"],
	["franken_earned", "Verdient (Franken)"], ["separated_total", "Getrennt"], ["smelted_total", "Barren geschmolzen"],
	["workers_hired", "Arbeiter angeheuert"], ["upgrade_levels", "Ausbaustufen"], ["depth", "Tiefste Ebene"],
	["levels_depleted", "Erschöpfte Ebenen"], ["quests_claimed", "Tagesaufträge"], ["login_claims", "Tagesbelohnungen"],
]


func _build() -> void:
	var gs := GameState
	header("Mehr")
	add_child(UI.label("Statistik", 22))
	var c := UI.box()
	add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	live_label(v, func() -> String:
		var lines: Array[String] = []
		for s in STAT_NAMES:
			lines.append("%s: %s" % [s[1], Num.fmt(gs.stat_value(str(s[0])))])
		lines.append("Spielzeit: %s" % Num.fmt_time(gs.total_time))
		return "\n".join(lines))
	var rep: Dictionary = SaveManager.offline_report
	if not rep.is_empty():
		info("Letzte Abwesenheit: %s (gerechnet %s): +%s Fr., %s abgebaut." % [Num.fmt_time(float(rep.seconds)),
			Num.fmt_time(float(rep.capped)), Num.fmt(float(rep.franken)), Num.fmt(float(rep.mined))])
	info("Offline arbeitet die Mine bis zu %d Stunden weiter (mit %s Leistung)." % [int(Data.balance.offline.cap_hours),
		Num.pct(float(Data.balance.offline.efficiency))])
	add_child(UI.label("Spielstand", 22))
	add_child(UI.button("Jetzt speichern", func() -> void:
		if SaveManager.save_game():
			gs.notify.emit("Gespeichert.", "good"), 0))
	var reset := UI.button("Spielstand löschen" if not _confirm_reset else "Wirklich löschen? Nochmals tippen", func() -> void:
		if not _confirm_reset:
			_confirm_reset = true
			rebuild()
			return
		_confirm_reset = false
		SaveManager.reset_save()
		gs.notify.emit("Neues Spiel gestartet. Käufe bleiben erhalten.", "info"), 0)
	add_child(reset)
	if OS.is_debug_build():
		add_child(UI.label("Testhilfen (nur im Prototyp)", 22))
		var h := HBoxContainer.new()
		add_child(h)
		h.add_child(UI.button("+ Franken (×10)", func() -> void:
			gs.add_franken(maxf(1000.0, float(gs.res.franken) * 9.0))
			gs.resources_changed.emit(), 0))
		h.add_child(UI.button("+50 Kristalle", func() -> void:
			gs.add_crystals(50)
			gs.resources_changed.emit(), 0))
		var h2 := HBoxContainer.new()
		add_child(h2)
		h2.add_child(UI.button("1 Stunde vorspulen", func() -> void:
			var r := gs.simulate_offline(3600.0 / float(Data.balance.offline.efficiency))
			gs.notify.emit("1 Stunde gerechnet: +%s Fr." % Num.fmt(float(r.franken)), "info"), 0))
		h2.add_child(UI.button("Neuer Tag (Aufträge)", func() -> void:
			Meta.day_offset += 1
			Meta.update()
			gs.notify.emit("Testtag %+d" % Meta.day_offset, "info"), 0))
	info("Alpine Mining · Prototyp (Meilenstein 1) · Grafik folgt.")
