class_name WorldMap
extends LayeredMap
## Mapa global (estilo FTL, desenhado na vertical): cada nó é uma ZONA.
##   elements -> par de elementos da zona; os inimigos dela são desses elementos
##   level    -> nível da zona (1 a 9): deixa os inimigos mais fortes
##   end      -> o que fecha a zona: "miniboss" (semiboss + tesouro) ou "boss" (chefe)
##   theme / subtheme -> tema de zona (ZoneThemes); o tema pode trocar os elementos,
##               e o subtema traz enemy_tags e um chefe/semiboss fixo (boss_enemy, miniboss_enemy)

const PATHS := 6         # caminhos sorteados na geração (mais caminhos = mais nós por camada)
const MIN_PER_LAYER := 3


## zone_count 0 = mapa vazio, para restaurar de um save (LayeredMap.restore).
func _init(zone_count := 0, boss_every := 3, column_count := 5) -> void:
	if zone_count <= 0:
		return
	_build(zone_count, column_count, PATHS, MIN_PER_LAYER, false)
	for layer in layers:
		var pairs := _all_pairs()
		pairs.shuffle()                       # zonas da mesma camada nunca repetem o par
		for node in layer:
			node.elements = pairs.pop_back()
			node.level = node.layer + 1
			var is_last: bool = node.layer == zone_count - 1
			node.end = "boss" if is_last or node.level % boss_every == 0 else "miniboss"
			node.merge(ZoneThemes.roll(node.level, node.end), true)


## Os 10 pares possíveis de elementos diferentes.
static func _all_pairs() -> Array:
	var pairs := []
	for i in Elements.ALL.size():
		for j in range(i + 1, Elements.ALL.size()):
			pairs.append([Elements.ALL[i], Elements.ALL[j]])
	return pairs
