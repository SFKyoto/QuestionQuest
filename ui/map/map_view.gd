class_name MapView
extends Control
## Desenha um LayeredMap na VERTICAL, como em Slay the Spire: a camada 0 embaixo e
## a última em cima, colunas da esquerda para a direita, linhas entre os nós ligados
## e um MapNodeButton por nó. Usado pelo mapa global e pelo mapa da zona.
## Só os nós de map.available() podem ser clicados; a escolha sai pelo sinal node_chosen.
## O mapa pode ser mais alto que a tela: coloque o MapView dentro de um ScrollContainer.
##
## Uso:
##   var view := MapView.new().setup(Game.world, describe, Vector2(190, 70), 100.0, label)
##   describe(node) -> Dictionary de MapNodeButton.info (icon, text, colors, level...)
##   label(layer)   -> [texto, cor] da régua à esquerda (opcional)

signal node_chosen(node: Dictionary)

const MARGIN := 12.0
const GUTTER := 96.0             # largura da régua à esquerda, quando ela existe
const COLOR_AVAILABLE := Color(1, 0.85, 0.4)
const COLOR_VISITED := Color(0.45, 0.85, 0.5)
const COLOR_IDLE := Color(0.62, 0.64, 0.75)
const COLOR_BACKGROUND := Color(0.09, 0.09, 0.12)
const COLOR_LINE_SHADOW := Color(0, 0, 0, 0.75)

var map: LayeredMap
var node_size := Vector2(190, 70)
var layer_spacing := 110.0       # distância vertical entre camadas
var _describe: Callable
var _layer_label: Callable       # vazio = sem régua
var _buttons: Array = []         # [{node, button}]
var _tooltip: ItemTooltip = null # dica dos nós que têm "tooltip" no info
var _hover_button: Control = null


func setup(m: LayeredMap, describe: Callable, size_of_node := Vector2(190, 70), spacing := 110.0,
		layer_label := Callable()) -> MapView:
	map = m
	_describe = describe
	_layer_label = layer_label
	node_size = size_of_node
	layer_spacing = spacing
	# altura total: o ScrollContainer usa isto para saber quanto dá para rolar
	custom_minimum_size.y = 2 * MARGIN + (map.layers.size() - 1) * layer_spacing + node_size.y
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for layer in map.layers:
		for node in layer:
			var button := MapNodeButton.new().setup(_describe.call(node), _state_of(node), node_size)
			button.pressed.connect(func(): node_chosen.emit(node))
			if button.info.has("tooltip"):
				button.mouse_entered.connect(func():
					_hover_button = button
					_node_tooltip().show_data(button.info.tooltip))
				button.mouse_exited.connect(func():
					if _hover_button == button:
						_hover_button = null
						_node_tooltip().hide_tooltip())
			add_child(button)
			_buttons.append({"node": node, "button": button, "text": null})
	# arte pixelada: um filtro por cima de tudo (linhas, nós, ícones) e, acima dele, os
	# textos (etiquetas de andar e o texto de cada nó, tirado de dentro do botão)
	var texts := PixelArt.attach(self, _draw_layer_texts)
	if Settings.pixel_art:
		for entry in _buttons:
			var holder := Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.size = node_size
			var label: RichTextLabel = entry.button.text_label
			label.reparent(holder, false)
			texts.add_child(holder)
			entry.text = holder
	resized.connect(_layout)
	return self


## A dica fica na cena (não dentro do MapView): o ScrollContainer do mapa cortaria ela.
func _node_tooltip() -> ItemTooltip:
	if _tooltip == null:
		_tooltip = ItemTooltip.new()
		get_tree().current_scene.add_child(_tooltip)
	return _tooltip


func _process(_delta: float) -> void:
	if _tooltip != null and _tooltip.visible:
		if _hover_button == null or not is_instance_valid(_hover_button) \
				or not _hover_button.is_visible_in_tree() \
				or get_viewport().gui_get_hovered_control() != _hover_button:
			_hover_button = null
			_tooltip.hide_tooltip()


func _exit_tree() -> void:
	if _tooltip != null and is_instance_valid(_tooltip):
		_tooltip.queue_free()
		_tooltip = null


## Texto de um elemento com a cor dele, para usar no BBCode dos nós.
static func element_tag(element: String) -> String:
	return "[color=#%s]%s[/color]" % [Elements.color(element).to_html(false), Elements.display(element)]


