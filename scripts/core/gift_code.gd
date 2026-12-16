class_name GiftCode
extends RefCounted
## Geschenkcodes (Kristalle oder ein Skin), komplett offline geprüft – kein Server, keine Daten.
## Übernommen aus Ahnen Insel, mit EIGENEM Schlüssel (Ahnen-Insel-Codes gelten hier nicht).
##
## Aufbau: 16 Zeichen Crockford-Base32 (XXXX-XXXX-XXXX-XXXX) = 80 Bit:
##   6 Byte Inhalt (mit _mask() verschleiert):  Art (4 Bit) | Menge (12 Bit) | Nummer (20 Bit) | Ablauftag (12 Bit)
##   4 Byte Siegel:  die ersten 4 Byte von HMAC-SHA256(SECRET, Inhalt)
## Art: 0 = Bergkristalle (Menge 1–4095), 1 = Skin Rote Zipfelmützen, 2 = Messing-Loren, 3 = Grubenlicht.
## Ablauftag: Tage seit 1.1.2026 (letzter gültiger Tag), 0 = läuft nie ab.
## Jeder Code ist pro Spielstand einmal einlösbar (GameState.store.codes, bleibt beim Löschen des Spielstands).
## Codes erzeugen: godot --headless --path . res://tests/code_tool.tscn -- <art> <menge> <nummer> [ablauftag]

const SECRET := "9e338ddb4f05db14f41284e949d8fba757d17866dd9d5acc44e1d1f8994eed43"
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const EPOCH := "2026-01-01"
const SKINS := {1: "rotkaeppli", 2: "messing", 3: "nacht"}
const SKIN_NAMES := {1: "Skin Rote Zipfelmützen", 2: "Skin Messing-Loren", 3: "Skin Grubenlicht"}


## Eingabe aufräumen: Grossbuchstaben, ohne Leer-/Bindestriche, O->0, I/L->1.
static func normalize(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		match ch:
			"O":
				out += "0"
			"I", "L":
				out += "1"
			_:
				if ALPHABET.contains(ch):
					out += ch
	return out


## Prüft einen Code. Ergebnis: {ok, error, kind, amount, serial, expiry, key, name}.
static func parse(text: String, today_unix: int = -1) -> Dictionary:
	var s := normalize(text)
	if s.length() != 16:
		return {"ok": false, "error": "Der Code hat 16 Zeichen (XXXX-XXXX-XXXX-XXXX)."}
	var bytes := _decode(s)
	var k := _mask(bytes.slice(6, 10))
	var payload := PackedByteArray()
	for i in 6:
		payload.append(bytes[i] ^ k[i])
	var mac := _mac(payload)
	if bytes.slice(6, 10) != mac.slice(0, 4):
		return {"ok": false, "error": "Dieser Code ist ungültig. Bitte Tippfehler prüfen."}
	var kind := int(payload[0]) >> 4
	var amount := ((int(payload[0]) & 15) << 8) | int(payload[1])
	var serial := (int(payload[2]) << 12) | (int(payload[3]) << 4) | (int(payload[4]) >> 4)
	var expiry := ((int(payload[4]) & 15) << 8) | int(payload[5])
	var r := {"ok": true, "error": "", "kind": kind, "amount": amount, "serial": serial,
		"expiry": expiry, "key": payload.hex_encode()}
	if kind == 0:
		if amount <= 0:
			return {"ok": false, "error": "Dieser Code ist ungültig."}
		r["name"] = "%d Bergkristalle" % amount
	elif SKINS.has(kind):
		r["name"] = SKIN_NAMES[kind]
	else:
		return {"ok": false, "error": "Dieser Code braucht eine neuere Version von Alpine Mining."}
	if expiry > 0:
		var now := today_unix if today_unix >= 0 else int(Time.get_unix_time_from_system())
		var day := (now - int(Time.get_unix_time_from_datetime_string(EPOCH))) / 86400
		if day > expiry:
			r["ok"] = false
			r["error"] = "Dieser Code ist abgelaufen."
	return r


static func used(key: String) -> bool:
	return (GameState.store.get("codes", {}) as Dictionary).has(key)


## Code einlösen. Gibt eine Meldung zurück und meldet sie im Spiel.
static func redeem(text: String) -> Dictionary:
	var r := parse(text)
	if not r.ok:
		GameState.notify.emit(r.error, "bad")
		return r
	if used(r.key):
		r["ok"] = false
		r["error"] = "Diesen Code hast du schon eingelöst."
		GameState.notify.emit(r.error, "bad")
		return r
	var kind := int(r.kind)
	if SKINS.has(kind) and Shop.is_owned(SKINS[kind]):
		r["ok"] = false
		r["error"] = "Der %s gehört dir schon – der Code bleibt unbenutzt, gib ihn weiter!" % SKIN_NAMES[kind]
		GameState.notify.emit(r.error, "bad")
		return r
	var st: Dictionary = GameState.store
	var codes: Dictionary = st.get("codes", {})
	codes[r.key] = Meta.today()
	st["codes"] = codes
	if kind == 0:
		var cr := float(r.amount)
		GameState.add_crystals(cr)
		st["paid_crystals"] = float(st.get("paid_crystals", 0.0)) + cr
		GameState._stat_add("gift_crystals", cr)
	GameState.store = st
	if SKINS.has(kind):
		Shop._grant(SKINS[kind])
	GameState._stat_add("codes_redeemed", 1)
	GameState.resources_changed.emit()
	GameState.progress_changed.emit()
	GameState.notify.emit("Geschenk eingelöst: %s!" % r.name, "achievement")
	SaveManager.save_game()
	return r


## Nur für Tests: einen Code erzeugen (der echte Generator liegt ausserhalb des Projekts).
static func make(kind: int, amount: int, serial: int, expiry: int = 0) -> String:
	var p := PackedByteArray([
		((kind & 15) << 4) | ((amount >> 8) & 15), amount & 255,
		(serial >> 12) & 255, (serial >> 4) & 255, ((serial & 15) << 4) | ((expiry >> 8) & 15), expiry & 255])
	var m := _mac(p).slice(0, 4)
	var k := _mask(m)
	var all := PackedByteArray()
	for i in 6:
		all.append(p[i] ^ k[i])
	all.append_array(m)
	var s := _encode(all)
	return "%s-%s-%s-%s" % [s.substr(0, 4), s.substr(4, 4), s.substr(8, 4), s.substr(12, 4)]


static func _mac(payload: PackedByteArray) -> PackedByteArray:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, SECRET.to_utf8_buffer())
	h.update(payload)
	return h.finish()


## Verschleiert den Inhalt (sonst sähen ähnliche Codes ähnlich aus).
static func _mask(mac4: PackedByteArray) -> PackedByteArray:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, SECRET.to_utf8_buffer())
	h.update("mask".to_utf8_buffer() + mac4)
	return h.finish().slice(0, 6)


static func _decode(s: String) -> PackedByteArray:
	var out := PackedByteArray()
	var acc := 0
	var bits := 0
	for ch in s:
		acc = ((acc << 5) | ALPHABET.find(ch)) & 0xFFFF
		bits += 5
		if bits >= 8:
			bits -= 8
			out.append((acc >> bits) & 255)
	return out


static func _encode(b: PackedByteArray) -> String:
	var out := ""
	var acc := 0
	var bits := 0
	for v in b:
		acc = ((acc << 8) | v) & 0xFFFF
		bits += 8
		while bits >= 5:
			bits -= 5
			out += ALPHABET[(acc >> bits) & 31]
	return out
