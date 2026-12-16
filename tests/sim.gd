extends Node
## Balancing-Simulation ohne Fenster: ein einfacher Bot spielt 2 Stunden und meldet den Stand.
## godot --headless --path . res://tests/sim.tscn
## Strategie: neue Ebene öffnen, wenn bezahlbar; Anlagen bauen; sonst den Engpass ausbauen.

const REPORT_MIN := [1, 2, 5, 10, 15, 20, 30, 45, 60, 90, 120]
var gs


func _ready() -> void:
	SaveManager.enabled = false
	gs = GameState
	gs.running = false
	gs.new_game(true, 7)
	var t := 0.0
	var ri := 0
	var actions := 0
	print("min | Ebene | Franken | Einkommen/s | Lohn/s | Stufen | Arbeiter | Engpass")
	while ri < REPORT_MIN.size():
		for i in 10:
			gs.advance(0.1)
		t += 1.0
		actions += _bot()
		if t >= REPORT_MIN[ri] * 60.0:
			print("%3d | %5d | %7s | %11s | %6s | %6d | %8d | %s" % [REPORT_MIN[ri], gs.depth(), Num.fmt(gs.res.franken),
				Num.fmt(gs.income), Num.fmt(gs.wage_total()), int(gs.stat_value("upgrade_levels")),
				int(gs.stat_value("workers_hired")), gs.bottleneck().text])
			ri += 1
			if OS.get_cmdline_user_args().has("--detail"):
				print("    items=", gs.items, " shaft=", gs.shaft, " plants=", gs.plants, " keep=", gs.keep, " pay=", gs.pay_speed)
	print("Erreichte Ebene nach 2 h: %d, Aktionen: %d, Erfolge: %d" % [gs.depth(), actions, gs.achievements.size()])
	var dep := []
	for li in gs.depth():
		dep.append("%d:%s" % [li + 1, Num.fmt(gs.levels[li].deposit)])
	print("Vorkommen: ", " ".join(dep))
	# Offline 8 h
	var before: float = gs.res.franken
	var rep: Dictionary = gs.simulate_offline(8 * 3600.0)
	print("Offline 8 h: +%s Fr. (Einkommen vorher %s/s), abgebaut %s" % [Num.fmt(rep.franken), Num.fmt(gs.income), Num.fmt(rep.mined)])
	get_tree().quit()


func _try(cost: Dictionary, f: Callable) -> int:
	if cost.is_empty() or not gs.can_afford(cost):
		return 0
	return 1 if f.call() else 0


func _bot() -> int:
	var n := 0
	if gs.can_afford(gs.next_level_cost()):
		return 1 if gs.unlock_level() else 0
	# Sparen, wenn die nächste Ebene in wenigen Minuten bezahlbar ist
	if float(gs.next_level_cost().franken) < gs.income * 180.0:
		return 0
	for p in ["trenn", "ofen"]:
		if gs.can_build(p) and gs.can_afford(gs.build_cost(p)):
			return 1 if gs.build(p) else 0
	var b: Dictionary = gs.bottleneck()
	var opts := []   # [kosten, callable]
	match str(b.id):
		"hauer":
			for li in gs.depth():
				if float(gs.levels[li].deposit) > 0.0:
					_add_opts(opts, "hauer", li)
		"lore":
			for li in gs.depth():
				if gs.rate("lore", li) < gs.rate("hauer", li) or li == int(b.level):
					_add_opts(opts, "lore", li)
		"lager":
			var c: Dictionary = gs.upgrade_cost("lager")
			if not c.is_empty():
				opts.append([float(c.franken), func() -> bool: return gs.upgrade("lager")])
		_:
			_add_opts(opts, str(b.id), -1)
	if gs.built("trenn") and gs.rate("trenn") < gs.rate("aufzug") * 0.3:
		_add_opts(opts, "trenn", -1)
	if gs.built("ofen") and gs.rate("ofen") < gs.rate("aufzug") * 0.3:
		_add_opts(opts, "ofen", -1)
	opts.sort_custom(func(a, c) -> bool: return a[0] < c[0])
	for o in opts:
		if gs.res.franken >= o[0]:
			n += 1 if o[1].call() else 0
			break
	return n


func _add_opts(opts: Array, sid: String, li: int) -> void:
	var u: Dictionary = gs.upgrade_cost(sid, li)
	if not u.is_empty():
		opts.append([float(u.franken), func() -> bool: return gs.upgrade(sid, li)])
	var h: Dictionary = gs.hire_cost(sid, li)
	if not h.is_empty():
		opts.append([float(h.franken), func() -> bool: return gs.hire(sid, li)])
