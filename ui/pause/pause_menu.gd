class_name PauseMenu
extends Control
## Menu de pausa das telas da run: abre com Esc ou com o botão "Menu" (ao lado do da
## mochila). Pausa o jogo enquanto está aberto.
##   Continuar | Opções | Estatísticas | Salvar e sair para o menu | Sair do jogo
## Na luta (can_save = false) sair não grava: o save é o da entrada no nó, então ao
## continuar a run a luta recomeça do início (como em Slay the Spire).
## Esc com a mochila aberta como popup fecha a mochila, não abre a pausa.
##
## Uso, no _ready da tela (depois do BackpackPanel.add_to):  PauseMenu.add_to(self)

var can_save := true
var _box: VBoxContainer
var _frame: PanelContainer
var _options: Control = null
var _panel: BackpackPanel = null


static func add_to(screen: Control, save := true) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.can_save = save
	var button := Button.new()
	button.text = TranslationServer.translate("ui.pause.button")
	button.anchor_left = 1.0                     # à esquerda do botão da mochila
	button.anchor_right = 1.0
	button.offset_left = -300
	button.offset_right = -206
	button.offset_top = 16
	button.offset_bottom = 52
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	screen.add_child(button)
	button.pressed.connect(menu.open)
	for child in screen.get_children():
		if child is BackpackPanel:
			menu._panel = child
	screen.add_child(menu)
	return menu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # continua respondendo com o jogo pausado
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", PixelArt.box(Color(0.1, 0.1, 0.14, 0.98), Color(0.45, 0.45, 0.55), 2, 8, 24))
	center.add_child(_frame)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_frame.add_child(_box)
	var title := Label.new()
	title.text = tr("ui.pause.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_box.add_child(title)
	var resume := _button("ui.pause.resume", close)
	_button("ui.pause.options", _open_options)
	_button("ui.pause.stats", _open_stats)
	_button("ui.pause.save_quit" if can_save else "ui.pause.quit_menu", _to_menu)
	if not OS.has_feature("web"):
		_button("ui.pause.quit_game", _quit_game)
	var note := Label.new()
	note.text = tr("ui.pause.saved_note" if can_save else "ui.pause.battle_note")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(320, 0)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	note.add_theme_font_size_override("font_size", 14)
	_box.add_child(note)
	resume.set_meta("first", true)


func _button(key: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = tr(key)
	b.custom_minimum_size = Vector2(320, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	_box.add_child(b)
	return b


func open() -> void:
	move_to_front()                              # por cima da mochila e de popups da tela
	visible = true
	get_tree().paused = true
	Sound.play("pause_open", 0.0)
	_focus_first()


func close() -> void:
	visible = false
	get_tree().paused = false
	Sound.play("pause_close", 0.0)


## Opções por cima da pausa (a mesma tela do menu principal).
func _open_options() -> void:
	_options = load("res://ui/options/options_screen.tscn").instantiate()
	_options.embedded = true
	_options.closed.connect(func():
		_options = null
		_frame.visible = true
		_focus_first())
	_options.language_changed.connect(_on_language_changed)
	_frame.visible = false
	add_child(_options)


## Estatísticas por cima da pausa (aba da run em andamento e do jogador).
func _open_stats() -> void:
	_options = load("res://ui/stats/stats_screen.tscn").instantiate()
	_options.embedded = true
	_options.closed.connect(func():
		_options = null
		_frame.visible = true
		_focus_first())
	_frame.visible = false
	add_child(_options)


## Idioma novo: textos montados com tr() só mudam recarregando a tela. Fora da luta a
## run é salva e a tela recarrega (volta do mesmo jeito); na luta, recarregar a
## reiniciaria, então o idioma completa na próxima tela.
func _on_language_changed() -> void:
	if not can_save:
		if _options != null and not _options.has_meta("lang_note"):
			var note := Label.new()
			note.text = tr("ui.options.language_next_screen")
			note.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
			_options.list.add_child(note)
			_options.set_meta("lang_note", true)
		return
	Game.save_run()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _focus_first() -> void:
	for b in _box.get_children():
		if b.has_meta("first"):
			b.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if _options != null:
		return                                   # as opções tratam o Esc delas
	if visible:
		close()
	elif _panel != null and _panel.visible and _panel.offer_mode == "":
		return                                   # a mochila (popup) fecha com o Esc dela
	else:
		open()
	get_viewport().set_input_as_handled()


## Fechar a janela (X) fora da luta grava como o "Salvar e sair".
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and can_save:
		Game.save_run()


func _to_menu() -> void:
	if can_save:
		Game.save_run()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func _quit_game() -> void:
	if can_save:
		Game.save_run()
	get_tree().quit()
