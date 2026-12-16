extends Node
## Bildschirmfoto eines frischen Spielstarts (mit Fenster ausführen).
func _ready() -> void:
	SaveManager.enabled = false
	GameState.new_game(true, 5)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(4.0).timeout
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/fresh.png")
	main.select_tab("ziele")
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("user://shots/fresh_ziele.png")
	get_tree().quit()
