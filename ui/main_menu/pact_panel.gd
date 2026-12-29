class_name PactPanel
extends Control
## Modal do Pacto de Punição (New Game+): escolher condições com ranks (caveiras ☠)
## antes de iniciar a run.

signal changed(pact: Dictionary)
signal closed

var _pact := {}
var _total_label: Label
var _record_label: Label
var _rows := {}        # id -> {panel, rank_label, desc_label, minus, plus}
var _reset_btn: Button
var _confirm_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 560)
	panel.add_theme_stylebox_override("panel", PixelArt.box(Color(0.10, 0.09, 0.12), Color("c45555"), 3, 12, 22))
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	# Cabeçalho: título, total de caveiras e botão Zerar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)

	var title := Label.new()
	title.text = tr("ui.pact.title")
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("ff8c7a"))
	title_box.add_child(title)

	_record_label = Label.new()
	_record_label.add_theme_font_size_override("font_size", 13)
	_record_label.add_theme_color_override("font_color", Color(0.76, 0.76, 0.82))
	title_box.add_child(_record_label)

	_total_label = Label.new()
	_total_label.add_theme_font_size_override("font_size", 26)
	_total_label.add_theme_color_override("font_color", Color("ff6b6b"))
	header.add_child(_total_label)

	_reset_btn = Button.new()
	_reset_btn.text = tr("ui.pact.reset")
	_reset_btn.custom_minimum_size = Vector2(90, 38)
	_reset_btn.pressed.connect(_on_reset)
	header.add_child(_reset_btn)

	# Lista rolável das 8 condições
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	for c in Pact.CONDITIONS:
		list.add_child(_build_row(c))

	# Rodapé: Confirmar
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(footer)

	_confirm_btn = Button.new()
	_confirm_btn.text = tr("ui.pact.confirm")
	_confirm_btn.custom_minimum_size = Vector2(180, 44)
	_confirm_btn.pressed.connect(_close)
	footer.add_child(_confirm_btn)

	_refresh()


func open(current_pact: Dictionary) -> void:
	_pact = Pact.clean(current_pact)
	_refresh()
	move_to_front()
	visible = true
	_confirm_btn.grab_focus()


func current_pact() -> Dictionary:
	return _pact.duplicate()


func _build_row(c: Dictionary) -> Control:
	var id: String = c.id
	var max_r := int(c.max_rank)
	var cost := int(c.cost)

	var row_panel := PanelContainer.new()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	row_panel.add_child(hbox)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 2)
	hbox.add_child(text_box)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	text_box.add_child(name_row)

	var name_label := Label.new()
	name_label.text = Pact.display_name(id)
	name_label.add_theme_font_size_override("font_size", 17)
	name_row.add_child(name_label)

	var cost_label := Label.new()
	cost_label.text = tr("ui.pact.cost") % cost
	cost_label.add_theme_font_size_override("font_size", 13)
	cost_label.add_theme_color_override("font_color", Color("ff8c7a"))
	name_row.add_child(cost_label)

	var desc_label := Label.new()
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.add_theme_font_size_override("font_size", 13)
	desc_label.add_theme_color_override("font_color", Color(0.78, 0.78, 0.85))
	text_box.add_child(desc_label)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(controls)

	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(36, 36)
	minus.pressed.connect(_adjust.bind(id, -1, max_r))
	controls.add_child(minus)

	var rank_label := Label.new()
	rank_label.custom_minimum_size = Vector2(46, 0)
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_label.add_theme_font_size_override("font_size", 16)
	controls.add_child(rank_label)

	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(36, 36)
	plus.pressed.connect(_adjust.bind(id, 1, max_r))
	controls.add_child(plus)

	_rows[id] = {
		"panel": row_panel,
		"name_label": name_label,
		"rank_label": rank_label,
		"desc_label": desc_label,
		"minus": minus,
		"plus": plus,
		"max_rank": max_r,
	}
	return row_panel


func _adjust(id: String, delta: int, max_r: int) -> void:
	var now := clampi(int(_pact.get(id, 0)) + delta, 0, max_r)
	if now <= 0:
		_pact.erase(id)
	else:
		_pact[id] = now
	_refresh()
	changed.emit(_pact.duplicate())


func _on_reset() -> void:
	_pact = {}
	_refresh()
	changed.emit(_pact.duplicate())


func _refresh() -> void:
	var heat := Pact.total_heat(_pact)
	_total_label.text = "☠ %d/%d" % [heat, Pact.max_heat()]
	_reset_btn.disabled = heat == 0
	var wins := Profile.stat("wins")
	var best := Profile.stat("best_heat")
	if wins <= 0 and best <= 0:
		_record_label.text = tr("ui.pact.hint_no_wins")
	else:
		_record_label.text = tr("ui.pact.record") % [best, Pact.max_heat()]
	for id in _rows:
		var r_info: Dictionary = _rows[id]
		var r := Pact.rank(_pact, id)
		var max_r := int(r_info.max_rank)
		var active := r > 0
		var bg := Color(0.20, 0.10, 0.11) if active else Color(0.13, 0.13, 0.17)
		var border := Color("e05a5a") if active else Color(0.30, 0.30, 0.38)
		r_info.panel.add_theme_stylebox_override("panel", PixelArt.box(bg, border, 2 if active else 1, 8, 10))
		r_info.name_label.add_theme_color_override("font_color", Color("ffb3a7") if active else Color.WHITE)
		r_info.rank_label.text = "%d/%d" % [r, max_r]
		r_info.rank_label.add_theme_color_override("font_color", Color("ff8080") if active else Color(0.65, 0.65, 0.72))
		r_info.desc_label.text = Pact.describe(id, r)
		r_info.minus.disabled = r <= 0
		r_info.plus.disabled = r >= max_r


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	visible = false
	closed.emit()
