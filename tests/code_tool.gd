extends Node
## Geschenkcodes erzeugen (der Schlüssel steht in scripts/core/gift_code.gd).
## godot --headless --path . res://tests/code_tool.tscn -- <art> <menge> <nummer> [ablauftag]
##   art: 0 = Bergkristalle (menge 1–4095), 1 = Skin Rote Zipfelmützen, 2 = Messing-Loren, 3 = Grubenlicht
##   nummer: frei wählbar (0–1048575), ablauftag: Tage seit 1.1.2026, 0 = nie
## Beispiel: -- 0 50 1   ergibt einen Code über 50 Bergkristalle.


func _ready() -> void:
	SaveManager.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() < 3:
		print("Aufruf: -- <art> <menge> <nummer> [ablauftag]")
	else:
		var code := GiftCode.make(int(a[0]), int(a[1]), int(a[2]), int(a[3]) if a.size() > 3 else 0)
		var r := GiftCode.parse(code)
		print("%s  ->  %s" % [code, r.get("name", r.get("error", ""))])
	get_tree().quit()
