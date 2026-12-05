extends Control
## Tela de Temas: escolher o tópico de cada elemento e criar temas personalizados.
## A estrutura fixa (containers, títulos, botões) vem da cena;
## as listas são montadas aqui, porque dependem do conteúdo carregado.

@onready var allocation_box: VBoxContainer = %Allocation
@onready var custom_name: LineEdit = %CustomName
@onready var subtheme_list: VBoxContainer = %SubthemeList
@onready var create_button: Button = %CreateButton
@onready var custom_list: VBoxContainer = %CustomList
@onready var info_label: Label = %InfoLabel
@onready var back_button: Button = %BackButton
@onready var mods_button: Button = %ModsButton

var _checks := {}   # id do subtema -> CheckBox


func _ready() -> void:
	Sound.music("menu")
	create_button.pressed.connect(_on_create_pressed)
	back_button.pressed.connect(_go_back)
	mods_button.pressed.connect(func():
		DirAccess.make_dir_recursive_absolute(Registry.MODS_DIR)
		OS.shell_open(ProjectSettings.globalize_path(Registry.MODS_DIR)))
	_rebuild()


## As escolhas já são salvas na hora (Settings.set_topic), então voltar não perde nada.
func _go_back() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):   # Esc volta ao menu
		_go_back()


func _rebuild() -> void:
	_build_allocation()
	_build_subtheme_list()
	_build_custom_list()
	info_label.text = tr("ui.topics.info") % [
		Registry.all("questions").size(), Registry.warnings.size()]


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


# ---------------------------------------------------------------- listas ordenadas

func _by_name(a: Dictionary, b: Dictionary) -> bool:
	return QuestionBank.topic_name(a.id) < QuestionBank.topic_name(b.id)


func _sorted_themes() -> Array:
	var themes := Registry.all("themes")
	themes.sort_custom(_by_name)
	return themes


func _sorted_subthemes(theme_id: String) -> Array:
	var subs := QuestionBank.subthemes_of(theme_id)
	subs.sort_custom(_by_name)
	return subs


## Itens do seletor: cada tema seguido dos subtemas dele, depois os personalizados.
func _topic_options() -> Array:
	var options := []
	for t in _sorted_themes():
		options.append({"id": t.id, "label": QuestionBank.topic_name(t.id)})
		for s in _sorted_subthemes(t.id):
			options.append({"id": s.id, "label": "      " + QuestionBank.topic_name(s.id)})
	if not Settings.custom_themes.is_empty():
		options.append({"separator": tr("ui.topics.custom")})
		for c in Settings.custom_themes.values():
			options.append({"id": c.id, "label": "★ " + c.name})
	return options


# ---------------------------------------------------------------- alocação

func _build_allocation() -> void:
	_clear(allocation_box)
	var options := _topic_options()
	for element in Elements.ALL:
		var row := HBoxContainer.new()

		var name_label := Label.new()
		name_label.text = Elements.display(element)
		name_label.custom_minimum_size.x = 90
		name_label.add_theme_color_override("font_color", Elements.color(element))

		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for option in options:
			if option.has("separator"):
				picker.add_separator(option.separator)
				continue
			var index := picker.item_count
			picker.add_item(option.label)
			picker.set_item_metadata(index, option.id)   # guarda o id, não o texto
			if option.id == Settings.allocation.get(element, ""):
				picker.select(index)

		var count_label := Label.new()
		count_label.custom_minimum_size.x = 120
		_update_count(count_label, element)

		picker.item_selected.connect(func(index: int):
			Settings.set_topic(element, picker.get_item_metadata(index))
			_update_count(count_label, element))

		row.add_child(name_label)
		row.add_child(picker)
		row.add_child(count_label)
		allocation_box.add_child(row)


func _update_count(label: Label, element: String) -> void:
	var n := QuestionBank.pool_for_element(element).size()
	label.text = tr("ui.topics.questions") % n
	label.modulate = Color.WHITE if n > 0 else Color.TOMATO


# ---------------------------------------------------------------- tema personalizado

func _build_subtheme_list() -> void:
	_clear(subtheme_list)
	_checks.clear()
	for t in _sorted_themes():
		var title := Label.new()
		title.text = QuestionBank.topic_name(t.id)
		title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
		subtheme_list.add_child(title)
		for s in _sorted_subthemes(t.id):
			var check := CheckBox.new()
			check.text = "%s (%d)" % [QuestionBank.topic_name(s.id), QuestionBank.pool_for_topic(s.id).size()]
			_checks[s.id] = check
			subtheme_list.add_child(check)


func _build_custom_list() -> void:
	_clear(custom_list)
	for custom in Settings.custom_themes.values():
		var row := HBoxContainer.new()

		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var names: Array = custom.subthemes.map(func(id): return QuestionBank.topic_name(id))
		label.text = "★ %s — %s (%s)" % [custom.name, ", ".join(names),
			tr("ui.topics.questions") % QuestionBank.pool_for_topic(custom.id).size()]

		var delete_button := Button.new()
		delete_button.text = tr("ui.common.delete")
		delete_button.pressed.connect(func():
			Settings.delete_custom_theme(custom.id)
			_rebuild())

		row.add_child(label)
		row.add_child(delete_button)
		custom_list.add_child(row)


func _on_create_pressed() -> void:
	var theme_name := custom_name.text.strip_edges()
	var selected := []
	for id in _checks:
		if _checks[id].button_pressed:
			selected.append(id)
	if theme_name == "" or selected.is_empty():
		info_label.text = tr("ui.topics.need_name")
		return
	Settings.create_custom_theme(theme_name, selected)
	custom_name.text = ""
	_rebuild()
