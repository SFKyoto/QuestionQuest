class_name Backpack
extends RefCounted
## Regras de um grid de itens. Não desenha nada (isso é da UI).
## Usado para a MOCHILA e para o CHÃO: os dois são grids, só muda o tamanho.
## Gema solta pode ficar nos dois, mas fica DESATIVADA (ver Item.disabled_reasons):
## só vale encaixada num socket.

var size: Vector2i
var items: Array = []


func _init(grid_size: Vector2i) -> void:
	size = grid_size


## Itens que contam para o jogo: os que não estão desativados (Item.disabled_reasons).
## Hoje só gema solta é desativada; as encaixadas ficam em item.gems, fora de items.
func active_items() -> Array:
	return items.filter(func(i): return i.is_active(self))


func item_at(cell: Vector2i) -> Item:
	for item in items:
		if cell in item.cells():
			return item
	return null


## O item caberia com a origem em `origin`? (ele mesmo não conta como obstáculo)
func fits(item: Item, origin: Vector2i) -> bool:
	var bounds := Rect2i(Vector2i.ZERO, size)
	for offset in item.shape:
		var cell: Vector2i = origin + offset
		if not bounds.has_point(cell):
			return false
		var other := item_at(cell)
		if other != null and other != item:
			return false
	return true


func place(item: Item, origin: Vector2i) -> bool:
	if not fits(item, origin):
		return false
	item.pos = origin
	if not item in items:
		items.append(item)
	return true


func remove(item: Item) -> void:
	items.erase(item)


func is_empty() -> bool:
	return items.is_empty()


## Junta o que der de `item` em `target` (mesma pilha). Devolve quantos passaram.
static func merge(item: Item, target: Item) -> int:
	if not target.can_stack_with(item):
		return 0
	var moved := mini(item.count, target.max_stack() - target.count)
	target.count += moved
	item.count -= moved
	return moved


## Guarda o item sozinho: primeiro completa pilhas iguais, depois procura um lugar
## livre (testando as 4 rotações). Devolve false se não couber.
func auto_place(item: Item) -> bool:
	for other in items:
		merge(item, other)
	if item.count <= 0:
		return true
	for turn in 4:
		for y in size.y:
			for x in size.x:
				if place(item, Vector2i(x, y)):
					return true
		item.rotate()
	return false


## Soma das quantidades de um item (ex.: moedas).
func total_count(item_id: String) -> int:
	var total := 0
	for item in items:
		if item.def.id == item_id:
			total += item.count
	return total


## Itens que encostam (4 direções) em qualquer célula deste item. Item desativado não conta.
func neighbors(item: Item) -> Array:
	var result := []
	for cell in item.cells():
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var other := item_at(cell + dir)
			if other != null and other != item and other.is_active(self) and not other in result:
				result.append(other)
	return result
