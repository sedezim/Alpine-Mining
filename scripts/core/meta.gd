class_name Meta
extends RefCounted
## Tägliche Anreize: Tagesaufträge, Tagesbelohnung (7-Tage-Kalender) und Wochenaufgabe.
## Übernommen aus Ahnen Insel. Zustand in GameState.meta (wird mitgespeichert), Werte in data/meta.json.
## Fortschritt = Statistikwert jetzt − Startwert beim Erstellen des Auftrags,
## damit auch Offline-Zeit zählt und nichts doppelt gezählt wird.

## Nur für Tests: Tage verschieben.
static var day_offset := 0


static func today() -> String:
	if day_offset == 0:
		return Time.get_date_string_from_system()
	var t := int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().bias) * 60 + day_offset * 86400
	return Time.get_date_string_from_unix_time(t)


## Kalenderwoche als Zahl (Montag–Sonntag, lokale Zeit). Seed der Wochenaufgabe.
static func week_index() -> int:
	var t: float = Time.get_unix_time_from_system() + float(Time.get_time_zone_from_system().bias) * 60.0 + day_offset * 86400.0
	return int(floor((t / 86400.0 + 3.0) / 7.0))


## Neue Tages-/Wochenaufträge erstellen, wenn ein neuer Tag bzw. eine neue Woche beginnt.
static func update() -> void:
	var gs := GameState
	var m := gs.meta
	if str(m.get("day", "")) != today():
		m["day"] = today()
		m["quests"] = _roll_daily()
		gs.progress_changed.emit()
	if int(m.get("week", -1)) != week_index():
		m["week"] = week_index()
		m["weekly"] = _roll_weekly()
		gs.progress_changed.emit()


static func _roll_daily() -> Array:
	var cfg: Dictionary = Data.meta.daily
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(today() + ":" + str(GameState.seed_value))
	var out := []
	for id in cfg.fixed:
		var d := _def(str(id))
		if _doable(str(d.get("needs", ""))):
			out.append(_make_quest(d, rng, true))
	var pool: Array = (cfg.pool as Array).filter(func(id: String) -> bool: return _doable(str(_def(id).get("needs", ""))))
	var n := rng.randi_range(int(cfg.random_min), int(cfg.random_max))
	for i in mini(n, pool.size()):
		out.append(_make_quest(_def(pool.pop_at(rng.randi() % pool.size())), rng, false))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return tier_index(a.tier) < tier_index(b.tier))
	return out


static func _def(id: String) -> Dictionary:
	var d: Dictionary = (Data.meta.daily.quests[id] as Dictionary).duplicate()
	d["id"] = id
	return d


static func tier_index(tier: String) -> int:
	return (Data.meta.daily.tiers.keys() as Array).find(tier)


static func tier_def(tier: String) -> Dictionary:
	return Data.meta.daily.tiers.get(tier, {})


## Nur Aufträge anbieten, die gerade machbar sind.
static func _doable(needs: String) -> bool:
	match needs:
		"trenn":
			return GameState.built("trenn")
		"ofen":
			return GameState.built("ofen")
		"hire":
			return not GameState.hire_cost("hauer", 0).is_empty() or not GameState.hire_cost("aufzug").is_empty()
	return true


static func _make_quest(d: Dictionary, rng: RandomNumberGenerator, fixed: bool) -> Dictionary:
	var gs := GameState
	var stat := str(d.stat)
	var res_name := ""
	if stat.contains("{res}"):
		var types := []
		for li in gs.levels.size():
			if float(gs.levels[li].deposit) > 0.0:
				types.append(str(Data.level_def(li).res))
		if types.is_empty():
			types = [str(Data.level_def(gs.levels.size() - 1).res)]
		var r: String = types[rng.randi() % types.size()]
		stat = stat.replace("{res}", r)
		res_name = Data.item_name(r)
	var goal := maxf(1.0, roundf(float(d.base) * pow(float(d.tier_mult), gs.depth() - 1)))
	var text := str(d.text) % ([Num.fmt(goal), res_name] if res_name != "" else [Num.fmt(goal)])
	return {"id": d.id, "text": text, "stat": stat, "goal": goal, "start": gs.stat_value(stat),
			"reward": tier_def(str(d.get("tier", "easy"))).get("reward", {}), "tier": str(d.get("tier", "easy")),
			"claimed": false, "fixed": fixed}


static func _roll_weekly() -> Dictionary:
	var gs := GameState
	var cfg: Dictionary = Data.meta.weekly
	var rng := RandomNumberGenerator.new()
	rng.seed = week_index()  # fester Seed: für alle Spieler dieselbe Aufgabe
	var d: Dictionary = cfg.pool[rng.randi() % cfg.pool.size()]
	return {"id": d.id, "text": str(d.text) % Num.fmt(float(d.goal)), "stat": d.stat, "goal": float(d.goal),
			"start": gs.stat_value(str(d.stat)), "reward": cfg.reward, "claimed": false}


