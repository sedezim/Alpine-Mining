extends Control
## Main: Leiste oben, Querschnitt der Mine (scrollbar) und Menü mit Reitern.
## Hochformat: Mine oben, Menü unten. Breites Fenster: Menü rechts.

const TABS := [
	["mine", "Mine", "res://scripts/ui/panels/mine_panel.gd"],
	["lager", "Lager", "res://scripts/ui/panels/lager_panel.gd"],
	["ziele", "Ziele", "res://scripts/ui/panels/ziele_panel.gd"],
	["shop", "Shop", "res://scripts/ui/panels/shop_panel.gd"],
	["mehr", "Mehr", "res://scripts/ui/panels/mehr_panel.gd"],
]

var body: BoxContainer
var mine_scroll: ScrollContainer
var mine_view: Control
var side: PanelContainer
var panel_scroll: ScrollContainer
var panel_holder: MarginContainer
var toasts: VBoxContainer
var tab_buttons := {}
var panels := {}
var current_tab := "mine"
var fr_label: Label
var cr_label: Label
var inc_label: Label
var boost_label: Label
var intro_btn: Button
var _rebuild_queued := false
var _refresh_timer := 0.0
var _meta_timer := 0.0


func _ready() -> void:
	if OS.has_feature("mobile"):
		Engine.max_fps = 60
	theme = UI.make_theme()
	Store.start(self)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.11, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var safe := MarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	_apply_safe_area(safe)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	safe.add_child(root)
	root.add_child(_build_top_bar())

	body = BoxContainer.new()
	body.vertical = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)

	mine_scroll = ScrollContainer.new()
	mine_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mine_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mine_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mine_scroll.size_flags_stretch_ratio = 1.25
	body.add_child(mine_scroll)
	mine_view = preload("res://scripts/ui/mine_view.gd").new()
	mine_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mine_view.tapped.connect(_on_mine_tapped)
	mine_scroll.add_child(mine_view)

	side = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.PANEL_BG
	side.add_theme_stylebox_override("panel", sb)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(side)
	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 0)
	side.add_child(side_v)
	intro_btn = UI.button("", func() -> void: select_tab("ziele"), 0)
	intro_btn.add_theme_font_size_override("font_size", 16)
	intro_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	intro_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_v.add_child(intro_btn)
	panel_scroll = ScrollContainer.new()
	panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_v.add_child(panel_scroll)
	panel_holder = MarginContainer.new()
	panel_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in ["left", "right", "top", "bottom"]:
		panel_holder.add_theme_constant_override("margin_" + m, 12)
	panel_scroll.add_child(panel_holder)
	side_v.add_child(_build_tab_bar())

	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toasts.position.y = 90
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toasts)

	for t in TABS:
		var p: BasePanel = load(t[2]).new()
		p.main = self
		panels[t[0]] = p

	var gs := GameState
	gs.structure_changed.connect(_queue_rebuild)
	gs.progress_changed.connect(_queue_rebuild)
	gs.game_reset.connect(_on_reset)
	gs.notify.connect(toast)
	resized.connect(_on_resized)
	Intro.main = self
	Meta.update()
	select_tab("mine")
	_on_resized()
	_refresh()
	_show_offline_report.call_deferred()


func _apply_safe_area(m: MarginContainer) -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	var scale := get_viewport_rect().size.x / maxf(float(screen.x), 1.0)
	m.add_theme_constant_override("margin_top", int(safe.position.y * scale))
	m.add_theme_constant_override("margin_left", int(safe.position.x * scale))
	m.add_theme_constant_override("margin_right", int((screen.x - safe.end.x) * scale))
	m.add_theme_constant_override("margin_bottom", int((screen.y - safe.end.y) * scale))


func _build_top_bar() -> Control:
	var top := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.08)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	top.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	top.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	fr_label = UI.label("", 26)
	fr_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	fr_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(fr_label)
	inc_label = UI.label("", 16, UI.MUTED)
	inc_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	inc_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(inc_label)
	cr_label = UI.label("", 20, Color(0.78, 0.85, 0.95))
	cr_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	cr_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(cr_label)
	boost_label = UI.label("", 14, UI.WARN)
	v.add_child(boost_label)
	return top


func _build_tab_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(select_tab.bind(t[0]))
		bar.add_child(b)
		tab_buttons[t[0]] = b
	return bar


func select_tab(id: String) -> void:
	current_tab = id
	for k in tab_buttons:
		tab_buttons[k].button_pressed = k == id
	for c in panel_holder.get_children():
		panel_holder.remove_child(c)
	var p: BasePanel = panels[id]
	panel_holder.add_child(p)
	p.rebuild()
	panel_scroll.scroll_vertical = 0
	if id != "mine":
		mine_view.selected_kind = ""
		mine_view.selected_li = -1