## Elementos de uma zona: "Madeira + Água", "Madeira" ou "Todos os elementos" (Caos).
static func elements_text(elements: Array, colored := true) -> String:
	if elements.size() >= Elements.ALL.size():
		return TranslationServer.translate("ui.map.all_elements")
	return " + ".join(elements.map(func(e): return element_tag(e) if colored else Elements.display(e)))


## Altura (y) para onde a tela deve rolar: os nós que dá para escolher agora.
func focus_y() -> float:
	var nodes := map.available()
	if nodes.is_empty() and not map.current.is_empty():
		nodes = [map.current]
	return _center(nodes[0]).y if not nodes.is_empty() else size.y


func _state_of(node: Dictionary) -> String:
	if not map.current.is_empty() and node.layer == map.current.layer and node.col == map.current.col:
		return "current"
	if map.is_visited(node):
		return "visited"
	if map.can_choose(node):
		return "available"
	return "locked"


# ---------------------------------------------------------------- posição e desenho

func _left() -> float:
	return MARGIN + (GUTTER if _layer_label.is_valid() else 0.0)


func _node_position(node: Dictionary) -> Vector2:
	var layer: int = node.layer     # tipo explícito: valores de Dictionary são Variant
	var col: int = node.col
	var column_w := (size.x - _left() - MARGIN) / map.columns
	var x := _left() + column_w * (col + 0.5) - node_size.x / 2.0
	var y := MARGIN + (map.layers.size() - 1 - layer) * layer_spacing   # camada 0 embaixo
	return Vector2(x, y)


func _center(node: Dictionary) -> Vector2:
	return _node_position(node) + node_size / 2.0


func _layout() -> void:
	for entry in _buttons:
		entry.button.position = _node_position(entry.node)
		if entry.text:
			entry.text.position = entry.button.position
	queue_redraw()


func _draw() -> void:
	# fundo escuro: as linhas e os nós se destacam (o cinza padrão do Godot apagava as linhas)
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BACKGROUND)
	if _layer_label.is_valid():                     # régua: uma etiqueta por camada
		var font := get_theme_default_font()
		for i in map.layers.size():
			var label: Array = _layer_label.call(i)
			var y := MARGIN + (map.layers.size() - 1 - i) * layer_spacing + node_size.y / 2.0
			var pill := Rect2(MARGIN, y - 14, GUTTER - 16, 28)
			draw_rect(pill, Color(label[1], 0.18))
			draw_rect(pill, label[1], false, PixelArt.line(1.5))
			if not Settings.pixel_art:              # pixelado: o texto vai por cima (_draw_layer_texts)
				draw_string(font, Vector2(pill.position.x, y + 6), label[0], HORIZONTAL_ALIGNMENT_CENTER,
					pill.size.x, 14, label[1])

	for layer in map.layers:
		for node in layer:
			if node.layer + 1 >= map.layers.size():
				continue
			for other in map.layers[node.layer + 1]:
				if not other.col in node.next:
					continue
				var color := COLOR_IDLE
				var width := 3.0
				if map.is_visited(node) and map.is_visited(other):
					color = COLOR_VISITED
					width = 5.0
				elif node == map.current and map.can_choose(other):
					color = COLOR_AVAILABLE
					width = 5.0
				_path_line(_center(node), _center(other), color, width, color == COLOR_IDLE)


## Linha cheia (caminho feito / opções) ou tracejada (o resto do mapa),
## sempre com um contorno escuro por baixo para se destacar do fundo.
func _path_line(a: Vector2, b: Vector2, color: Color, width: float, dashed: bool) -> void:
	draw_line(a, b, COLOR_LINE_SHADOW, width + 4.0, true)
	if dashed:
		draw_dashed_line(a, b, color, width, 10.0, true, true)
	else:
		draw_line(a, b, color, width, true)


## Textos das etiquetas de andar, nítidos por cima do filtro (só com arte pixelada).
func _draw_layer_texts(canvas: Control) -> void:
	if not Settings.pixel_art or not _layer_label.is_valid():
		return
	var font := get_theme_default_font()
	for i in map.layers.size():
		var label: Array = _layer_label.call(i)
		var y := MARGIN + (map.layers.size() - 1 - i) * layer_spacing + node_size.y / 2.0
		canvas.draw_string(font, Vector2(MARGIN, y + 6), label[0], HORIZONTAL_ALIGNMENT_CENTER,
			GUTTER - 16, 14, label[1])
