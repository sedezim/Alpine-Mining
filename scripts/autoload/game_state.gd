extends Node
## GameState (Autoload): die komplette Spiellogik ohne Darstellung.
## Die UI liest nur den Zustand, hört auf Signale und ruft öffentliche Methoden auf.
## Die Simulation läuft in festen Schritten (STEP); der Offline-Fortschritt benutzt dieselben Regeln.
##
## Materialfluss (alles in Einheiten, 1 Einheit Erz ergibt 1 Einheit Barren + Schlacke):
##   Vorkommen der Ebene --Hauer--> Haufen der Ebene --Loren--> Schachtfuss --Aufzug--> Lager
##   Lager --Trennanlage/Schmelzofen--> Lager --Händler--> Franken
## Jede Station hat eine Stufe (lvl) und Arbeiter (workers). Stufe 0 = noch nicht gebaut.

signal resources_changed
signal structure_changed      # Stufen, Arbeiter, Ebenen geändert -> Menüs neu aufbauen
signal progress_changed       # Ziele, Erfolge, Shop geändert
signal achievement_unlocked(id: String)
signal notify(text: String, kind: String)
signal game_reset

const SAVE_VERSION := 1
const STEP := 0.1
const PLANTS := ["aufzug", "trenn", "ofen", "haendler", "lager"]

var running := true            # false in Tests: dann wird advance() manuell aufgerufen
var res: Dictionary = {}       # franken, crystals
var items: Dictionary = {}     # Lager an der Oberfläche: id -> Menge
var shaft: Dictionary = {}     # Schachtfuss (wartet auf den Aufzug): id -> Menge
var levels: Array = []         # je Ebene: {deposit, buffer: {id: Menge}, hauer: {lvl, workers}, lore: {lvl, workers}}
var plants: Dictionary = {}    # aufzug, trenn, ofen, haendler, lager: {lvl, workers}
var keep: Dictionary = {}      # id -> true: der Händler verkauft diese Ware nicht
var stats: Dictionary = {}
var achievements: Dictionary = {}
var meta: Dictionary = {}      # Tagesaufträge, Tagesbelohnung, Woche, Einführung (scripts/core/meta.gd, intro.gd)
var boosts: Dictionary = {}    # Schübe: Ablaufzeiten, packs (scripts/core/boost.gd)
var cosmetics: Dictionary = {"owned": {"standard": true}, "skin": "standard"}
var store: Dictionary = {}     # Echtgeld-Käufe und Geschenkcodes (bleibt beim Löschen des Spielstands)
var seed_value := 0
var total_time := 0.0
var pay_speed := 1.0           # 1 = alle Löhne bezahlt; darunter arbeiten alle langsamer
var income := 0.0              # geglättetes Einkommen in Franken pro Sekunde
var flow: Dictionary = {}      # gemessener Durchsatz (Einheiten/s) je Station, nur für die Anzeige

var _acc := 0.0
var _signal_timer := 0.0
var _ach_timer := 0.0


func _process(delta: float) -> void:
	if running:
		advance(delta)


# =====================================================================
#  Neues Spiel
# =====================================================================

## wipe_meta: auch Ziele, Erfolge und Einführung zurücksetzen. Käufe (store, Skins) bleiben immer.
func new_game(wipe_meta: bool = true, fixed_seed: int = -1) -> void:
	var start: Dictionary = Data.balance.start
	res = {"franken": float(start.franken), "crystals": float(start.crystals)}
	items = {}
	shaft = {}
	levels = []
	keep = {}
	flow = {}
	pay_speed = 1.0
	income = 0.0
	total_time = 0.0
	plants = {}
	for id in PLANTS:
		var d := Data.station(id)
		var built := float(d.get("build", 0)) <= 0.0
		plants[id] = {"lvl": 1 if built else 0, "workers": int(d.get("workers_start", 0)) if built else 0}
	_add_level()
	if wipe_meta:
		stats = {}
		achievements = {}
		meta = {}
		boosts = {"packs": boosts.get("packs", {})}
	seed_value = fixed_seed if fixed_seed >= 0 else randi()
	game_reset.emit()
	_emit_all()


