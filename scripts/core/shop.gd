class_name Shop
extends RefCounted
## Skins: EINZIGE Stelle für Kauf und Anwenden von Skins (data/cosmetics.json).
## Skins sind rein optisch und nur mit Echtgeld (scripts/core/store.gd) oder Geschenkcode erhältlich.
## Jeder Kauf mit Echtgeld gibt zusätzlich den «Dank des Entwicklers» (Boost).


static func items() -> Array:
	return Data.cosmetics


static func price_text(id: String) -> String:
	var pid := Store.skin_product(id)
	if pid != "":
		return Store.price_text(pid)
	return "Gratis"


static func is_owned(id: String) -> bool:
	var d := Data.cosmetic(id)
	return bool(d.get("owned_from_start", false)) or GameState.cosmetics.get("owned", {}).has(id)


static func current() -> String:
	var id := str(GameState.cosmetics.get("skin", "standard"))
	return id if is_owned(id) else "standard"


static func color(key: String) -> Color:
	return Color(str(Data.cosmetic(current()).get(key, "#cccccc")))


## Kauf starten. Freischaltung erst nach Bestätigung durch den Store (Testmodus sofort).
static func purchase(id: String) -> void:
	var pid := Store.skin_product(id)
	if Data.cosmetic(id).is_empty() or is_owned(id):
		return
	if pid != "" and Store.current_mode() != "disabled":
		Store.buy(pid)
	elif OS.is_debug_build():
		_grant(id)


static func _grant(id: String) -> void:
	var owned: Dictionary = GameState.cosmetics.get("owned", {})
	owned[id] = true
	GameState.cosmetics["owned"] = owned
	GameState.progress_changed.emit()
	SaveManager.save_game()


static func apply(id: String) -> bool:
	if not is_owned(id):
		return false
	GameState.cosmetics["skin"] = id
	GameState.progress_changed.emit()
	SaveManager.save_game()
	return true
