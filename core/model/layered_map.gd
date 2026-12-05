class_name LayeredMap
extends RefCounted
## Mapa em camadas: a base do mapa global (WorldMap, camadas = zonas) e do
## submapa de cada zona (ZoneMap, camadas = andares). Não desenha nada (isso é do MapView).
##
## layers[i] = nós da camada i, da coluna menor para a maior. Cada nó é um Dictionary com:
##   layer -> índice da camada (0 = a de baixo, onde o jogador começa)
##   col   -> coluna (0 a columns - 1)
##   next  -> colunas da camada seguinte que este nó alcança
## O jogador começa antes da camada 0 e sobe uma camada por escolha.

var columns := 5
var layers: Array = []
var current: Dictionary = {}   # nó onde o jogador está ({} = ainda não entrou no mapa)
var path: Array = []           # nós já visitados, em ordem


## Nós que podem ser escolhidos agora: a camada 0 no começo, depois os ligados ao atual.
func available() -> Array:
	if current.is_empty():
		return layers[0] if not layers.is_empty() else []
	if current.layer + 1 >= layers.size():
		return []
	return layers[current.layer + 1].filter(func(n): return n.col in current.next)


func can_choose(node: Dictionary) -> bool:
	return available().any(func(n): return n.layer == node.layer and n.col == node.col)


func choose(node: Dictionary) -> bool:
	if not can_choose(node):
		return false
	current = node
	path.append(node)
	return true


## Chegou na última camada?
func is_finished() -> bool:
	return not current.is_empty() and current.layer == layers.size() - 1


func is_visited(node: Dictionary) -> bool:
	return path.any(func(n): return n.layer == node.layer and n.col == node.col)


func middle_col() -> int:
	return int(columns / 2.0)


## Nó da camada/coluna ({} se não existe).
func node_at(layer: int, col: int) -> Dictionary:
	if layer < 0 or layer >= layers.size():
		return {}
	for n in layers[layer]:
		if n.col == col:
			return n
	return {}


# ---------------------------------------------------------------- salvar (RunSave)

## O mapa em dados simples. Nós guardam itens da loja (estoque): vão como Item.to_save;
## a área da loja na tela ("shop_area") é refeita a partir do estoque.
## O nó atual e o caminho vão como [camada, coluna].
func to_save() -> Dictionary:
	var saved_layers := []
	for layer in layers:
		var saved := []
		for node in layer:
			var n: Dictionary = node.duplicate(true)
			n.erase("shop_area")
			if node.has("stock"):
				n.stock = node.stock.map(func(e): return {"item": e.item.to_save(), "price": e.price, "sold": e.sold})
			saved.append(n)
		saved_layers.append(saved)
	return {
		"columns": columns, "layers": saved_layers,
		"current": [current.layer, current.col] if not current.is_empty() else [],
		"path": path.map(func(n): return [n.layer, n.col]),
	}


func restore(data: Dictionary) -> void:
	columns = int(data.get("columns", columns))
	layers = data.get("layers", []).duplicate(true)
	for layer in layers:
		for node in layer:
			if node.has("stock"):
				var stock := []
				for e in node.stock:
					var item := Item.from_save(e.item)
					if item:
						stock.append({"item": item, "price": e.price, "sold": e.sold})
				node.stock = stock
	var at: Array = data.get("current", [])
	current = node_at(at[0], at[1]) if at.size() == 2 else {}
	path = []
	for p in data.get("path", []):
		var n := node_at(p[0], p[1])
		if not n.is_empty():
			path.append(n)


# ---------------------------------------------------------------- geração

## Gera o mapa por CAMINHOS, como em Slay the Spire: `paths` caminhos sobem da
## camada 0 até o topo, e cada passo vai para a coluna igual ou uma vizinha.
## Os nós são os pontos por onde algum caminho passou; as ligações são os passos.
## Por isso: cada nó liga a 1-3 nós próximos, as linhas nunca se cruzam e, para ir
## da direita para a esquerda, é preciso passar pelo meio.
## Repete o sorteio até toda camada ter pelo menos `min_nodes` nós.
## single_top: a última camada é um nó só no meio (semiboss/chefe), ligado a toda a camada anterior.
func _build(layer_count: int, column_count: int, paths: int, min_nodes: int, single_top: bool) -> void:
	columns = column_count
	for attempt in 200:
		_build_once(layer_count, paths, single_top)
		if _every_layer_has(min_nodes, single_top):
			break
	current = {}
	path.clear()


func _build_once(layer_count: int, paths: int, single_top: bool) -> void:
	var by_col := []                     # por camada: {col -> nó}, só durante a geração
	for i in layer_count:
		by_col.append({})
	var path_layers := layer_count - 1 if single_top else layer_count

	for p in paths:
		var col := randi() % columns
		_node_at(by_col, 0, col)
		for layer in path_layers - 1:
			var options := [col - 1, col, col + 1].filter(func(c): return c >= 0 and c < columns)
			options.shuffle()
			var next_col := col          # seguir reto nunca cruza outra linha
			for option in options:
				if not _crosses(by_col[layer], col, option):
					next_col = option
					break
			var node := _node_at(by_col, layer, col)
			if not next_col in node.next:
				node.next.append(next_col)
			_node_at(by_col, layer + 1, next_col)
			col = next_col

	if single_top:
		var top := _node_at(by_col, layer_count - 1, middle_col())
		for node in by_col[layer_count - 2].values():
			node.next = [top.col]

	layers.clear()
	for layer_dict in by_col:
		var cols: Array = layer_dict.keys()
		cols.sort()
		var layer := []
		for c in cols:
			layer_dict[c].next.sort()
			layer.append(layer_dict[c])
		layers.append(layer)


## Pega o nó da camada/coluna, criando se ainda não existir.
func _node_at(by_col: Array, layer: int, col: int) -> Dictionary:
	if not by_col[layer].has(col):
		by_col[layer][col] = {"layer": layer, "col": col, "next": []}
	return by_col[layer][col]


## A ligação from_col -> to_col cruzaria alguma ligação que já existe nesta camada?
func _crosses(layer_dict: Dictionary, from_col: int, to_col: int) -> bool:
	for node in layer_dict.values():
		for other_to in node.next:
			if (from_col < node.col and to_col > other_to) or (from_col > node.col and to_col < other_to):
				return true
	return false


func _every_layer_has(min_nodes: int, single_top: bool) -> bool:
	for i in layers.size():
		if single_top and i == layers.size() - 1:
			continue
		if layers[i].size() < min_nodes:
			return false
	return true
