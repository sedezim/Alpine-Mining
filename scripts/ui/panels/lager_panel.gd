extends BasePanel
## Reiter «Lager»: alle Waren an der Oberfläche. Pro Ware: Menge, Preis, ob der Händler sie
## verkauft (sonst behalten, z. B. Erde für die Trennanlage) und Sofort-Verkauf von Hand.


func _build() -> void:
	var gs := GameState
	header("Lager")
	live_label(self, func() -> String:
		return "Platz je Ware: %s · Händler verkauft %s · Einkommen %s" % [Num.fmt(gs.lager_cap()),
			UI.rate_str(gs.rate("haendler")), UI.per_min(gs.income)])
	var all := UI.button("Alles verkaufen, was der Händler verkaufen darf", func() -> void:
		var sum := 0.0
		for id in gs.items.keys():
			if not gs.keep.has(id):
				sum += gs.sell_item(id)
		if sum > 0.0:
			gs.notify.emit("Verkauft für %s Fr." % Num.fmt(sum), "good")
		refresh(), 0)
	add_child(all)
	var any := false
	for id in Data.item_ids:
		if not gs.items.has(id) and not gs.keep.has(id):
			continue
		any = true
		_row(id)
	if not any:
		info("Noch nichts hier. Sobald der Aufzug Material hochbringt, erscheint es im Lager.")
	info("Tipp: Waren, die eine Anlage verarbeitet, behält der Händler automatisch. Du kannst das hier ändern.")


func _row(id: String) -> void:
	var gs := GameState
	var c := UI.box()
	add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var sw := ColorRect.new()
	sw.color = Data.item_color(id)
	sw.custom_minimum_size = Vector2(22, 22)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sw)
	live_text(top, 18, UI.TEXT, func() -> String:
		return "%s  %s  (%s Fr./Stück)" % [Data.item_name(id), Num.fmt(float(gs.items.get(id, 0.0))), Num.fmt(gs.sell_price(id))])
	var bar := UI.bar(Vector2(100, 10))
	v.add_child(bar)
	on_refresh(func() -> void: bar.value = float(gs.items.get(id, 0.0)) / maxf(gs.lager_cap(), 1.0))
	var h := HBoxContainer.new()
	v.add_child(h)
	var cb := CheckButton.new()
	cb.text = "Händler verkauft"
	cb.button_pressed = not gs.keep.has(id)
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.toggled.connect(func(on: bool) -> void: gs.set_keep(id, not on))
	h.add_child(cb)
	var sell := Button.new()
	sell.custom_minimum_size = Vector2(170, 52)
	sell.pressed.connect(func() -> void:
		var v2 := gs.sell_item(id)
		if v2 > 0.0:
			gs.notify.emit("%s verkauft: +%s Fr." % [Data.item_name(id), Num.fmt(v2)], "good")
		refresh())
	h.add_child(sell)
	on_refresh(func() -> void:
		var n := float(gs.items.get(id, 0.0))
		sell.text = "Verkaufen\n%s Fr." % Num.fmt(n * gs.sell_price(id))
		sell.disabled = n < 0.5)