func _add_level() -> void:
	var i := levels.size()
	var d := Data.level_def(i)
	levels.append({"deposit": float(d.deposit), "buffer": {},
		"hauer": {"lvl": 1, "workers": int(Data.station("hauer").workers_start)},
		"lore": {"lvl": 1, "workers": int(Data.station("lore").workers_start)}})


func _emit_all() -> void:
	resources_changed.emit()
	structure_changed.emit()
	progress_changed.emit()


# =====================================================================
#  Stationen: Werte und Kosten
# =====================================================================

## Zustand einer Station. li = Ebene (nur hauer/lore), sonst -1.
func st(sid: String, li: int = -1) -> Dictionary:
	if li >= 0:
		return levels[li][sid]
	return plants.get(sid, {"lvl": 0, "workers": 0})


func lvl(sid: String, li: int = -1) -> int:
	return int(st(sid, li).get("lvl", 0))


func workers(sid: String, li: int = -1) -> int:
	return int(st(sid, li).get("workers", 0))


func built(sid: String) -> bool:
	return lvl(sid) > 0


func lvl_mult(sid: String, level: int) -> float:
	if level <= 0:
		return 0.0
	var d := Data.station(sid)
	var lin := 1.0 + float(d.get("rate_per_level", 0.1)) * float(level - 1)
	var ms := floori(float(level) / float(d.get("milestone_every", 25)))
	return lin * pow(float(d.get("milestone_mult", 1.5)), ms)


func _depth_pow(key: String, li: int) -> float:
	return pow(float(Data.stations_cfg.get(key, 1.0)), maxf(li, 0))


## Mögliche Leistung in Einheiten pro Sekunde (ohne Rücksicht auf Vorrat und Platz).
func rate(sid: String, li: int = -1) -> float:
	var d := Data.station(sid)
	var w := float(workers(sid, li))
	var l := lvl(sid, li)
	if w <= 0.0 or l <= 0:
		return 0.0
	var base := float(d.get("base_rate", 1.0))
	var boost := 1.0
	match sid:
		"hauer":
			base = float(Data.level_def(li).rate)
			boost = Boost.mine_mult()
		"lore":
			base *= float(Data.level_def(li).rate) / float(Data.level_def(0).rate)
			boost = Boost.transport_mult()
		"aufzug", "haendler":
			boost = Boost.transport_mult()
	return w * base * lvl_mult(sid, l) * boost * pay_speed


func max_workers(sid: String, li: int = -1) -> int:
	var d := Data.station(sid)
	if d.get("workers", true) == false:
		return 0
	var n := int(d.get("max_workers_base", 3)) + floori(float(lvl(sid, li)) / float(d.get("workers_every", 10)))
	return mini(n, int(d.get("max_workers", 30)))


func max_level() -> int:
	return int(Data.stations_cfg.get("max_level", 1000))


## Kosten der nächsten Ausbaustufe ({} = Maximum erreicht oder nicht gebaut).
func upgrade_cost(sid: String, li: int = -1) -> Dictionary:
	var l := lvl(sid, li)
	if l <= 0 or l >= max_level():
		return {}
	var d := Data.station(sid)
	var c := float(d.upgrade_base) * _depth_pow("depth_cost", li) * pow(float(l), float(d.upgrade_pow))
	return {"franken": ceilf(c)}


func hire_cost(sid: String, li: int = -1) -> Dictionary:
	var w := workers(sid, li)
	if lvl(sid, li) <= 0 or w >= max_workers(sid, li):
		return {}
	var d := Data.station(sid)
	var c := float(d.hire_base) * _depth_pow("depth_cost", li) * pow(float(maxi(w, 1)), float(d.hire_pow))
	return {"franken": ceilf(c)}


func build_cost(sid: String) -> Dictionary:
	if built(sid):
		return {}
	return {"franken": float(Data.station(sid).get("build", 0))}


func can_build(sid: String) -> bool:
	return not built(sid) and depth() >= int(Data.station(sid).get("needs_depth", 1))


