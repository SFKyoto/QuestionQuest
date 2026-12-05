class_name ZoneMap
extends LayeredMap
## Submapa de uma zona (estilo Slay the Spire): andares de baixo para cima.
## O último andar tem um nó só, que é o semiboss ou o chefe da zona.
##   kind      -> "fight", "elite" (opcional), "miniboss", "boss" (lutas), "rest" ou "shop".
##                Tipo novo de nó = um nome aqui + uma tela em zone_map_screen.gd.
##   encounter -> nas lutas, o encontro já sorteado, para o mapa mostrar quem vai aparecer

const PATHS := 6
const MIN_PER_LAYER := 3
## Do 2º andar até o antepenúltimo, cada nó tem esta chance de virar loja ou descanso.
const SHOP_CHANCE := 0.12
const REST_CHANCE := 0.08
## Elite opcional: do 3º andar até o antepenúltimo; toda zona tem pelo menos uma.
const ELITE_CHANCE := 0.1
const ELITE_FIRST_LAYER := 2

var zone: Dictionary


## floors 0 = mapa vazio, para restaurar de um save (LayeredMap.restore).
func _init(zone_node := {}, floors := 0, column_count := 5) -> void:
	zone = zone_node
	if floors <= 0:
		return
	_build(floors, column_count, PATHS, MIN_PER_LAYER, true)

	for layer in layers:
		for node in layer:
			node.kind = _kind_for(node.layer, floors)
	_ensure_elite(floors)
	var previous_ids := []                 # evita o mesmo encontro em andares seguidos
	for layer in layers:
		var ids := []
		for node in layer:
			node.encounter = {}
			if node.kind == "shop":
				node.shop_type = Shop.random_type()
			var tags: Array = zone.get("enemy_tags", [])
			var fixed: String = zone.get(node.kind + "_enemy", "") if node.kind in ["boss", "miniboss"] else ""
			if fixed != "":
				node.encounter = Encounters.fixed(node.kind, fixed, zone.elements, zone.level, tags)
			elif node.kind in Encounters.KINDS:
				node.encounter = Encounters.pick(node.kind, zone.elements, zone.level, previous_ids + ids, tags)
				ids.append(node.encounter.get("id", ""))
		previous_ids = ids


## 1º andar: luta. Penúltimo: descanso (antes do semiboss/chefe, como em Slay the Spire).
## Último: o fim da zona. No meio: luta, com chance de loja ou descanso.
func _kind_for(layer: int, floors: int) -> String:
	if layer == floors - 1:
		return zone.end
	if layer == floors - 2:
		return "rest"
	if layer == 0:
		return "fight"
	var roll := randf()
	if roll < SHOP_CHANCE:
		return "shop"
	if roll < SHOP_CHANCE + REST_CHANCE:
		return "rest"
	if layer >= ELITE_FIRST_LAYER and layer < floors - 2 and roll < SHOP_CHANCE + REST_CHANCE + ELITE_CHANCE:
		return "elite"
	return "fight"


## Sem nenhuma elite sorteada, uma luta do meio da zona vira elite (sempre há a escolha).
func _ensure_elite(floors: int) -> void:
	var middle := []
	for layer in layers:
		for node in layer:
			if node.kind == "elite":
				return
			if node.kind == "fight" and node.layer >= ELITE_FIRST_LAYER and node.layer < floors - 2:
				middle.append(node)
	if not middle.is_empty():
		middle.pick_random().kind = "elite"
