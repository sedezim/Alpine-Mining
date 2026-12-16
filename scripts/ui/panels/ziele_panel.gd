extends BasePanel
## Reiter «Ziele»: Einführung, Teilen, Tagesbelohnung, Tagesaufträge, Wochenaufgabe, Erfolge.

var _show_all_achievements := false


func _build() -> void:
	Meta.update()
	header("Ziele")
	if Intro.active():
		_intro_card()
	elif Intro.hidden() and not Intro.finished():
		add_child(UI.button("Einführung wieder einblenden", func() -> void: Intro.set_hidden(false), 0))
	if Intro.share_visible():
		_share_card()
	_login_card()
	add_child(UI.label("Tagesaufträge", 22))
	for q in Meta.quests():
		_quest_card(q, str(Meta.tier_def(str(q.tier)).get("name", "")))
	add_child(UI.label("Wochenaufgabe", 22))
	if not Meta.weekly().is_empty():
		_quest_card(Meta.weekly(), "Woche")
	_achievements()


func _claim_button(parent: Control, can: Callable, action: Callable, done: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(140, 50)
	b.pressed.connect(func() -> void:
		var t: String = action.call()
		if t != "":
			GameState.notify.emit("Belohnung: " + t, "achievement")
			SaveManager.save_game()
		rebuild())
	parent.add_child(b)
	on_refresh(func() -> void:
		var ok: bool = can.call()
		b.disabled = not ok
		b.text = "Abholen" if ok else ("Erledigt ✓" if done.call() else "Abholen"))
	return b


func _intro_card() -> void:
	var d := Intro.current()
	var c := UI.box(UI.WARN)
	add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	v.add_child(UI.label("Einführung %d/%d: %s" % [Intro.index() + 1, Intro.count(), d.title], 20))
	v.add_child(UI.label(str(d.text), 16, UI.MUTED))
	v.add_child(UI.label("Ziel: %s · Belohnung: %s" % [d.goal, Meta.reward_text(d.get("reward", {}))], 16))
	live_label(v, Intro.progress_text)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.button("Zeigen", Intro.show_target, 120))
	_claim_button(h, Intro.can_claim, Intro.claim, func() -> bool: return false)
	h.add_child(UI.button("Ausblenden", func() -> void: Intro.set_hidden(true), 120))


func _share_card() -> void:
	var c := UI.box()
	add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	v.add_child(UI.label("Zusatz: Lade Freunde ein", 19))
	v.add_child(UI.label("Teile Alpine Mining. Belohnung einmalig: %s" % Meta.reward_text(Intro.share_cfg().get("reward", {})), 16, UI.MUTED))
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(UI.button("Teilen", func() -> void:
		Intro.share()
		rebuild(), 120))
	_claim_button(h, Intro.can_claim_share, Intro.claim_share, func() -> bool: return false)


func _login_card() -> void:
	var c := UI.box()
	add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	v.add_child(UI.label("Tagesbelohnung", 20))
	var grid := GridContainer.new()
	grid.columns = 7
	v.add_child(grid)
	var next := Meta.login_next_day()
	var avail := Meta.login_available()
	for day in range(1, Meta.login_days().size() + 1):
		var cell := UI.box(Color.WHITE if (day == next and avail) else Color(0, 0, 0, 0),
			Color(0.3, 0.3, 0.32) if day < next or (day == next and not avail) else UI.CARD_BG.lightened(0.05))
		cell.custom_minimum_size = Vector2(0, 70)
		var cv := VBoxContainer.new()
		cell.add_child(cv)
		cv.add_child(UI.label("Tag %d" % day, 13, UI.MUTED))
		cv.add_child(UI.label(Meta.login_reward_text(day), 12))
		grid.add_child(cell)
	var h := HBoxContainer.new()
	v.add_child(h)
	live_label(h, func() -> String:
		return "Heute: Tag %d" % Meta.login_next_day() if Meta.login_available() else "Morgen gibt es die nächste Belohnung.")
	_claim_button(h, Meta.login_available, Meta.open_login_chest, func() -> bool: return true)


func _quest_card(q: Dictionary, tag: String) -> void:
	var c := UI.box()
	add_child(c)
	var h := HBoxContainer.new()
	c.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label("%s · %s" % [tag, q.text], 17))
	v.add_child(UI.label("Belohnung: %s" % Meta.reward_text(q.reward), 14, UI.MUTED))
	var bar := UI.bar()
	v.add_child(bar)
	live_label(v, func() -> String: return Meta.progress_text(q))
	on_refresh(func() -> void: bar.value = Meta.progress(q))
	_claim_button(h, func() -> bool: return Meta.can_claim(q), func() -> String: return Meta.claim(q),
		func() -> bool: return bool(q.claimed))


func _achievements() -> void:
	var gs := GameState
	var done := gs.achievements.size()
	add_child(UI.label("Erfolge %d/%d" % [done, Data.achievements.size()], 22))
	var shown := 0
	for d in Data.achievements:
		var got := gs.achievements.has(d.id)
		if not _show_all_achievements and got:
			continue
		if not _show_all_achievements and shown >= 5:
			break
		shown += 1
		var c := UI.box()
		add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		v.add_child(UI.label("%s%s · +%d Kristalle" % ["✓ " if got else "", d.name, int(d.crystals)], 17, UI.GOOD if got else UI.TEXT))
		var cur := minf(gs.stat_value(str(d.stat)), float(d.goal))
		v.add_child(UI.label("%s (%s / %s)" % [d.desc, Num.fmt(floorf(cur)), Num.fmt(float(d.goal))], 14, UI.MUTED))
	add_child(UI.button("Nur offene zeigen" if _show_all_achievements else "Alle Erfolge zeigen", func() -> void:
		_show_all_achievements = not _show_all_achievements
		rebuild(), 0))