## Lohn pro Sekunde einer Station (alle Arbeiter).
func wage(sid: String, li: int = -1) -> float:
	var d := Data.station(sid)
	var l := lvl(sid, li)
	if l <= 0:
		return 0.0
	return float(workers(sid, li)) * float(d.get("wage", 0.0)) * (1.0 + float(d.get("wage_per_level", 0.0)) * float(l - 1)) \
		* _depth_pow("depth_wage", li)


func wage_total() -> float:
	var w := 0.0
	for li in levels.size():
		w += wage("hauer", li) + wage("lore", li)
	for id in PLANTS:
		w += wage(id)
	return w


func lager_cap() -> float:
	return float(Data.station("lager").cap_base) * lvl_mult("lager", lvl("lager"))


func buffer_cap(li: int) -> float:
	return float(Data.station("hauer").buffer_base) * lvl_mult("hauer", lvl("hauer", li))


func shaft_cap() -> float:
	return float(Data.station("aufzug").buffer_base) * lvl_mult("aufzug", lvl("aufzug"))


func depth() -> int:
	return levels.size()


func next_level_cost() -> Dictionary:
	return {"franken": float(Data.level_def(levels.size()).unlock)}


func sell_price(id: String) -> float:
	return Data.item_price(id)


# =====================================================================
#  Geld
# =====================================================================

func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if float(res.get(k, 0.0)) + 0.0001 < float(cost[k]):
			return false
	return true


