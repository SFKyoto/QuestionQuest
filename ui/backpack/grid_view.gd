class_name GridView
extends Control
## Desenha a MOCHILA (um Backpack, com grade) e avisa o BackpackPanel quando o jogador
## clica. O chão, sem grade, é o FloorView. Quem decide o que acontece é o painel, porque o item "na mão"
## pode ir de um grid para o outro. As regras do grid ficam em Backpack.

signal pressed(view: Control, global_point: Vector2, button: int)
signal hovered(item: Item)

var container: Backpack
var panel: BackpackPanel         # dono do item "na mão" (held) e do ponto de pega (grab)
var cell_size := 52
var _hover_cell := Vector2i(-1, -1)


func setup(grid: Backpack, owner_panel: BackpackPanel, size_px: int) -> GridView:
	container = grid
	panel = owner_panel
	cell_size = size_px
	refresh_size()
	mouse_exited.connect(func():
		_hover_cell = Vector2i(-1, -1)
		hovered.emit(null)
		queue_redraw())
	PixelArt.attach(self, _draw_labels)             # arte pixelada (opção) + textos nítidos
	return self


## Textos por cima do filtro de arte pixelada.
func _draw_labels(canvas: Control) -> void:
	for item: Item in container.items:
		ItemArt.draw_labels(canvas, item, Vector2(item.pos) * cell_size, cell_size)


## A mochila pode crescer (loja); chame depois de mudanças.
func refresh_size() -> void:
	custom_minimum_size = Vector2(container.size * cell_size)
	queue_redraw()


func cell_at_global(global_point: Vector2) -> Vector2i:
	return Vector2i(((global_point - global_position) / cell_size).floor())


func has_global_point(global_point: Vector2) -> bool:
	return get_global_rect().has_point(global_point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := Vector2i((event.position / cell_size).floor())
		if cell != _hover_cell:
			_hover_cell = cell
			hovered.emit(container.item_at(cell))
	elif event is InputEventMouseButton and event.pressed:
		pressed.emit(self, get_global_mouse_position(), event.button_index)


# ---------------------------------------------------------------- desenho

func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell * cell_size), Vector2(cell_size, cell_size))


func _draw() -> void:
	for y in container.size.y:
		for x in container.size.x:
			var r := _cell_rect(Vector2i(x, y))
			draw_rect(r, Color(0.13, 0.13, 0.16))
			draw_rect(r, Color(0.35, 0.35, 0.4), false, PixelArt.line(1.0))
	for item: Item in container.items:
		ItemArt.draw(self, item, Vector2(item.pos) * cell_size, cell_size, item.is_active(container))
		if panel.is_gem_host(item):                               # escolhendo de onde tirar a gema
			ItemArt.outline(self, item, Vector2(item.pos) * cell_size, cell_size, BackpackPanel.PICK_COLOR, 3.0)
	var mouse_inside := has_global_point(get_global_mouse_position())
	var cell := cell_at_global(get_global_mouse_position())
	if panel.held and mouse_inside:
		_draw_preview(cell)
		if container.fits(panel.held, cell - panel.grab_cell):    # quem seriam os vizinhos ali
			var cells: Array = panel.held.shape.map(func(o): return cell - panel.grab_cell + o)
			_outline_neighbors(cells, panel.held)
	elif mouse_inside and container.item_at(cell):            # vizinhos do item sob o mouse
		var item := container.item_at(cell)
		_outline_neighbors(item.cells(), item)


## Contorno nos itens que encostam nestas células (as de `subject`, o item sob o mouse
## ou na mão). A cor diz o que o vizinho faz com as cartas dele pelo Wu Xing:
## verde = alimenta (soma poder), vermelho = controla (tira), amarelo = neutro.
const NEUTRAL := Color(1, 0.85, 0.3)
const FEEDS := Color(0.45, 0.95, 0.45)
const OVERCOMES := Color(1, 0.4, 0.4)

func _outline_neighbors(cells: Array, subject: Item) -> void:
	var exclude := subject
	var found := []
	for c in cells:
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var other := container.item_at(c + dir)
			if other and other != exclude and other.is_active(container) and not other in found and not (c + dir) in cells:
				found.append(other)
	var elements := subject.elements() if subject else []
	for other in found:
		var delta := 0
		for e in elements:
			delta += Deck.wuxing_delta(e, other.elements())
		var color := FEEDS if delta > 0 else (OVERCOMES if delta < 0 else NEUTRAL)
		for oc in other.cells():
			draw_rect(_cell_rect(oc).grow(-1), color, false, 3.0)


## Onde o item da mão cairia: verde = pode soltar, vermelho = não pode,
## azul = vai trocar de lugar com o item que está ali.
func _draw_preview(cell: Vector2i) -> void:
	var held := panel.held
	var good := Color(0.3, 1, 0.3, 0.45)
	var bad := Color(1, 0.3, 0.3, 0.45)
	var swap := Color(0.3, 0.6, 1, 0.45)
	var target := container.item_at(cell)
	if target and ((held.is_gem() and target.free_sockets() > 0) or target.can_stack_with(held)):
		for c in target.cells():
			draw_rect(_cell_rect(c), good)
		return
	var origin := cell - panel.grab_cell
	var color := bad
	if container.fits(held, origin):
		color = good
	elif panel.swap_target(container, origin) != null:
		color = swap
	for offset in held.shape:
		draw_rect(_cell_rect(origin + offset).grow(-3), color)
