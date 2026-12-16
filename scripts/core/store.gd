class_name Store
extends Node
## Ingame-Shop mit echtem Geld (Google Play Billing). EINZIGE Stelle für echte Käufe.
## Übernommen aus Ahnen Insel (ohne Steam). Skins laufen über scripts/core/shop.gd,
## dauerhafte Pakete über scripts/core/boost.gd.
##
## Ablauf (Android mit Plugin addons/GodotGooglePlayBilling, kommt in Meilenstein 3):
##   start() -> Verbindung -> Produkte laden (Preise vom Store) + Käufe wiederherstellen
##   buy(id) -> Google-Kaufdialog -> on_purchase_updated -> gutschreiben ->
##   Verbrauchsgut: consume_purchase  |  Einmalkauf: acknowledge_purchase
## Gutschrift ist idempotent (Kauf-Token wird gespeichert).
##
## Modi:  "play"     = Plugin vorhanden (Android-Build mit Plugin)
##        "test"     = kein Plugin, Debug-Build/Editor: Testkäufe ohne Bezahlung
##        "disabled" = kein Plugin, Release-Build: Shop ausgegraut

# Produkt-IDs: genau so in der Google Play Console anlegen ("In-App-Produkte").
const SKIN_ROT := "skin_rotkaeppli"
const SKIN_MESSING := "skin_messing"
const SKIN_NACHT := "skin_nacht"
const PACK_MINE10 := "pack_mine10"
const PRODUCT_SUPPORTER := "supporter_pack"
const PRODUCT_CRYSTALS_S := "crystals_small"
const PRODUCT_CRYSTALS_M := "crystals_medium"
const PRODUCT_CRYSTALS_L := "crystals_large"
const PRODUCT_CRYSTALS_XL := "crystals_xl"

## Inhalt der Produkte. price = Anzeige, solange der Store keinen echten Preis geliefert hat.
const PRODUCTS := {
	SKIN_ROT: {"consumable": false, "skin": "rotkaeppli", "name": "Skin Rote Zipfelmützen", "price": "2.00 CHF"},
	SKIN_MESSING: {"consumable": false, "skin": "messing", "name": "Skin Messing-Loren", "price": "2.00 CHF"},
	SKIN_NACHT: {"consumable": false, "skin": "nacht", "name": "Skin Grubenlicht", "price": "2.00 CHF"},
	PACK_MINE10: {"consumable": false, "pack": "pack_mine10", "name": "Abbau-Paket", "price": "3.00 CHF",
		"desc": "Dauerhaft +10 % Abbaurate"},
	PRODUCT_CRYSTALS_S: {"consumable": true, "name": "Kristallbeutel", "price": "1.00 CHF", "desc": "25 Bergkristalle", "crystals": 25},
	PRODUCT_CRYSTALS_M: {"consumable": true, "name": "Kristallkiste", "price": "3.00 CHF", "desc": "85 Bergkristalle", "crystals": 85},
	PRODUCT_CRYSTALS_L: {"consumable": true, "name": "Kristalltruhe", "price": "5.00 CHF", "desc": "160 Bergkristalle", "crystals": 160},
	PRODUCT_CRYSTALS_XL: {"consumable": true, "name": "Kristallschatz", "price": "10.00 CHF", "desc": "350 Bergkristalle", "crystals": 350},
	PRODUCT_SUPPORTER: {"consumable": false, "name": "Unterstützer-Paket", "price": "5.00 CHF",
		"desc": "Einmalig: 200 Bergkristalle und ein grosses Dankeschön.", "crystals": 200},
}

const ACTIVE := [SKIN_ROT, SKIN_MESSING, SKIN_NACHT, PACK_MINE10,
	PRODUCT_CRYSTALS_S, PRODUCT_CRYSTALS_M, PRODUCT_CRYSTALS_L, PRODUCT_CRYSTALS_XL, PRODUCT_SUPPORTER]

const BILLING_SCRIPT := "res://addons/GodotGooglePlayBilling/BillingClient.gd"
const PLUGIN_SINGLETON := "GodotGooglePlayBilling"
const RC_OK := 0
const RC_USER_CANCELED := 1
const RC_ITEM_ALREADY_OWNED := 7
const STATE_PURCHASED := 1
const STATE_PENDING := 2

signal changed

static var inst: Store

