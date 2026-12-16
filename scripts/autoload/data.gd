extends Node
## Data (Autoload): lädt alle Spieldaten aus res://data/*.json.
## Nichts davon ist im Code hartkodiert – Balancing passiert in den JSON-Dateien.

var balance: Dictionary = {}
var items: Dictionary = {}          # id -> Ware (resources.json items + currencies)
var item_ids: Array[String] = []    # nur Waren (ohne Währungen), in Anzeige-Reihenfolge
var recipes: Dictionary = {}        # station -> {eingang: {ausgang: anteil}}
var levels_cfg: Dictionary = {}
var stations_cfg: Dictionary = {}
var stations: Dictionary = {}       # id -> Station
var station_ids: Array[String] = []
var achievements: Array = []
var meta: Dictionary = {}
var boosts: Dictionary = {}
var cosmetics: Array = []
var intro: Dictionary = {}
var _level_cache: Array = []


func _init() -> void:
	balance = _load("balance")
	var r := _load("resources")
	for d in r.get("items", []):
		items[d.id] = d
		item_ids.append(str(d.id))
	for d in r.get("currencies", []):
		d["kind"] = "currency"
		items[d.id] = d
	recipes = _load("recipes")
	recipes.erase("_info")
	levels_cfg = _load("levels")
	stations_cfg = _load("stations")
	for d in stations_cfg.get("stations", []):
		stations[d.id] = d
		station_ids.append(str(d.id))
	achievements = _load("achievements").get("achievements", [])
	meta = _load("meta")
	boosts = _load("boosts")
	cosmetics = _load("cosmetics").get("items", [])
	intro = _load("intro")


func _load(file_name: String) -> Dictionary:
	var path := "res://data/%s.json" % file_name
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Datei fehlt: " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Ungültiges JSON: " + path)
		return {}
	return d


func item_name(id: String) -> String:
	return str(items.get(id, {}).get("name", id))


func item_short(id: String) -> String:
	return str(items.get(id, {}).get("short", item_name(id)))


func item_color(id: String) -> Color:
	return Color(str(items.get(id, {}).get("color", "#cccccc")))


func item_price(id: String) -> float:
	return float(items.get(id, {}).get("price", 0.0))


func station(id: String) -> Dictionary:
	return stations.get(id, {})


func cosmetic(id: String) -> Dictionary:
	for d in cosmetics:
		if str(d.id) == id:
			return d
	return {}


## Definition der Ebene i (0 = oberste). Nach der festen Liste nach Regeln erzeugt.
func level_def(i: int) -> Dictionary:
	var fixed: Array = levels_cfg.get("levels", [])
	if i < fixed.size():
		return fixed[i]
	while _level_cache.size() <= i - fixed.size():
		var k := fixed.size() + _level_cache.size()
		var g: Dictionary = levels_cfg.generated
		var prev: Dictionary = level_def(k - 1)
		var cyc: Array = g.cycle
		var res := str(cyc[(k - fixed.size()) % cyc.size()])
		var same_before: Dictionary = {}
		for j in range(k - 1, -1, -1):
			if str(level_def(j).res) == res:
				same_before = level_def(j)
				break
		var dep := float(same_before.get("deposit", prev.deposit)) * pow(float(g.deposit_growth), float(k - fixed.size() + 1))
		var mix := {}
		mix[str(prev.res)] = float(g.mix_prev)
		_level_cache.append({"res": res, "deposit": roundf(dep),
			"rate": float(same_before.get("rate", prev.rate)) * float(g.rate_mult),
			"unlock": roundf(float(prev.unlock) * float(g.unlock_growth)), "mix": mix, "generated": true})
	return _level_cache[i - fixed.size()]
