extends Control
## Menu de mods (item do TODO): os mods instalados (Registry.installed), com imagem,
## descrição, autor, versão e quanto cada um adiciona; um interruptor por mod para
## ativar/desativar. Mudanças valem ao reiniciar (Settings.disabled_mods), por isso o
## aviso e o botão "Reiniciar agora". Também abre a pasta de mods.
##
## Imagem do mod: "image" no mod.json, relativo à pasta do mod (ex.: "art/icon.png").

var _list := VBoxContainer.new()
var _detail := RichTextLabel.new()
var _image := TextureRect.new()
var _note := HBoxContainer.new()
var _selected := ""
var _start_disabled: Array = []           # como estava ao abrir (para saber se mudou)


func _ready() -> void:
	Sound.music("menu")
	_start_disabled = Settings.disabled_mods.duplicate()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	var title := Label.new()
	title.text = tr("ui.mods.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	column.add_child(title)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	_image.custom_minimum_size = Vector2(96, 96)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(_image)
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", 16)
	_detail.add_theme_font_size_override("bold_font_size", 22)
	right.add_child(_detail)

	_note.alignment = BoxContainer.ALIGNMENT_CENTER
	_note.add_theme_constant_override("separation", 12)
	var note_label := Label.new()
	note_label.text = tr("ui.mods.restart_note")
	note_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_note.add_child(note_label)
	var restart := Button.new()
	restart.text = tr("ui.mods.restart")
	restart.pressed.connect(func():
		Settings.save_settings()
		OS.set_restart_on_exit(true)
		get_tree().quit())
	_note.add_child(restart)
	column.add_child(_note)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	var folder := Button.new()
	folder.text = tr("ui.mods.open_folder")
	folder.custom_minimum_size = Vector2(240, 44)
	folder.pressed.connect(func(): OS.shell_open(ProjectSettings.globalize_path(Registry.MODS_DIR)))
	folder.visible = not OS.has_feature("web")
	buttons.add_child(folder)
	var back := Button.new()
	back.text = tr("ui.stats.back")
	back.custom_minimum_size = Vector2(240, 44)
	back.pressed.connect(_go_back)
	buttons.add_child(back)
	back.grab_focus()

	_build_list()
	if not Registry.installed.is_empty():
		_show(Registry.installed[0].id)
	else:
		_detail.text = tr("ui.mods.none")
	_update_note()


func _build_list() -> void:
	for child in _list.get_children():
		child.queue_free()
	for m in Registry.installed:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var toggle := CheckButton.new()
		toggle.button_pressed = _will_be_on(m)
		toggle.disabled = m.off_by == "mod"
		toggle.tooltip_text = tr("ui.mods.enabled")
		toggle.toggled.connect(func(on: bool): _set_enabled(m.id, on))
		row.add_child(toggle)
		var pick := Button.new()
		pick.text = "%s  ·  %s" % [m.get("name", m.id), _status(m)]
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.pressed.connect(_show.bind(m.id))
		row.add_child(pick)
		_list.add_child(row)


## Liga/desliga no próximo início: guarda em Settings.disabled_mods.
func _set_enabled(id: String, on: bool) -> void:
	Settings.disabled_mods.erase(id)
	if not on:
		Settings.disabled_mods.append(id)
	Settings.save_settings()
	_build_list.call_deferred()
	_show(id)
	_update_note()


func _will_be_on(m: Dictionary) -> bool:
	return m.off_by != "mod" and not m.id in Settings.disabled_mods


## "carregado", "desativado", "ativa ao reiniciar" ou "desativa ao reiniciar".
func _status(m: Dictionary) -> String:
	var now: bool = m.enabled
	var next := _will_be_on(m)
	if now == next:
		return tr("ui.mods.status_on" if now else "ui.mods.status_off")
	return tr("ui.mods.status_next_on" if next else "ui.mods.status_next_off")


func _show(id: String) -> void:
	_selected = id
	var m: Dictionary = {}
	for i in Registry.installed:
		if i.id == id:
			m = i
	if m.is_empty():
		return
	_image.texture = Registry._load_texture(m.get("_image", "")) if m.has("_image") else null
	_image.visible = _image.texture != null
	var lines := ["[b]%s[/b]" % m.get("name", m.id)]
	lines.append("[color=#9a9aaa]%s · %s[/color]" % [tr("ui.mods.by") % [m.get("version", "?"), m.get("author", "?")], _status(m)])
	if m.get("description", "") != "":
		lines.append("\n" + str(m.description))
	if m.off_by == "mod":
		lines.append("\n[color=#ff9a7a]%s[/color]" % tr("ui.mods.off_by_mod"))
	var counts: Dictionary = m.get("_counts", {})
	if not counts.is_empty():
		lines.append("\n[b]%s[/b]" % tr("ui.mods.adds"))
		for kind in Registry.KINDS:
			if counts.has(kind):
				var kind_name: String = tr("ui.mods.kind_" + kind)
				lines.append("• %s: %d" % [kind_name.left(1).to_upper() + kind_name.substr(1), counts[kind]])
	_detail.text = "\n".join(lines)


func _update_note() -> void:
	var a := Settings.disabled_mods.duplicate()
	var b := _start_disabled.duplicate()
	a.sort()
	b.sort()
	var pending := a != b or Registry.installed.any(func(m): return m.enabled != _will_be_on(m))
	_note.visible = pending


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")
