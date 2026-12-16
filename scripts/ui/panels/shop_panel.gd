extends BasePanel
## Reiter «Shop»: Schübe und Pakete gegen Bergkristalle, Skins (nur Echtgeld),
## Kristall-Pakete, Geschenkcode. Im Prototyp läuft der Echtgeld-Shop im Testmodus (gratis).


func _ready() -> void:
	if is_instance_valid(Store.inst) and not Store.inst.changed.is_connected(_on_store):
		Store.inst.changed.connect(_on_store)


func _on_store() -> void:
	if is_visible_in_tree():
		rebuild()


func _build() -> void:
	var gs := GameState
	Intro.mark_seen("shop")
	header("Shop")
	live_text(self, 19, UI.TEXT, func() -> String: return "Bergkristalle: %s" % Num.fmt(float(gs.res.get("crystals", 0.0))))
	live_label(self, func() -> String:
		var s := Boost.status_text()
		return "Aktiv: " + s if s != "" else "Kein Schub aktiv.")
	# --- Schübe
	add_child(UI.label("Schübe (gegen Bergkristalle)", 22))
	for d in Data.boosts.get("timed", []):
		var c := UI.box()
		add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		v.add_child(UI.label("%s: %s" % [d.name, d.desc], 18))
		live_label(v, func() -> String:
			return "Läuft noch %s" % Num.fmt_time(Boost.remaining(str(d.id))) if Boost.active(str(d.id)) else "Nicht aktiv")
		var h := HBoxContainer.new()
		v.add_child(h)
		var opts: Array = d.options
		for i in opts.size():
			var o: Dictionary = opts[i]
			buy_button(h, "%d h" % int(o.hours), func() -> Dictionary: return {"crystals": float(o.crystals)},
				func() -> bool: return Boost.buy_timed(str(d.id), i))
	var combo: Dictionary = Data.boosts.get("combo", {})
	if not combo.is_empty():
		var c := UI.box()
		add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		v.add_child(UI.label("%s: %s" % [combo.name, combo.desc], 18))
		buy_button(v, "Kaufen", func() -> Dictionary: return {"crystals": float(combo.crystals)}, Boost.buy_combo)
	# --- Pakete
	add_child(UI.label("Verbesserungspakete (dauerhaft)", 22))
	for p in Data.boosts.get("packs", []):
		var c := UI.box()
		add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		v.add_child(UI.label("%s: %s" % [p.name, p.desc], 18))
		if Boost.has_pack(str(p.id)):
			v.add_child(UI.label("Gekauft ✓", 16, UI.GOOD))
			continue
		var h := HBoxContainer.new()
		v.add_child(h)
		buy_button(h, "Mit Kristallen", func() -> Dictionary: return {"crystals": float(p.crystals)},
			func() -> bool:
				var ok := Boost.buy_pack(str(p.id))
				if ok:
					rebuild.call_deferred()
				return ok)
		var pid := str(p.id)
		if not Store.def(pid).is_empty():
			var b := UI.button("%s" % Store.price_text(pid), func() -> void: Store.buy(pid), 150)
			b.disabled = not Store.available()
			h.add_child(b)
	# --- Skins
	add_child(UI.label("Skins (nur optisch)", 22))
	for d in Shop.items():
		var id := str(d.id)
		var c := UI.box(Color.WHITE if Shop.current() == id else Color(0, 0, 0, 0))
		add_child(c)
		var h := HBoxContainer.new()
		c.add_child(h)
		for key in ["accent", "cart", "cage"]:
			var sw := ColorRect.new()
			sw.color = Color(str(d.get(key, "#cccccc")))
			sw.custom_minimum_size = Vector2(18, 36)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(sw)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(str(d.name), 18))
		v.add_child(UI.label(str(d.desc), 14, UI.MUTED))
		if Shop.current() == id:
			h.add_child(UI.label("Aktiv", 16, UI.GOOD))
		elif Shop.is_owned(id):
			h.add_child(UI.button("Anwenden", func() -> void:
				Shop.apply(id)
				rebuild(), 140))
		else:
			var b := UI.button(Shop.price_text(id), func() -> void:
				Shop.purchase(id)
				rebuild(), 140)
			b.disabled = not Store.available()
			h.add_child(b)
	# --- Kristalle
	add_child(UI.label("Bergkristalle kaufen", 22))
	for pid in Store.crystal_ids():
		var d := Store.def(pid)
		var c := UI.box()
		add_child(c)
		var h := HBoxContainer.new()
		c.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(str(d.name), 18))
		v.add_child(UI.label(str(d.get("desc", "")), 14, UI.MUTED))
		if not bool(d.consumable) and Store.is_owned(pid):
			h.add_child(UI.label("Gekauft ✓", 16, UI.GOOD))
		else:
			var b := UI.button(Store.price_text(pid), func() -> void: Store.buy(pid), 140)
			b.disabled = not Store.available()
			h.add_child(b)
	info(Store.status_text())
	add_child(UI.button("Käufe wiederherstellen", func() -> void: Store.restore(), 0))
	# --- Geschenkcode
	add_child(UI.label("Geschenkcode", 22))
	var gh := HBoxContainer.new()
	add_child(gh)
	var le := LineEdit.new()
	le.placeholder_text = "XXXX-XXXX-XXXX-XXXX"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.custom_minimum_size = Vector2(0, 52)
	gh.add_child(le)
	gh.add_child(UI.button("Einlösen", func() -> void:
		var r := GiftCode.redeem(le.text)
		if r.ok:
			le.text = ""
			rebuild(), 130))
