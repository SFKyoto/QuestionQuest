extends Control
## Menu principal: a primeira tela do jogo. Só leva para as outras telas.
## "Continuar run" aparece quando há uma run salva (RunSave); começar outra run nesse
## caso pede confirmação, porque apaga o save.

@onready var start_button: Button = %StartButton
@onready var themes_button: Button = %ThemesButton
@onready var options_button: Button = %OptionsButton
@onready var quit_button: Button = %QuitButton

var continue_button := Button.new()
var stats_button := Button.new()
var credits_button := Button.new()
var mods_button := Button.new()
var _message := Label.new()
var _confirm := ConfirmationDialog.new()


func _ready() -> void:
	Sound.music("menu")
	continue_button.text = tr("ui.menu.continue")
	continue_button.custom_minimum_size = start_button.custom_minimum_size
	continue_button.add_theme_font_size_override("font_size", 20)
	start_button.add_sibling(continue_button)
	start_button.get_parent().move_child(continue_button, start_button.get_index())
	continue_button.visible = RunSave.exists()
	continue_button.pressed.connect(_on_continue_pressed)
	stats_button.text = tr("ui.menu.stats")
	stats_button.custom_minimum_size = start_button.custom_minimum_size
	stats_button.add_theme_font_size_override("font_size", 20)
	themes_button.add_sibling(stats_button)
	stats_button.pressed.connect(func():
		get_tree().change_scene_to_file("res://ui/stats/stats_screen.tscn"))
	mods_button.text = tr("ui.menu.mods")
	mods_button.custom_minimum_size = start_button.custom_minimum_size
	mods_button.add_theme_font_size_override("font_size", 20)
	stats_button.add_sibling(mods_button)
	mods_button.pressed.connect(func():
		get_tree().change_scene_to_file("res://ui/mods/mods_screen.tscn"))
	credits_button.text = tr("ui.menu.credits")           # licença dos ícones (CC BY) pede crédito
	credits_button.custom_minimum_size = start_button.custom_minimum_size
	credits_button.add_theme_font_size_override("font_size", 20)
	options_button.add_sibling(credits_button)
	credits_button.pressed.connect(func():
		get_tree().change_scene_to_file("res://ui/credits/credits_screen.tscn"))
	_message.visible = false
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(320, 0)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", Color(1, 0.55, 0.45))
	quit_button.add_sibling(_message)
	_confirm.dialog_text = tr("ui.menu.new_run_confirm")
	_confirm.confirmed.connect(_go_build_select)
	add_child(_confirm)
	_add_version_label()
	_add_playtest_button()                     # PLAYTEST

	start_button.pressed.connect(_on_start_pressed)
	themes_button.pressed.connect(func():
		get_tree().change_scene_to_file("res://ui/topics/topics_screen.tscn"))
	options_button.pressed.connect(func():
		get_tree().change_scene_to_file("res://ui/options/options_screen.tscn"))
	quit_button.pressed.connect(func(): get_tree().quit())
	quit_button.visible = not OS.has_feature("web")   # no navegador não há o que fechar
	(continue_button if continue_button.visible else start_button).grab_focus()   # menu pelo teclado


## Versão do jogo no canto inferior direito ("v0.5.2"), para quem testa dizer em que
## versão achou um bug. Vem de Project Settings → Application → Config → Version.
## PLAYTEST (temporário): abre a pasta de dados do jogo, com playtest/, profile.json e
## stats.json, para o tester mandar tudo compactado.
func _add_playtest_button() -> void:
	var button := Button.new()
	button.text = tr("ui.menu.playtest_folder")
	button.tooltip_text = tr("ui.menu.playtest_folder_tip")
	button.pressed.connect(func(): OS.shell_open(ProjectSettings.globalize_path("user://")))
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)


func _add_version_label() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	if version.is_empty():
		return
	var label := Label.new()
	label.text = "v" + version
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)                     # na árvore antes do preset, para ter o tamanho do texto
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)


func _on_continue_pressed() -> void:
	if Game.continue_run():
		get_tree().change_scene_to_file(Game.resume_scene())
		return
	continue_button.visible = false              # o save não serve: avisa e deixa começar outra
	_message.text = tr("ui.menu.load_failed")
	_message.visible = true
	start_button.grab_focus()


func _on_start_pressed() -> void:
	if RunSave.exists() and continue_button.visible:
		_confirm.popup_centered()
	else:
		_go_build_select()


func _go_build_select() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu/build_select.tscn")
