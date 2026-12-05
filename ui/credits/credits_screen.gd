extends Control
## Créditos (menu principal): quem fez o jogo, música e sons, os autores dos ícones
## (CC BY 3.0, exige crédito) e o Godot Engine. Os mods ficam no menu de mods. O texto da licença MIT do Godot e as
## licenças dos componentes dele (a MIT pede que acompanhem o jogo) ficam atrás do botão
## "Ver licenças", para não poluir a tela.
## Os autores dos ícones vêm de content/base/credits.json (tools/art/make_credits.py).

const CREDITS_PATH := "res://content/base/credits.json"


var _text := RichTextLabel.new()
var _show_licenses := false


func _ready() -> void:
	Sound.music("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = tr("ui.credits.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	column.add_child(title)

	_text.bbcode_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 16)
	_text.add_theme_font_size_override("bold_font_size", 20)
	_text.meta_clicked.connect(func(meta): OS.shell_open(str(meta)))   # links abrem no navegador
	_text.text = _content()
	column.add_child(_text)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	var licenses := Button.new()
	licenses.text = tr("ui.credits.show_licenses")
	licenses.custom_minimum_size = Vector2(240, 44)
	licenses.pressed.connect(func():
		_show_licenses = not _show_licenses
		licenses.text = tr("ui.credits.hide_licenses" if _show_licenses else "ui.credits.show_licenses")
		_text.text = _content()
		if _show_licenses:
			_text.scroll_to_line(_text.get_line_count() - 1))
	buttons.add_child(licenses)
	var back := Button.new()
	back.text = tr("ui.stats.back")
	back.custom_minimum_size = Vector2(240, 44)
	back.pressed.connect(_go_back)
	buttons.add_child(back)
	back.grab_focus()


func _content() -> String:
	var lines := []
	lines.append("[center][b]%s[/b]\n%s[/center]\n" % [tr("ui.credits.game"), "Akira"])

	var icons: Dictionary = _read_credits().get("icons", {})
	if not icons.is_empty():
		lines.append("[center][b]%s[/b]" % tr("ui.credits.icons"))
		lines.append(tr("ui.credits.icons_from") % [
			"[url=%s]%s[/url]" % [icons.source_url, icons.source],
			"[url=%s]%s[/url]" % [icons.license_url, icons.license]])
		for a in icons.get("authors", []):
			lines.append(tr("ui.credits.author_icons") % [a.name, int(a.icons)])
		lines.append(tr("ui.credits.icons_changed") + "[/center]\n")

	var audio: Dictionary = _read_credits().get("audio", {})
	if not audio.is_empty():
		lines.append("[center][b]%s[/b]" % tr("ui.credits.audio"))
		for a in audio.get("authors", []):
			var works := ", ".join(a.works)
			lines.append(works if a.name == "" else "%s — %s" % [a.name, works])
		lines.append(tr("ui.credits.license") % "[url=%s]%s[/url]" % [audio.license_url, audio.license] + "[/center]
")

	lines.append("[center][b]%s[/b]" % tr("ui.credits.engine"))
	lines.append(tr("ui.credits.engine_text") % "[url=https://godotengine.org]godotengine.org[/url][/center]")
	if not _show_licenses:
		return "\n".join(lines)
	lines.append("\n[center][b]%s[/b][/center]" % tr("ui.credits.licenses"))
	lines.append("[center][font_size=12][color=#9a9aaa]%s" % Engine.get_license_text())
	var parts := []
	for info in Engine.get_copyright_info():           # componentes de terceiros dentro do Godot
		var licenses := []
		for part in info.parts:
			if not part.license in licenses:
				licenses.append(part.license)
		parts.append("%s (%s)" % [info.name, ", ".join(licenses)])
	lines.append("\n" + tr("ui.credits.engine_parts") + "\n" + ", ".join(parts) + "[/color][/font_size][/center]")
	return "\n".join(lines)


static func _read_credits() -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(CREDITS_PATH))
	return data if data is Dictionary else {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")
