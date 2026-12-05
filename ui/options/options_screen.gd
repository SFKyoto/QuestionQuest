extends Control
## Menu de opções: idioma e arte pixelada. Novas opções entram como novas linhas no %List.
## Também abre DENTRO do menu de pausa (embedded = true): aí "Voltar" e Esc só fecham
## as opções (sinal closed), e trocar o idioma avisa a pausa (language_changed), que
## decide se recarrega a tela.

signal closed
signal language_changed

var embedded := false

@onready var language_picker: OptionButton = %LanguagePicker
@onready var back_button: Button = %BackButton
@onready var list: VBoxContainer = %List


func _ready() -> void:
	if not embedded:
		Sound.music("menu")
	_build_language_picker()
	_build_pixel_options()
	_build_volume_options()
	back_button.pressed.connect(_go_back)
	back_button.grab_focus()
	if embedded:                               # por cima do jogo: fundo escuro
		var bg := ColorRect.new()
		bg.color = Color(0.06, 0.06, 0.09, 0.94)
		add_child(bg)
		move_child(bg, 0)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):   # Esc volta (ao menu, ou à pausa)
		get_viewport().set_input_as_handled()
		_go_back()


## Arte pixelada: liga/desliga, tamanho do pixel e paleta. Salva na hora.
func _build_pixel_options() -> void:
	var toggle := CheckButton.new()
	toggle.text = tr("ui.options.pixel_art")
	toggle.button_pressed = Settings.pixel_art
	list.add_child(toggle)
	var size_picker := _picker_row(tr("ui.options.pixel_size"))
	for n in PixelArt.SIZES:
		size_picker.add_item("×%d" % n)
		size_picker.set_item_metadata(size_picker.item_count - 1, n)
		if n == Settings.pixel_size:
			size_picker.select(size_picker.item_count - 1)
	var palette_picker := _picker_row(tr("ui.options.pixel_palette"))
	for id in [""] + PixelArt.PALETTES.keys():
		palette_picker.add_item(tr("ui.options.palette_" + (id if id != "" else "none")))
		palette_picker.set_item_metadata(palette_picker.item_count - 1, id)
		if id == Settings.pixel_palette:
			palette_picker.select(palette_picker.item_count - 1)
	var dither_toggle := CheckButton.new()
	dither_toggle.text = tr("ui.options.pixel_dither")
	dither_toggle.button_pressed = Settings.pixel_dither
	list.add_child(dither_toggle)
	dither_toggle.toggled.connect(func(on: bool):
		Settings.pixel_dither = on
		Settings.save_settings())
	var sync := func():
		size_picker.disabled = not Settings.pixel_art
		palette_picker.disabled = not Settings.pixel_art
		dither_toggle.disabled = not Settings.pixel_art or Settings.pixel_palette == ""
	sync.call()
	toggle.toggled.connect(func(on: bool):
		Settings.pixel_art = on
		Settings.save_settings()
		PixelArt.apply_theme(get_tree().root)
		sync.call())
	size_picker.item_selected.connect(func(i: int):
		Settings.pixel_size = size_picker.get_item_metadata(i)
		Settings.save_settings()
		PixelArt.apply_theme(get_tree().root))
	palette_picker.item_selected.connect(func(i: int):
		Settings.pixel_palette = palette_picker.get_item_metadata(i)
		Settings.save_settings()
		sync.call())


## Volume da música e dos efeitos: aplica na hora; salva ao soltar o controle.
func _build_volume_options() -> void:
	for key in ["music_volume", "sfx_volume"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.text = tr("ui.options." + key)
		label.custom_minimum_size = Vector2(180, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.get(key)
		slider.custom_minimum_size = Vector2(200, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(v: float):
			Settings.set(key, v)
			Sound.apply_volumes())
		slider.drag_ended.connect(func(_changed): Settings.save_settings())
		row.add_child(slider)
		list.add_child(row)
	var test := Button.new()                        # para ouvir o volume dos efeitos
	test.text = tr("ui.options.sound_test")
	test.set_meta("no_click", true)
	test.pressed.connect(func():
		Settings.save_settings()
		Sound.play("hit_enemy"))
	list.add_child(test)


func _picker_row(label_text: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(180, 0)
	row.add_child(label)
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(200, 0)
	row.add_child(picker)
	list.add_child(row)
	return picker


func _go_back() -> void:
	if embedded:
		closed.emit()
		queue_free()
		return
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


## Ao trocar o idioma, a cena é recarregada: os textos montados por código com tr()
## não se atualizam sozinhos. O estado da run fica no Game e não se perde.
func _build_language_picker() -> void:
	var current := Settings.current_language()
	for locale in Settings.available_languages():
		var index := language_picker.item_count
		language_picker.add_item(Settings.language_name(locale))
		language_picker.set_item_metadata(index, locale)
		if locale == current:
			language_picker.select(index)
	language_picker.item_selected.connect(func(index: int):
		Settings.set_language(language_picker.get_item_metadata(index))
		if embedded:
			language_changed.emit()
		else:
			get_tree().reload_current_scene())