## Station oder Ebene im Reiter «Mine» zeigen ("" = Übersicht).
func select_station(kind: String, li: int) -> void:
	if current_tab != "mine":
		select_tab("mine")
	mine_view.selected_kind = kind
	mine_view.selected_li = li
	(panels["mine"] as BasePanel).call("select", kind, li)
	panel_scroll.scroll_vertical = 0
	# Ebene in den sichtbaren Bereich scrollen
	if kind == "level" and li >= 0:
		var y: float = mine_view.row_y(li)
		if y < mine_scroll.scroll_vertical or y > mine_scroll.scroll_vertical + mine_scroll.size.y - 150:
			mine_scroll.scroll_vertical = int(maxf(y - 60.0, 0.0))


func _on_mine_tapped(kind: String, li: int) -> void:
	if kind == "unlock":
		if GameState.unlock_level():
			select_station("level", GameState.depth() - 1)
		else:
			var need := float(GameState.next_level_cost().franken) - float(GameState.res.franken)
			toast("Für die nächste Ebene fehlen noch %s Fr." % Num.fmt(need), "bad")
		return
	select_station(kind, li)


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_do_rebuild.call_deferred()


func _do_rebuild() -> void:
	_rebuild_queued = false
	var p: BasePanel = panels[current_tab]
	if p.is_inside_tree():
		var keep := panel_scroll.scroll_vertical
		p.rebuild()
		panel_scroll.set_deferred("scroll_vertical", keep)


func _on_reset() -> void:
	if is_node_ready():
		select_station("", -1)


func _process(delta: float) -> void:
	_refresh_timer += delta
	if _refresh_timer >= 0.25:
		_refresh_timer = 0.0
		_refresh()
	_meta_timer += delta
	if _meta_timer >= 2.0:
		_meta_timer = 0.0
		Meta.update()
		Intro.poll()


func _refresh() -> void:
	var gs := GameState
	fr_label.text = "%s Fr." % Num.fmt(float(gs.res.get("franken", 0.0)))
	var net := gs.income - gs.wage_total()
	inc_label.text = "%s%s/min" % ["+" if net >= 0 else "", Num.fmt(net * 60.0)]
	cr_label.text = "%s Kristalle" % Num.fmt(float(gs.res.get("crystals", 0.0)))
	var bs := Boost.status_text()
	if gs.pay_speed < 0.98:
		bs = ("Löhne nicht bezahlt: Tempo %s" % Num.pct(gs.pay_speed)) + ("  ·  " + bs if bs != "" else "")
	boost_label.text = bs
	boost_label.visible = bs != ""
	if Intro.active():
		intro_btn.visible = true
		intro_btn.text = "%s Einführung: %s (%s)" % ["✓" if Intro.can_claim() else "▶", str(Intro.current().goal), Intro.progress_text()]
	else:
		intro_btn.visible = false
	tab_buttons["ziele"].text = "Ziele •" if Meta.has_claimable() else "Ziele"
	var p: BasePanel = panels[current_tab]
	if p.is_inside_tree():
		p.refresh()


func _on_resized() -> void:
	var wide := size.x > size.y * 1.05
	body.vertical = not wide
	if wide:
		side.custom_minimum_size = Vector2(minf(520.0, size.x * 0.45), 0)
		mine_scroll.custom_minimum_size = Vector2.ZERO
	else:
		side.custom_minimum_size = Vector2(0, size.y * 0.42)
		mine_scroll.custom_minimum_size = Vector2.ZERO


func toast(text: String, kind: String = "info") -> void:
	var colors := {"good": Color(0.25, 0.4, 0.27), "bad": Color(0.5, 0.24, 0.22), "achievement": Color(0.45, 0.4, 0.22)}
	var box := UI.box(Color(0, 0, 0, 0), colors.get(kind, Color(0.27, 0.27, 0.3)))
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, 17)
	l.custom_minimum_size = Vector2(minf(size.x - 40, 560), 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	toasts.add_child(box)
	while toasts.get_child_count() > 4:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var tw := box.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(box.queue_free)


func _show_offline_report() -> void:
	var r: Dictionary = SaveManager.offline_report
	if r.is_empty():
		return
	var dlg := AcceptDialog.new()
	dlg.title = "Willkommen zurück!"
	dlg.dialog_text = "Du warst %s weg. Deine Bergmannli haben weitergearbeitet%s:\n\n+%s Franken\n%s Einheiten abgebaut\n%s Einheiten verkauft" % [
		Num.fmt_time(float(r.seconds)),
		(" (gerechnet werden höchstens %d Stunden)" % int(Data.balance.offline.cap_hours)) if float(r.seconds) > float(r.capped) else "",
		Num.fmt(maxf(float(r.franken), 0.0)), Num.fmt(float(r.mined)), Num.fmt(float(r.sold))]
	dlg.ok_button_text = "Weiter graben"
	add_child(dlg)
	dlg.popup_centered(Vector2i(int(minf(size.x - 40, 560)), 0))
