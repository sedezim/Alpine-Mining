class_name Boost
extends RefCounted
## Schübe und Verbesserungspakete (data/boosts.json). EINZIGE Stelle für Kauf und Wirkung.
## Übernommen aus Ahnen Insel (Ahnen-Segen), ohne Prestige-Teil.
##   Abbau-Schub      -> mine_mult()      (GameState.rate für Hauer)
##   Transport-Schub  -> transport_mult() (Loren, Aufzug, Händler)
##   Pakete (dauerhaft, Kristalle oder Echtgeld) wirken obendrauf.
##   Dank des Entwicklers: bei jedem Skin-Kauf mit Echtgeld (scripts/core/store.gd)
## Zeiten sind Unix-Sekunden (echte Zeit): laufen auch offline weiter.
## Ein neuer Kauf verlängert nur die Zeit, die Wirkung bleibt gleich (nicht stapelbar).

const DEV := "developer"

static var clock_offset := 0.0   # nur Tests: Zeit vorspulen


static func now() -> float:
	return Time.get_unix_time_from_system() + clock_offset


static func cfg() -> Dictionary:
	return Data.boosts


static func timed_def(id: String) -> Dictionary:
	for d in cfg().get("timed", []):
		if str(d.id) == id:
			return d
	return {}


static func pack_def(id: String) -> Dictionary:
	for d in cfg().get("packs", []):
		if str(d.id) == id:
			return d
	return {}


static func remaining(id: String) -> float:
	return maxf(float(GameState.boosts.get(id, 0.0)) - now(), 0.0)


static func active(id: String) -> bool:
	return remaining(id) > 0.0


static func has_pack(id: String) -> bool:
	return bool(GameState.boosts.get("packs", {}).get(id, false))


static func _bonus(stat: String) -> float:
	var b := 0.0
	if active(stat):
		b += float(timed_def(stat).get("value", 0.0))
	if active(DEV):
		b += float(cfg().get("developer", {}).get(stat, 0.0))
	for p in cfg().get("packs", []):
		if str(p.stat) == stat and has_pack(str(p.id)):
			b += float(p.value)
	return b


static func mine_mult() -> float:
	return 1.0 + _bonus("mine")


static func transport_mult() -> float:
	return 1.0 + _bonus("transport")


static func _extend(id: String, hours: float) -> void:
	var start := maxf(float(GameState.boosts.get(id, 0.0)), now())
	GameState.boosts[id] = start + hours * 3600.0


static func _pay(crystals: int) -> bool:
	if not GameState.pay({"crystals": float(crystals)}):
		GameState.notify.emit("Nicht genug Bergkristalle.", "bad")
		return false
	return true


static func _done(text: String) -> void:
	GameState._stat_add("boosts_bought", 1)
	GameState.resources_changed.emit()
	GameState.progress_changed.emit()
	GameState.notify.emit(text, "achievement")
	SaveManager.save_game()


## Zeit-Schub kaufen: id "mine"/"transport", opt = Index in options (1h/4h/12h).
static func buy_timed(id: String, opt: int) -> bool:
	var d := timed_def(id)
	var opts: Array = d.get("options", [])
	if d.is_empty() or opt < 0 or opt >= opts.size():
		return false
	var o: Dictionary = opts[opt]
	if not _pay(int(o.crystals)):
		return false
	_extend(id, float(o.hours))
	_done("%s aktiv: noch %s" % [d.name, Num.fmt_time(remaining(id))])
	return true


static func buy_combo() -> bool:
	var c: Dictionary = cfg().get("combo", {})
	if not _pay(int(c.get("crystals", 0))):
		return false
	for d in cfg().get("timed", []):
		_extend(str(d.id), float(c.get("hours", 4)))
	_done("%s aktiv" % c.get("name", ""))
	return true


## Dauerhaftes Paket mit Kristallen kaufen (Echtgeld-Kauf: Store ruft grant_pack auf).
static func buy_pack(id: String) -> bool:
	var d := pack_def(id)
	if d.is_empty() or has_pack(id) or not _pay(int(d.get("crystals", 0))):
		return false
	grant_pack(id)
	_done("%s: %s" % [d.name, d.desc])
	return true


static func grant_pack(id: String) -> void:
	var packs: Dictionary = GameState.boosts.get("packs", {})
	packs[id] = true
	GameState.boosts["packs"] = packs


static func grant_developer() -> void:
	var d: Dictionary = cfg().get("developer", {})
	_extend(DEV, float(d.get("hours", 1)))
	GameState.notify.emit("%s: %s für %s" % [d.get("name", ""), d.get("desc", ""), Num.fmt_time(remaining(DEV))], "achievement")


## Kurzer Text für die Leiste oben ("" = nichts aktiv).
static func status_text() -> String:
	var parts: Array[String] = []
	for d in cfg().get("timed", []):
		if active(str(d.id)):
			parts.append("%s %s" % [d.name, Num.fmt_time(remaining(str(d.id)))])
	if active(DEV):
		parts.append("%s %s" % [cfg().developer.name, Num.fmt_time(remaining(DEV))])
	return "  ·  ".join(parts)