var mode := "disabled"
var status := ""
var prices: Dictionary = {}
var _billing: Node = null
var _restore_manual := false


static func start(parent: Node, force_mode: String = "") -> Store:
	if is_instance_valid(inst):
		return inst
	inst = Store.new()
	inst.name = "Store"
	inst._choose_mode(force_mode)
	parent.add_child(inst)
	return inst


static func skin_product(skin_id: String) -> String:
	for id in ACTIVE:
		if str(PRODUCTS[id].get("skin", "")) == skin_id:
			return id
	return ""


## Kristall-Pakete und Unterstützer (Skins und Pakete stehen in eigenen Abschnitten).
static func crystal_ids() -> Array:
	return ACTIVE.filter(func(id: String) -> bool: return not PRODUCTS[id].has("skin") and not PRODUCTS[id].has("pack"))


static func def(id: String) -> Dictionary:
	return PRODUCTS.get(id, {})


static func current_mode() -> String:
	return inst.mode if is_instance_valid(inst) else "disabled"


static func available() -> bool:
	if not is_instance_valid(inst):
		return false
	if inst.mode == "test":
		return true
	return inst.mode == "play" and inst._billing != null and inst._billing.is_ready()


static func price_text(id: String) -> String:
	if is_instance_valid(inst) and inst.prices.has(id):
		return str(inst.prices[id])
	return str(def(id).get("price", ""))


static func is_owned(id: String) -> bool:
	return bool(GameState.store.get("owned", {}).get(id, false))


static func status_text() -> String:
	return inst.status if is_instance_valid(inst) else "Shop nicht verfügbar."


static func buy(id: String) -> void:
	if not is_instance_valid(inst) or def(id).is_empty():
		return
	if not bool(def(id).consumable) and is_owned(id):
		GameState.notify.emit("Schon gekauft – danke!", "good")
		return
	inst._buy(id)


static func restore() -> void:
	if is_instance_valid(inst):
		inst._restore(true)


# =====================================================================
#  Intern
# =====================================================================

func _choose_mode(force_mode: String) -> void:
	if force_mode != "":
		mode = force_mode
	elif Engine.has_singleton(PLUGIN_SINGLETON) and ResourceLoader.exists(BILLING_SCRIPT):
		mode = "play"
	elif OS.is_debug_build():
		mode = "test"
	else:
		mode = "disabled"


func _ready() -> void:
	match mode:
		"play":
			_billing = (load(BILLING_SCRIPT) as GDScript).new()
			_billing.name = "BillingClient"
			add_child(_billing)
			_billing.connected.connect(_on_connected)
			_billing.disconnected.connect(_on_disconnected)
			_billing.connect_error.connect(_on_connect_error)
			_billing.query_product_details_response.connect(_on_product_details)
			_billing.query_purchases_response.connect(_on_purchases_response)
			_billing.on_purchase_updated.connect(_on_purchase_updated)
			_billing.consume_purchase_response.connect(_on_consumed)
			_billing.acknowledge_purchase_response.connect(_on_acknowledged)
			status = "Verbinde mit Google Play …"
			_billing.start_connection()
		"test":
			status = "Testmodus: Käufe sind gratis und nur zum Ausprobieren."
		_:
			status = "Der Shop ist in dieser Version nicht verfügbar."


func _set_status(t: String) -> void:
	status = t
	changed.emit()


func _on_connected() -> void:
	_set_status("Verbunden mit Google Play.")
	_billing.query_product_details(PackedStringArray(ACTIVE), 0)
	_restore(false)


func _on_disconnected() -> void:
	_set_status("Verbindung zu Google Play getrennt – neuer Versuch …")
	get_tree().create_timer(10.0).timeout.connect(func() -> void:
		if _billing and not _billing.is_ready():
			_billing.start_connection())


func _on_connect_error(code: int, msg: String) -> void:
	_set_status("Google Play nicht erreichbar (Fehler %d)." % code)
	push_warning("Store connect_error %d: %s" % [code, msg])


func _on_product_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != RC_OK:
		return
	for p in r.get("product_details", []):
		var offers: Array = p.get("one_time_purchase_offer_details_list", [])
		if not offers.is_empty():
			prices[str(p.product_id)] = str(offers[0].get("formatted_price", ""))
	changed.emit()


