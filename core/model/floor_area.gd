class_name FloorArea
extends RefCounted
## O CHÃO: uma área SEM GRADE ao lado da mochila, no estilo Backpack Hero.
## Cada item fica numa posição livre (item.floor_pos, em casas, pode ser fracionária),
## e itens podem se sobrepor. O que chega sozinho (recompensas, moedas, compras) é
## espalhado por auto_place, que procura um canto vazio. Não desenha nada (isso é da UI).
##
## A área some quando o jogador anda (Game.clear_floor).

const SIZE := Vector2(6, 5)     # tamanho padrão da área, em casas
const STEP := 0.5               # passo da procura por espaço vazio em auto_place

var items: Array = []           # ordem = ordem de desenho (o último fica por cima)
var size := SIZE                # tamanho DESTA área (o chão e as ofertas podem diferir)


func _init(area_size := SIZE) -> void:
	size = area_size


func is_empty() -> bool:
	return items.is_empty()


func remove(item: Item) -> void:
	items.erase(item)


## Soma das quantidades de um item (ex.: moedas).
func total_count(item_id: String) -> int:
	var total := 0
	for item in items:
		if item.def.id == item_id:
			total += item.count
	return total


## Item sob um ponto (em casas). Com sobreposição, vale o de cima.
func item_at(point: Vector2) -> Item:
	for i in range(items.size() - 1, -1, -1):
		var item: Item = items[i]
		for offset in item.shape:
			if Rect2(item.floor_pos + Vector2(offset), Vector2.ONE).has_point(point):
				return item
	return null


## Põe o item em `pos` (canto do item), sem sair da área, e por cima dos outros.
## Sempre cabe: no chão não há grade nem bloqueio.
func place(item: Item, pos: Vector2) -> void:
	var extent := _extent(item)
	item.floor_pos = Vector2(
		clampf(pos.x, 0.0, maxf(0.0, size.x - extent.x)),
		clampf(pos.y, 0.0, maxf(0.0, size.y - extent.y)))
	items.erase(item)
	items.append(item)


## Guarda o item sozinho: primeiro completa pilhas iguais (moedas), depois procura um
## lugar sem sobreposição; se não houver, cai num lugar qualquer por cima dos outros.
func auto_place(item: Item) -> bool:
	for other in items:
		Backpack.merge(item, other)
	if item.count <= 0:
		return true
	var extent := _extent(item)
	var y := 0.0
	while y <= size.y - extent.y:
		var x := 0.0
		while x <= size.x - extent.x:
			if not _overlaps(item, Vector2(x, y)):
				place(item, Vector2(x, y))
				return true
			x += STEP
		y += STEP
	place(item, Vector2(randf() * (size.x - extent.x), randf() * (size.y - extent.y)))
	return true


## Largura e altura do item, em casas.
static func _extent(item: Item) -> Vector2:
	var size := Vector2.ZERO
	for offset in item.shape:
		size.x = maxf(size.x, offset.x + 1)
		size.y = maxf(size.y, offset.y + 1)
	return size


func _overlaps(item: Item, pos: Vector2) -> bool:
	for other in items:
		if other == item:
			continue
		for a in item.shape:
			var ra := Rect2(pos + Vector2(a), Vector2.ONE)
			for b in other.shape:
				if ra.intersects(Rect2(other.floor_pos + Vector2(b), Vector2.ONE)):
					return true
	return false
