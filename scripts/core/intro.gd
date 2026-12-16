class_name Intro
extends RefCounted
## Einführungsquestreihe: Schritte, die nacheinander die Funktionen erklären (data/intro.json).
## Übernommen aus Ahnen Insel. Zustand in GameState.meta.intro:
##   step: aktueller Schritt, hidden: ausgeblendet, seen: geöffnete Seiten, notified: gemeldeter Schritt,
##   shared/share_claimed: Zusatzquest Teilen
## Ein Schritt ist erledigt, sobald seine Bedingung gilt (auch rückwirkend).
## Die Belohnung gibt es erst mit «Abholen», danach beginnt der nächste Schritt.

static var main: Node   # gesetzt von main.gd, für den Knopf «Zeigen»


static func steps() -> Array:
	return Data.intro.get("steps", [])


static func state() -> Dictionary:
	var m := GameState.meta
	if not m.has("intro") or typeof(m.intro) != TYPE_DICTIONARY:
		m["intro"] = {"step": 0, "hidden": false, "seen": {}, "notified": -1}
	var s: Dictionary = m.intro
	if not s.has("seen"):
		s["seen"] = {}
	return s


static func index() -> int:
	return int(state().get("step", 0))


static func count() -> int:
	return steps().size()


static func finished() -> bool:
	return index() >= count()


static func hidden() -> bool:
	return bool(state().get("hidden", false))


static func set_hidden(on: bool) -> void:
	state()["hidden"] = on
	GameState.progress_changed.emit()


static func active() -> bool:
	return not finished() and not hidden()


static func current() -> Dictionary:
	return {} if finished() else steps()[index()]


static func mark_seen(id: String) -> void:
	if id != "":
		state().seen[id] = true


static func progress_pair(d: Dictionary = {}) -> Array:
	if d.is_empty():
		d = current()
	if d.is_empty():
		return [1.0, 1.0]
	var c: Dictionary = d.get("check", {})
	match str(c.get("type", "")):
		"stat":
			return [GameState.stat_value(str(c.stat)), float(c.get("goal", 1))]
		"seen":
			return [1.0 if state().seen.has(str(c.id)) else 0.0, 1.0]
	return [0.0, 1.0]


static func progress() -> float:
	var p := progress_pair()
	return clampf(float(p[0]) / maxf(float(p[1]), 1.0), 0.0, 1.0)


static func progress_text() -> String:
	var p := progress_pair()
	if float(p[1]) <= 1.0:
		return "Erledigt" if float(p[0]) >= 1.0 else "Noch offen"
	return "%s / %s" % [Num.fmt(floorf(minf(float(p[0]), float(p[1])))), Num.fmt(float(p[1]))]


static func can_claim() -> bool:
	return active() and progress() >= 1.0


static func claim() -> String:
	if not can_claim():
		return ""
	var text := Meta.give(current().get("reward", {}))
	state()["step"] = index() + 1
	GameState.stats["intro_steps"] = float(index())
	GameState.resources_changed.emit()
	GameState.progress_changed.emit()
	SaveManager.save_game()
	return text


## Regelmässig von main.gd: meldet einmal, wenn der aktuelle Schritt erledigt ist.
static func poll() -> void:
	if not active():
		return
	var s := state()
	if can_claim() and int(s.get("notified", -1)) != index():
		s["notified"] = index()
		GameState.notify.emit("Einführung: %s geschafft! Belohnung abholen." % str(current().title), "good")
		GameState.progress_changed.emit()


## Knopf «Zeigen»: öffnet das passende Menü.
static func show_target() -> void:
	if not is_instance_valid(main):
		return
	var sh: Dictionary = current().get("show", {})
	if sh.has("station"):
		main.select_station(str(sh.station), -1)
	elif sh.has("level"):
		main.select_station("level", int(sh.level))
	elif sh.has("tab"):
		main.select_tab(str(sh.tab))


# --- Freiwillige Zusatzquest «Teilen» -----------------------------------------
## Teilen wird nicht geprüft (keine Datenerhebung): wer auf Teilen tippt, kann einmalig abholen.

static func share_cfg() -> Dictionary:
	return Data.intro.get("share", {})


static func share_visible() -> bool:
	if share_cfg().is_empty() or bool(state().get("share_claimed", false)):
		return false
	return finished() or index() + 1 >= int(share_cfg().get("from_step", 1))


static func can_claim_share() -> bool:
	return bool(state().get("shared", false)) and not bool(state().get("share_claimed", false))


static func share() -> void:
	var text := str(share_cfg().get("message", ""))
	if not _android_share(text):
		DisplayServer.clipboard_set(text)
		GameState.notify.emit("Einladung in die Zwischenablage kopiert.", "info")
	state()["shared"] = true
	GameState.progress_changed.emit()


static func _android_share(text: String) -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return false
	var rt = Engine.get_singleton("AndroidRuntime")
	var activity = rt.getActivity()
	if activity == null:
		return false
	var Intent: JavaClass = JavaClassWrapper.wrap("android.content.Intent")
	if Intent == null:
		return false
	var send = Intent.Intent("android.intent.action.SEND")
	if send == null:
		return false
	send.setType("text/plain")
	send.putExtra("android.intent.extra.TEXT", text)
	var chooser = Intent.createChooser(send, "Alpine Mining teilen")
	if chooser == null:
		return false
	activity.startActivity(chooser)
	return true


static func claim_share() -> String:
	if not can_claim_share():
		return ""
	state()["share_claimed"] = true
	var text := Meta.give(share_cfg().get("reward", {}))
	GameState.progress_changed.emit()
	SaveManager.save_game()
	return text
