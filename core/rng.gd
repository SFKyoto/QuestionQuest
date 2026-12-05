class_name Rng
extends RefCounted
## Utilidades de sorteio compartilhadas (itens, afixos, skills, moves de inimigo).


## Sorteia um elemento de `pool` com chance proporcional a weight_of(elemento).
static func weighted_pick(pool: Array, weight_of: Callable) -> Dictionary:
	var total := 0.0
	for e in pool:
		total += weight_of.call(e)
	var roll := randf() * total
	for e in pool:
		roll -= weight_of.call(e)
		if roll <= 0.0:
			return e
	return pool.back() if not pool.is_empty() else {}
