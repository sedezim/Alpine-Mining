extends Node
## Rauchtest: Logik, Speichern, Offline, Codes, Aufträge, Shop und alle Menüs.
## godot --headless --path . res://tests/smoke.tscn
## Mit Fenster (ohne --headless) entstehen Bildschirmfotos in user://shots/.

var _fails := 0
var main: Control


func _ok(name: String, cond: bool, info = "") -> void:
	print("%s  %s  %s" % ["OK  " if cond else "FEHL", name, str(info)])
	if not cond:
		_fails += 1


func _ready() -> void:
	SaveManager.enabled = false
	var gs := GameState
	gs.running = false
	gs.new_game(true, 1234)
	gs.cosmetics = {"owned": {"standard": true}, "skin": "standard"}
	gs.store = {}
	_ok("Start: 1 Ebene, Franken", gs.depth() == 1 and float(gs.res.franken) > 0.0, gs.res)
	for i in 600:
		gs.advance(0.1)
	_ok("Nach 60 s verdient", gs.stat_value("franken_earned") > 10.0, gs.stat_value("franken_earned"))
	_ok("Erde abgebaut", gs.stat_value("mined_erde") > 10.0, gs.stat_value("mined_erde"))
	gs.add_franken(1e6)
	_ok("Ausbauen", gs.upgrade("hauer", 0) and gs.lvl("hauer", 0) == 2)
	_ok("Anheuern", gs.hire("hauer", 0) and gs.workers("hauer", 0) == 2)
	_ok("Ebene 2 öffnen", gs.unlock_level() and gs.depth() == 2)
	_ok("Trennanlage bauen", gs.build("trenn") and gs.keep.has("erde"))
	_ok("Ofen erst ab Ebene 8", not gs.can_build("ofen"))
	for i in 1200:
		gs.advance(0.1)
	_ok("Trennanlage arbeitet", gs.stat_value("separated_total") > 1.0, gs.stat_value("separated_total"))
	_ok("Humus im Lager oder verkauft", gs.stat_value("sold_units") > 0.0)
	var r: Dictionary = gs.bottleneck()
	_ok("Engpass-Text", str(r.text) != "", r.text)
	# Löhne ohne Geld: keine Schulden, langsamer
	gs.res.franken = 0.0
	for i in 50:
		gs.advance(0.1)
	_ok("Keine Schulden", float(gs.res.franken) >= 0.0)
	# Speichern und laden
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save()))
	var depth := gs.depth()
	var lv := gs.lvl("hauer", 0)
	gs.new_game(true)
	gs.from_save(snap)
	_ok("Laden: Ebenen und Stufen", gs.depth() == depth and gs.lvl("hauer", 0) == lv and gs.built("trenn"))
	# Offline
	gs.add_franken(100)
	var rep := gs.simulate_offline(3600)
	_ok("Offline 1 h bringt Franken", float(rep.franken) > 0.0, rep)
	var rep2 := gs.simulate_offline(48 * 3600)
	_ok("Offline begrenzt auf 8 h", float(rep2.capped) == 8 * 3600.0)
	# Geschenkcodes
	var code := GiftCode.make(0, 25, 1)
	var cr: float = gs.res.crystals
	_ok("Code: 25 Kristalle", GiftCode.redeem(code).ok and float(gs.res.crystals) == cr + 25.0, code)
	_ok("Code nur einmal", not GiftCode.redeem(code).ok)
	_ok("Code: Skin", GiftCode.redeem(GiftCode.make(2, 0, 2)).ok and Shop.is_owned("messing"))
	_ok("Falscher Code", not GiftCode.parse("ABCD-EFGH-JKMN-PQRS").ok)
	# Aufträge, Tagesbelohnung, Woche
	Meta.update()
	_ok("Tagesaufträge erstellt", Meta.quests().size() >= 7, Meta.quests().size())
	_ok("Wochenaufgabe", not Meta.weekly().is_empty())
	_ok("Tagesbelohnung abholbar", Meta.login_available())
	_ok("Tagesbelohnung abholen", Meta.open_login_chest() != "" and not Meta.login_available())
	var q: Dictionary = Meta.quests()[0]
	gs.stats[str(q.stat)] = float(q.start) + float(q.goal)
	_ok("Auftrag abholen", Meta.claim(q) != "" and bool(q.claimed))
	# Schübe und Shop
	gs.add_crystals(400)
	var before := gs.rate("hauer", 0)
	_ok("Abbau-Schub", Boost.buy_timed("mine", 0) and gs.rate("hauer", 0) > before * 1.4)
	_ok("Paket mit Kristallen", Boost.buy_pack("pack_mine10") or Boost.has_pack("pack_mine10"))
	# Einführung
	Intro.state()["step"] = 0
	_ok("Einführung Schritt 1 erfüllt", Intro.can_claim())
	_ok("Einführung abholen", Intro.claim() != "" and Intro.index() == 1)
	# Erfolge
	gs.check_achievements()
	_ok("Erfolge freigeschaltet", gs.achievements.size() > 0, gs.achievements.keys())
	# Regelbasierte Ebenen
	var d20 := Data.level_def(20)
	_ok("Ebene 21 nach Regeln", str(d20.res) != "" and float(d20.unlock) > float(Data.level_def(13).unlock), d20)
	# Menüs
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	for t in ["mine", "lager", "ziele", "shop", "mehr"]:
		main.select_tab(t)
		await get_tree().process_frame
		_ok("Menü %s" % t, main.panels[t].get_child_count() > 2, main.panels[t].get_child_count())
		await _shot(t)
	main.select_station("level", 0)
	await get_tree().process_frame
	_ok("Ebene gewählt", main.panels["mine"].get_child_count() > 3)
	await _shot("ebene1")
	main.select_station("trenn", -1)
	await _shot("trenn")
	main.select_station("", -1)
	print("\n%s: %d Fehler" % ["BESTANDEN" if _fails == 0 else "FEHLGESCHLAGEN", _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 4:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)