func _restore(manual: bool) -> void:
	if mode == "test":
		if manual:
			GameState.notify.emit("Testmodus: nichts wiederherzustellen.", "good")
		return
	if not available():
		if manual:
			GameState.notify.emit("Google Play ist gerade nicht erreichbar.", "bad")
		return
	_restore_manual = manual
	_billing.query_purchases(0)


func _on_purchases_response(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != RC_OK:
		if _restore_manual:
			GameState.notify.emit("Wiederherstellen fehlgeschlagen.", "bad")
		return
	var purchases: Array = r.get("purchases", [])
	for p in purchases:
		_handle_purchase(p)
	if _restore_manual:
		GameState.notify.emit("Käufe geprüft (%d gefunden)." % purchases.size(), "good")
	_restore_manual = false
	changed.emit()


func _buy(id: String) -> void:
	if mode == "test":
		_handle_purchase({"product_ids": [id], "purchase_state": STATE_PURCHASED,
			"purchase_token": "test-%s-%d" % [id, Time.get_ticks_usec()], "is_acknowledged": true})
		return
	if not available():
		GameState.notify.emit("Der Shop ist gerade nicht verfügbar.", "bad")
		return
	var r: Dictionary = _billing.purchase(id)
	var code := int(r.get("response_code", -1))
	if code == RC_ITEM_ALREADY_OWNED:
		_restore(false)
	elif code != RC_OK:
		GameState.notify.emit("Kauf konnte nicht gestartet werden (%d)." % code, "bad")


func _on_purchase_updated(r: Dictionary) -> void:
	var code := int(r.get("response_code", -1))
	if code == RC_OK:
		for p in r.get("purchases", []):
			_handle_purchase(p)
	elif code == RC_USER_CANCELED:
		GameState.notify.emit("Kauf abgebrochen.", "bad")
	elif code == RC_ITEM_ALREADY_OWNED:
		_restore(false)
	else:
		GameState.notify.emit("Kauf fehlgeschlagen (%d)." % code, "bad")
	changed.emit()


func _handle_purchase(p: Dictionary) -> void:
	var token := str(p.get("purchase_token", ""))
	var state := int(p.get("purchase_state", 0))
	if state == STATE_PENDING:
		GameState.notify.emit("Zahlung ausstehend – die Belohnung kommt, sobald sie bestätigt ist.", "good")
		return
	if state != STATE_PURCHASED or token == "":
		return
	for pid in p.get("product_ids", []):
		var id := str(pid)
		if def(id).is_empty():
			continue
		_grant(id, token)
		if mode == "play":
			if bool(def(id).consumable):
				_billing.consume_purchase(token)
			elif not bool(p.get("is_acknowledged", false)):
				_billing.acknowledge_purchase(token)
	changed.emit()


## Gutschrift, höchstens einmal pro Kauf-Token. Wird sofort gespeichert.
func _grant(id: String, token: String) -> void:
	var st: Dictionary = GameState.store
	var tokens: Dictionary = st.get("tokens", {})
	var d := def(id)
	if d.has("skin"):
		Shop._grant(str(d.skin))   # stellt den Skin auch nach gelöschtem Spielstand wieder her
	if d.has("pack"):
		Boost.grant_pack(str(d.pack))
	if tokens.has(token) or (not bool(d.consumable) and is_owned(id)):
		return
	tokens[token] = id
	st["tokens"] = tokens
	if not bool(d.consumable):
		var owned: Dictionary = st.get("owned", {})
		owned[id] = true
		st["owned"] = owned
	if d.has("skin"):
		Boost.grant_developer()
	var cr := float(d.get("crystals", 0))
	if cr > 0.0:
		GameState.add_crystals(cr)
		st["paid_crystals"] = float(st.get("paid_crystals", 0.0)) + cr
	GameState.store = st
	GameState._stat_add("store_purchases", 1)
	GameState.resources_changed.emit()
	GameState.progress_changed.emit()
	GameState.notify.emit("Danke! %s erhalten%s." % [d.name, (" (+%d Kristalle)" % int(cr)) if cr > 0.0 else ""], "achievement")
	SaveManager.save_game()


func _on_consumed(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != RC_OK:
		push_warning("Store consume: " + str(r.get("debug_message", "")))


func _on_acknowledged(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != RC_OK:
		push_warning("Store acknowledge: " + str(r.get("debug_message", "")))
