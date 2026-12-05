class_name FloorView
extends Control
## Desenha uma área livre (um FloorArea): o chão, com itens soltos onde foram largados,
## ou as OFERTAS (loja/escolha), presas no lugar delas (anchored). Opções de recompensa
## ganham um contorno que pulsa; itens que voltam para o lugar voam até ele (fly).
## Como o GridView, só avisa o BackpackPanel dos cliques; quem decide é o painel.

signal pressed(view: Control, global_point: Vector2, button: int)
signal hovered(item: Item)

const REWARD_COLOR := Color(0.55, 0.85, 1.0)

var container: FloorArea
var panel: BackpackPanel
## Loja: Callable(item) -> preço; desenha o preço sobre cada item (inválido = chão comum).
var price_of := Callable()
## Ofertas: os itens têm lugar fixo; não mostra onde o item da mão "cairia".
var anchored := false
const FLY_MS := 260.0
var _fly := {}                  # item -> {from: Vector2 (local), t: ms}
var cell_size := 64
var _hover: Item = null


func setup(area: FloorArea, owner_panel: BackpackPanel, size_px: int) -> FloorView:
	container = area
	panel = owner_panel
	cell_size = size_px
	refresh_size()
	mouse_exited.connect(func():
		_hover = null
		hovered.emit(null)
		queue_redraw())
	PixelArt.attach(self, _draw_labels)             # arte pixelada (opção) + textos nítidos
	return self


## Textos (nome, pilha, preço) por cima do filtro de arte pixelada.
func _draw_labels(canvas: Control) -> void:
	for item: Item in container.items:
		var origin := _origin_of(item)
		ItemArt.draw_labels(canvas, item, origin, cell_size)
		if price_of.is_valid():
			_draw_price(canvas, origin, int(price_of.call(item)))


## Onde o item está sendo desenhado agora (considera o voo de volta).
func _origin_of(item: Item) -> Vector2:
	var origin := item.floor_pos * cell_size
	if _fly.has(item):
		var k: float = (Time.get_ticks_msec() - int(_fly[item].t)) / FLY_MS
		if k < 1.0:
			origin = _fly[item].from.lerp(origin, ease(k, 0.4))
	return origin


func refresh_size() -> void:
	custom_minimum_size = container.size * cell_size
	queue_redraw()


## Ponto do chão (em casas) sob uma posição da tela.
func point_at_global(global_point: Vector2) -> Vector2:
	return (global_point - global_position) / cell_size


func has_global_point(global_point: Vector2) -> bool:
	return get_global_rect().has_point(global_point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var item := container.item_at(event.position / cell_size)
		if item != _hover:
			_hover = item
			hovered.emit(item)
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		pressed.emit(self, get_global_mouse_position(), event.button_index)


func _process(_delta: float) -> void:
	if (not Game.pending_reward.is_empty() or not _fly.is_empty()) and is_visible_in_tree():
		queue_redraw()                              # opções pulsando / itens voando


## O item volta voando de um ponto da tela até o lugar dele nesta área.
func fly(item: Item, from_global: Vector2) -> void:
	_fly[item] = {"from": from_global - global_position, "t": Time.get_ticks_msec()}
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.12)
	style.border_color = Color(0.35, 0.35, 0.4)
	style.set_border_width_all(int(PixelArt.line(1.0)))
	style.set_corner_radius_all(10)
	draw_style_box(style, area)
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 250.0)
	var now := Time.get_ticks_msec()
	for item: Item in container.items:
		var origin := item.floor_pos * cell_size
		if _fly.has(item):
			var k: float = (now - int(_fly[item].t)) / FLY_MS
			if k >= 1.0:
				_fly.erase(item)
			else:
				origin = _fly[item].from.lerp(origin, ease(k, 0.4))
		ItemArt.draw(self, item, origin, cell_size)
		if not anchored and panel.is_gem_host(item):            # escolhendo de onde tirar a gema
			ItemArt.outline(self, item, origin, cell_size, BackpackPanel.PICK_COLOR, 3.0)
		elif Game.is_reward_option(item):
			ItemArt.outline(self, item, origin, cell_size, Color(REWARD_COLOR, pulse), 3.0)
		elif item == _hover and panel.held == null:
			ItemArt.outline(self, item, origin, cell_size, Color(1, 1, 1, 0.6), 2.0)
	# item da mão sobre o chão: onde ele cairia (na loja: ele seria vendido, não desenha)
	var mouse := get_global_mouse_position()
	if panel.held and has_global_point(mouse) and not anchored:
		var pos := point_at_global(mouse) - panel.grab_offset
		ItemArt.draw(self, panel.held, pos * cell_size, cell_size, true, 0.7)


## Etiqueta de preço no canto do item; vermelha se o ouro não dá.
func _draw_price(canvas: Control, origin: Vector2, price: int) -> void:
	var font := get_theme_default_font()
	var text := "%d" % price
	# embaixo, à esquerda (em cima fica o nome do item)
	var box := Rect2(origin + Vector2(2, cell_size - 19), Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8, 17))
	canvas.draw_rect(box, Color(0, 0, 0, 0.75))
	var color := Color(1, 0.85, 0.4) if Game.gold() >= price else Color(1, 0.45, 0.4)
	canvas.draw_string(font, box.position + Vector2(4, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
