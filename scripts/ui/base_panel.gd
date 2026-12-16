class_name BasePanel
extends VBoxContainer
## Basis für alle Menüs (aus Ahnen Insel): _build() baut die Struktur, refresh() aktualisiert Zahlen.
## Strukturänderungen (neue Stufe, neue Ebene) lösen rebuild() aus.

var main: Node
var _refreshers: Array[Callable] = []


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_refreshers.clear()
	_build()
	refresh()


func _build() -> void:
	pass


func refresh() -> void:
	for f in _refreshers:
		f.call()


func on_refresh(f: Callable) -> void:
	_refreshers.append(f)


func header(text: String, parent: Control = null) -> Label:
	var l := UI.label(text, 26, UI.TEXT)
	(parent if parent else self).add_child(l)
	return l


func info(text: String, parent: Control = null) -> Label:
	var l := UI.label(text, 16, UI.MUTED)
	(parent if parent else self).add_child(l)
	return l


## Label, das sich bei jedem refresh() neu füllt (fn liefert den Text).
func live_label(parent: Control, fn: Callable) -> Label:
	return live_text(parent, 16, UI.MUTED, fn)


func live_text(parent: Control, font_size: int, color: Color, fn: Callable) -> Label:
	var l := UI.label("", font_size, color)
	parent.add_child(l)
	on_refresh(func() -> void: l.text = str(fn.call()))
	return l


## Kauf-Knopf: zeigt Text und Kosten, ist grau, wenn nicht bezahlbar.
## cost_fn liefert {} = nicht (mehr) möglich -> done_text.
func buy_button(parent: Control, text: String, cost_fn: Callable, action: Callable,
		done_text: String = "Maximum", extra_ok: Callable = Callable()) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(func() -> void:
		if action.call():
			refresh())
	parent.add_child(b)
	on_refresh(func() -> void:
		var cost: Dictionary = cost_fn.call()
		if cost.is_empty():
			b.text = done_text
			b.disabled = true
			return
		b.text = "%s\n%s" % [text, UI.cost_str(cost)]
		var ok := GameState.can_afford(cost)
		if extra_ok.is_valid():
			ok = ok and bool(extra_ok.call())
		b.disabled = not ok)
	return b