static func quests() -> Array:
	return GameState.meta.get("quests", [])


static func weekly() -> Dictionary:
	return GameState.meta.get("weekly", {})


static func progress(q: Dictionary) -> float:
	if q.is_empty():
		return 0.0
	var done := maxf(GameState.stat_value(str(q.stat)) - float(q.start), 0.0)
	return clampf(done / maxf(float(q.goal), 1.0), 0.0, 1.0)


static func progress_text(q: Dictionary) -> String:
	var done := minf(maxf(GameState.stat_value(str(q.stat)) - float(q.start), 0.0), float(q.goal))
	return "%s / %s" % [Num.fmt(floorf(done)), Num.fmt(float(q.goal))]


static func can_claim(q: Dictionary) -> bool:
	return not q.is_empty() and not bool(q.claimed) and progress(q) >= 1.0


## Belohnung abholen (Tagesauftrag oder Woche). Gibt den Belohnungstext zurück, "" wenn nicht möglich.
static func claim(q: Dictionary) -> String:
	if not can_claim(q):
		return ""
	q.claimed = true
	if q != weekly():
		GameState._stat_add("quests_claimed", 1)
	else:
		GameState._stat_add("weekly_claimed", 1)
	var text := give(q.reward)
	GameState.progress_changed.emit()
	return text


# --- Tagesbelohnung: 7-Tage-Kalender ---------------------------------------

static func _day_number(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(date) / 86400)


## Verpasste Tage seit der letzten Abholung (0 = gestern abgeholt, -1 = noch nie).
static func login_missed() -> int:
	var last := str(GameState.meta.get("login_day", ""))
	if last == "":
		return -1
	return maxi(_day_number(today()) - _day_number(last) - 1, 0)


## Abholbar, wenn das Gerätedatum nach dem letzten Abholtag liegt (Uhr zurückstellen sperrt).
static func login_available() -> bool:
	return today() > str(GameState.meta.get("login_day", ""))


static func login_streak() -> int:
	var s := int(GameState.meta.get("login_streak", 0))
	return 0 if s <= 0 else (s - 1) % login_days().size() + 1


static func login_days() -> Array:
	return Data.meta.login.days


static func login_next_day() -> int:
	var missed := login_missed()
	if missed < 0 or missed > int(Data.meta.login.get("grace_days", 1)):
		return 1
	var cur := login_streak()
	if not login_available():
		return cur
	return cur % login_days().size() + 1


static func login_reward(day: int) -> Dictionary:
	return login_days()[clampi(day, 1, login_days().size()) - 1]


static func login_reward_text(day: int) -> String:
	return reward_text(login_reward(day))


static func open_login_chest() -> String:
	if not login_available():
		return ""
	var m := GameState.meta
	var day := login_next_day()
	var grace := login_missed() > 0 and day > 1
	m["login_streak"] = day
	m["login_day"] = today()
	var text := give(login_reward(day))
	GameState._stat_add("login_claims", 1)
	if grace:
		text += " (Gnadentag genutzt)"
	GameState.progress_changed.emit()
	return text


static func has_claimable() -> bool:
	if login_available() or can_claim(weekly()) or Intro.can_claim():
		return true
	for q in quests():
		if can_claim(q):
			return true
	return false


# --- Belohnungen ------------------------------------------------------------

## Franken einer Belohnung: fester Betrag oder so viele Minuten des aktuellen Einkommens (das Grössere).
static func reward_franken(reward: Dictionary) -> float:
	var fr := float(reward.get("franken", 0.0))
	if reward.has("income_min"):
		fr = maxf(fr, GameState.income * 60.0 * float(reward.income_min))
	return roundf(fr)


## Verteilt eine Belohnung und liefert einen kurzen Text.
static func give(reward: Dictionary) -> String:
	var gs := GameState
	var parts: Array[String] = []
	var fr := reward_franken(reward)
	if fr > 0.0:
		gs.add_franken(fr)
		parts.append("+%s Fr." % Num.fmt(fr))
	if float(reward.get("crystals", 0.0)) > 0.0:
		gs.add_crystals(float(reward.crystals))
		parts.append("+%s Kristalle" % Num.fmt(float(reward.crystals)))
	if reward.has("boost"):
		var b: Dictionary = reward.boost
		Boost._extend(str(b.id), float(b.get("hours", 1)))
		parts.append("%s %d h" % [str(Boost.timed_def(str(b.id)).get("name", "Schub")), int(b.get("hours", 1))])
	gs.resources_changed.emit()
	return ", ".join(parts)


static func reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	var fr := reward_franken(reward)
	if fr > 0.0:
		parts.append("%s Fr." % Num.fmt(fr))
	if reward.has("crystals"):
		parts.append("%s Kristalle" % Num.fmt(float(reward.crystals)))
	if reward.has("boost"):
		var b: Dictionary = reward.boost
		parts.append("%s %d h" % [str(Boost.timed_def(str(b.id)).get("name", "Schub")), int(b.get("hours", 1))])
	return " + ".join(parts)