func pay(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for k in cost:
		res[k] = maxf(float(res.get(k, 0.0)) - float(cost[k]), 0.0)
	resources_changed.emit()
	return true


func add_franken(v: float) -> void:
	res["franken"] = float(res.get("franken", 0.0)) + v


func add_crystals(v: float) -> void:
	res["crystals"] = float(res.get("crystals", 0.0)) + v


func _stat_add(k: String, v: float) -> void:
	stats[k] = float(stats.get(k, 0.0)) + v


# =====================================================================
#  Simulation
# =====================================================================

func advance(delta: float) -> void:
	_acc += minf(delta, 1.0)
	while _acc >= STEP:
		_acc -= STEP
		_step(STEP, false)
	_signal_timer += delta
	if _signal_timer >= 0.2:
		_signal_timer = 0.0
		resources_changed.emit()


func _step(dt: float, offline: bool) -> void:
	total_time += dt
	_pay_wages(dt)
	_tick_hauer(dt)
	_tick_lore(dt)
	_tick_aufzug(dt)
	_tick_plant("trenn", dt)
	_tick_plant("ofen", dt)
	_tick_haendler(dt)
	if offline:
		return
	_ach_timer += dt
	if _ach_timer >= 2.0:
		_ach_timer = 0.0
		check_achievements()


func _measure(key: String, moved: float, dt: float) -> void:
	var a := 1.0 - exp(-dt / 2.0)
	flow[key] = lerpf(float(flow.get(key, 0.0)), moved / dt, a)


## Löhne: Reicht das Geld nicht, gibt es keine Schulden; alle arbeiten langsamer (balance.wages.min_speed).
func _pay_wages(dt: float) -> void:
	var due := wage_total() * dt
	var target := 1.0
	if due > 0.0:
		var have := float(res.get("franken", 0.0))
		var paid := minf(have, due)
		res["franken"] = have - paid
		target = maxf(float(Data.balance.wages.min_speed), paid / due)
	pay_speed = target if target >= pay_speed else lerpf(pay_speed, target, 1.0 - exp(-dt / 3.0))
	if target >= 0.999:
		pay_speed = minf(1.0, pay_speed + dt * 0.5)


func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k in d:
		s += float(d[k])
	return s


func _tick_hauer(dt: float) -> void:
	for li in levels.size():
		var L: Dictionary = levels[li]
		var dep := float(L.deposit)
		if dep <= 0.0:
			_measure("hauer:%d" % li, 0.0, dt)
			continue
		var room := maxf(buffer_cap(li) - _sum(L.buffer), 0.0)
		var amt := minf(minf(rate("hauer", li) * dt, room), dep)
		_measure("hauer:%d" % li, amt, dt)
		if amt <= 0.0:
			continue
		L.deposit = dep - amt
		var d := Data.level_def(li)
		var mix: Dictionary = d.get("mix", {})
		var parts := 1.0 + _sum(mix)
		var buf: Dictionary = L.buffer
		buf[str(d.res)] = float(buf.get(str(d.res), 0.0)) + amt / parts
		_stat_add("mined_" + str(d.res), amt / parts)
		for k in mix:
			buf[k] = float(buf.get(k, 0.0)) + amt * float(mix[k]) / parts
			_stat_add("mined_" + str(k), amt * float(mix[k]) / parts)
		_stat_add("mined_total", amt)
		if float(L.deposit) <= 0.0001:
			L.deposit = 0.0
			_stat_add("levels_depleted", 1)
			notify.emit("Ebene %d (%s) ist erschöpft. Grabe tiefer!" % [li + 1, Data.item_name(str(d.res))], "info")
			structure_changed.emit()


## Verschiebt bis zu amount Einheiten anteilig von src nach dst. room_fn(id) begrenzt pro Ware.
func _move(src: Dictionary, dst: Dictionary, amount: float, room_fn: Callable) -> float:
	var total := _sum(src)
	if total <= 0.0 or amount <= 0.0:
		return 0.0
	var f := minf(1.0, amount / total)
	var moved := 0.0
	for k in src.keys():
		var take := minf(float(src[k]) * f, room_fn.call(k))
		if take <= 0.0:
			continue
		src[k] = float(src[k]) - take
		if float(src[k]) <= 0.00001:
			src.erase(k)
		dst[k] = float(dst.get(k, 0.0)) + take
		moved += take
	return moved


func _tick_lore(dt: float) -> void:
	var room := maxf(shaft_cap() - _sum(shaft), 0.0)
	for li in levels.size():
		var amount := minf(rate("lore", li) * dt, room)
		var moved := _move(levels[li].buffer, shaft, amount, func(_k: String) -> float: return INF)
		room -= moved
		_measure("lore:%d" % li, moved, dt)


func _tick_aufzug(dt: float) -> void:
	var cap := lager_cap()
	var moved := _move(shaft, items, rate("aufzug") * dt,
		func(k: String) -> float: return maxf(cap - float(items.get(k, 0.0)), 0.0))
	_measure("aufzug", moved, dt)


## Trennanlage und Schmelzofen: Eingänge reihum, Ausgänge ins Lager (solange Platz ist).
func _tick_plant(sid: String, dt: float) -> void:
	if not built(sid):
		return
	var recipe: Dictionary = Data.recipes.get(sid, {})
	var cap := lager_cap()
	var inputs: Array = recipe.keys().filter(func(k: String) -> bool: return float(items.get(k, 0.0)) > 0.0)
	var budget := rate(sid) * dt
	var done := 0.0
	for i in inputs.size():
		var id: String = inputs[i]
		var share := budget / float(inputs.size() - i)
		var outs: Dictionary = recipe[id]
		var take := minf(share, float(items[id]))
		for o in outs:
			var room := maxf(cap - float(items.get(o, 0.0)), 0.0)
			take = minf(take, room / maxf(float(outs[o]), 0.0001))
		if take <= 0.0:
			continue
		items[id] = float(items[id]) - take
		for o in outs:
			items[o] = float(items.get(o, 0.0)) + take * float(outs[o])
			if sid == "ofen" and o != "schlacke":
				_stat_add("smelted_total", take * float(outs[o]))
		if sid == "trenn":
			_stat_add("separated_total", take)
		budget -= take
		done += take
	_measure(sid, done, dt)


func sellable(id: String) -> bool:
	return not keep.has(id) and float(items.get(id, 0.0)) > 0.0


func _tick_haendler(dt: float) -> void:
	var ids: Array = items.keys().filter(sellable)
	var amount := rate("haendler") * dt
	var total := 0.0
	for id in ids:
		total += float(items[id])
	var sold := 0.0
	var earned := 0.0
	if total > 0.0 and amount > 0.0:
		var f := minf(1.0, amount / total)
		for id in ids:
			var n := float(items[id]) * f
			items[id] = float(items[id]) - n
			sold += n
			earned += n * sell_price(id)
	if earned > 0.0:
		add_franken(earned)
		_stat_add("franken_earned", earned)
		_stat_add("sold_units", sold)
	_measure("haendler", sold, dt)
	var w := float(Data.balance.get("income_window", 30))
	income = lerpf(income, earned / dt, 1.0 - exp(-dt / w))


## Offline-Zeit nachrechnen (grössere Schritte, mit Obergrenze und Effizienz aus balance.json).
func simulate_offline(seconds: float) -> Dictionary:
	var cfg: Dictionary = Data.balance.offline
	var capped := minf(seconds, float(cfg.cap_hours) * 3600.0)
	var sim_time := capped * float(cfg.efficiency)
	var step := float(cfg.step)
	var before_fr := float(res.get("franken", 0.0))
	var before_mined := float(stats.get("mined_total", 0.0))
	var before_sold := float(stats.get("sold_units", 0.0))
	var keep_income := income
	var t := 0.0
	while t < sim_time:
		_step(minf(step, sim_time - t), true)
		t += step
	income = keep_income
	_emit_all()
	return {"seconds": seconds, "capped": capped,
		"franken": float(res.get("franken", 0.0)) - before_fr,
		"mined": float(stats.get("mined_total", 0.0)) - before_mined,
		"sold": float(stats.get("sold_units", 0.0)) - before_sold}


# =====================================================================
#  Engpass (für die Anzeige)
# =====================================================================

## Vergleicht die Stufen der Kette und meldet die langsamste:
## {id: "hauer"/"lore"/"aufzug"/"haendler"/"lager", text, level (bei lore: schwächste Ebene)}
func bottleneck() -> Dictionary:
	var mining := 0.0
	var transport := 0.0
	var worst_lore := -1
	var worst_gap := 0.0
	for li in levels.size():
		if float(levels[li].deposit) <= 0.0 and _sum(levels[li].buffer) <= 0.0:
			continue
		var h := rate("hauer", li) if float(levels[li].deposit) > 0.0 else 0.0
		var l := rate("lore", li)
		mining += h
		transport += minf(h, l) if h > 0.0 else minf(l, _sum(levels[li].buffer))
		if h - l > worst_gap:
			worst_gap = h - l
			worst_lore = li
	var stages := [["hauer", mining, "Hauer"], ["lore", transport, "Loren"],
		["aufzug", rate("aufzug"), "Aufzug"], ["haendler", rate("haendler"), "Händler"]]
	var best: Array = stages[0]
	for s in stages:
		if float(s[1]) < float(best[1]) - 0.0001:
			best = s
	for id in items:
		if keep.has(id) and float(items[id]) >= lager_cap() - 0.01:
			return {"id": "lager", "text": "Lager voll: %s" % Data.item_name(id), "level": -1}
	var txt := "Engpass: %s (%s/s)" % [best[2], Num.fmt(float(best[1]))]
	if best[0] == "hauer":
		txt = "Alles läuft. Mehr Hauer bringen mehr (%s/s)" % Num.fmt(float(best[1]))
	return {"id": best[0], "text": txt, "level": worst_lore if best[0] == "lore" else -1}


# =====================================================================
#  Aktionen des Spielers
# =====================================================================

func upgrade(sid: String, li: int = -1) -> bool:
	var cost := upgrade_cost(sid, li)
	if cost.is_empty() or not pay(cost):
		return false
	st(sid, li)["lvl"] = lvl(sid, li) + 1
	_stat_add("upgrade_levels", 1)
	structure_changed.emit()
	return true


## Mehrere Stufen auf einmal (so viele wie bezahlbar, höchstens n).
func upgrade_many(sid: String, li: int, n: int) -> int:
	var done := 0
	while done < n and upgrade(sid, li):
		done += 1
	return done


func hire(sid: String, li: int = -1) -> bool:
	var cost := hire_cost(sid, li)
	if cost.is_empty() or not pay(cost):
		return false
	st(sid, li)["workers"] = workers(sid, li) + 1
	_stat_add("workers_hired", 1)
	structure_changed.emit()
	return true


func build(sid: String) -> bool:
	if not can_build(sid):
		return false
	var cost := build_cost(sid)
	if not pay(cost):
		return false
	var d := Data.station(sid)
	plants[sid] = {"lvl": 1, "workers": int(d.get("workers_start", 1))}
	for input in Data.recipes.get(sid, {}):
		keep[input] = true   # Rohstoff für die Anlage behalten statt verkaufen
	stats["plant_" + sid] = 1.0
	notify.emit("%s gebaut!" % str(d.name), "good")
	structure_changed.emit()
	return true


func unlock_level() -> bool:
	if not pay(next_level_cost()):
		return false
	_add_level()
	var d := Data.level_def(levels.size() - 1)
	notify.emit("Ebene %d geöffnet: %s" % [levels.size(), Data.item_name(str(d.res))], "good")
	structure_changed.emit()
	check_achievements()
	return true


## Ganze Menge einer Ware sofort verkaufen (Knopf im Lager).
func sell_item(id: String) -> float:
	var n := float(items.get(id, 0.0))
	if n <= 0.0:
		return 0.0
	var v := n * sell_price(id)
	items[id] = 0.0
	add_franken(v)
	_stat_add("franken_earned", v)
	_stat_add("sold_units", n)
	_stat_add("manual_sells", 1)
	resources_changed.emit()
	return v


func set_keep(id: String, on: bool) -> void:
	if on:
		keep[id] = true
	else:
		keep.erase(id)
	progress_changed.emit()


# =====================================================================
#  Statistik und Erfolge
# =====================================================================

func stat_value(name: String) -> float:
	match name:
		"depth":
			return levels.size()
		"aufzug_level":
			return lvl("aufzug")
		"max_station_level":
			var m := 0
			for li in levels.size():
				m = maxi(m, maxi(lvl("hauer", li), lvl("lore", li)))
			for id in PLANTS:
				m = maxi(m, lvl(id))
			return m
	return float(stats.get(name, 0.0))


func check_achievements() -> void:
	for d in Data.achievements:
		if achievements.has(d.id):
			continue
		if stat_value(str(d.stat)) >= float(d.goal):
			achievements[d.id] = true
			add_crystals(float(d.crystals))
			notify.emit("Erfolg: %s (+%d Kristalle)" % [d.name, int(d.crystals)], "achievement")
			achievement_unlocked.emit(str(d.id))
			progress_changed.emit()


# =====================================================================
#  Speichern
# =====================================================================

func to_save() -> Dictionary:
	return {"version": SAVE_VERSION, "res": res, "items": items, "shaft": shaft, "levels": levels,
		"plants": plants, "keep": keep, "stats": stats, "achievements": achievements, "meta": meta,
		"boosts": boosts, "cosmetics": cosmetics, "store": store, "seed": seed_value,
		"total_time": total_time, "income": income, "pay_speed": pay_speed}


func from_save(d: Dictionary) -> void:
	new_game(true, int(d.get("seed", 0)))
	res = _floats(d.get("res", res))
	items = _floats(d.get("items", {}))
	shaft = _floats(d.get("shaft", {}))
	var lv: Array = d.get("levels", [])
	if not lv.is_empty():
		levels = []
		for L in lv:
			levels.append({"deposit": float(L.get("deposit", 0.0)), "buffer": _floats(L.get("buffer", {})),
				"hauer": _ints(L.get("hauer", {"lvl": 1, "workers": 1})),
				"lore": _ints(L.get("lore", {"lvl": 1, "workers": 1}))})
	for id in PLANTS:
		if d.get("plants", {}).has(id):
			plants[id] = _ints(d.plants[id])
	keep = d.get("keep", {})
	stats = _floats(d.get("stats", {}))
	achievements = d.get("achievements", {})
	meta = d.get("meta", {})
	boosts = d.get("boosts", {})
	cosmetics = d.get("cosmetics", cosmetics)
	store = d.get("store", {})
	total_time = float(d.get("total_time", 0.0))
	income = float(d.get("income", 0.0))
	pay_speed = float(d.get("pay_speed", 1.0))
	_emit_all()


func _floats(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[k] = float(src[k])
	return out


func _ints(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[k] = int(src[k])
	return out
