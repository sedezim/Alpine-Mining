extends Node
## SaveManager (Autoload): Autosave, Laden, Offline-Fortschritt.
## Speichert als JSON in user://save.json (mit Backup der vorigen Version).

const PATH := "user://save.json"
const BACKUP := "user://save.backup.json"

var enabled := true
var offline_report: Dictionary = {}
var _timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Tests (Szenen aus res://tests/) und "-- --no-save" fassen den echten Spielstand nie an.
	if "--no-save" in OS.get_cmdline_user_args() or " ".join(OS.get_cmdline_args()).contains("res://tests/"):
		enabled = false
	if not enabled or not load_game():
		GameState.new_game(true)


func _process(delta: float) -> void:
	if not enabled:
		return
	_timer += delta
	if _timer >= float(Data.balance.autosave_interval):
		_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if not enabled:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


func save_game() -> bool:
	if not enabled:
		return false
	var d := GameState.to_save()
	d["saved_at"] = Time.get_unix_time_from_system()
	var text := JSON.stringify(d)
	if FileAccess.file_exists(PATH):
		var old := FileAccess.get_file_as_string(PATH)
		var b := FileAccess.open(BACKUP, FileAccess.WRITE)
		if b:
			b.store_string(old)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Speichern fehlgeschlagen: %s" % FileAccess.get_open_error())
		return false
	f.store_string(text)
	return true


func load_game() -> bool:
	for path in [PATH, BACKUP]:
		if not FileAccess.file_exists(path):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(d) != TYPE_DICTIONARY:
			push_warning("Spielstand beschädigt: " + path)
			continue
		GameState.from_save(d)
		var now := Time.get_unix_time_from_system()
		var elapsed := now - float(d.get("saved_at", now))
		if elapsed > float(Data.balance.offline.get("min_seconds", 60)):
			offline_report = GameState.simulate_offline(elapsed)
		return true
	return false


## Spielstand löschen. Käufe (Skins, Pakete, eingelöste Codes) bleiben erhalten.
func reset_save() -> void:
	var keep_store := GameState.store.duplicate(true)
	var keep_cos := GameState.cosmetics.duplicate(true)
	var keep_packs: Dictionary = GameState.boosts.get("packs", {}).duplicate()
	for path in [PATH, BACKUP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameState.boosts = {"packs": keep_packs}
	GameState.new_game(true)
	GameState.store = keep_store
	GameState.cosmetics = keep_cos
	save_game()
