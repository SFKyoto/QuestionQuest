class_name Encounters
extends RefCounted
## Monta os encontros dos nós do mapa e diz o quanto os inimigos ficam mais fortes.
##
## A maioria dos encontros é GERADA a partir dos inimigos dos dois elementos da zona:
##   fight -> 1 a 3 inimigos comuns, preferindo misturar os dois elementos,
##            com a "ameaça" somada perto do orçamento do nível
##   elite -> um dos inimigos mais fortes da zona, buffado (semiboss)
##   boss  -> um chefe de um dos elementos; das zonas mais altas em diante, com um ajudante
## Encontros escritos em encounters.json (inclusive de mods) também aparecem,
## quando todos os inimigos deles são dos elementos da zona:
##   kind -> "fight" (padrão), "elite", "miniboss" ou "boss";  tier -> nível mínimo da zona
##   miniboss = o semiboss que fecha a zona (um inimigo forte "buffado");
##   elite    = nó opcional no meio da zona: luta mais dura que a comum, mais fraca que o
##              miniboss, com recompensa entre as duas e uma relíquia.
##
## Em enemies.json, "role" diz onde o inimigo pode aparecer:
##   "normal" (padrão: lutas, elites e miniboss), "elite" (só elites e miniboss), "boss" (só chefe).
## O Registry calcula "_threat" (vida + 4 × maior ataque) e, nos encontros, "_elements".

const KINDS := ["fight", "elite", "miniboss", "boss"]
const ROLES := ["normal", "elite", "boss", "special"]

## Força extra por nível de zona acima do 1 (+15% de vida, +8% de ataque/bloqueio).
const HP_PER_LEVEL := 0.15
const DAMAGE_PER_LEVEL := 0.08
## Semiboss: um inimigo comum "buffado".
const MINIBOSS_HP := 1.6
const MINIBOSS_DAMAGE := 1.3
## Elite opcional: time de luta com orçamento maior e um pouco mais forte.
const ELITE_HP := 1.2
const ELITE_DAMAGE := 1.1
const ELITE_BUDGET := 1.4

## Orçamento de ameaça de uma luta comum: BASE no nível 1, +PER_LEVEL a cada nível.
const BASE_BUDGET := 90.0
const BUDGET_PER_LEVEL := 12.0
const MAX_ENEMIES := 3
## Penalidades na escolha do time (fração do orçamento somada ao "erro"):
const SOLO_PENALTY := 0.25        # luta com um inimigo só
const UNMIXED_PENALTY := 0.4      # 2+ inimigos, mas todos do mesmo elemento
## A partir deste nível o chefe vem com um ajudante do outro elemento.
const BOSS_HELPER_LEVEL := 4
## Ranks (ranks.json): peso de um inimigo no sorteio de uma luta no nível L da zona =
## weight + weight_per_level × (L − 1), a partir de min_level (antes disso, 0). Comuns
## ficam mais raros e veteranos/ancestrais aparecem do meio para o fim.

## Chance de usar um encontro escrito à mão quando existe um que combina com a zona.
const AUTHORED_CHANCE := 0.3


## Encontro para um nó. `avoid` = ids a evitar (andares vizinhos), se der.
## `tags` (subtema da zona): só inimigos com alguma delas; se não houver nenhum, ignora.
static func pick(kind: String, elements: Array, level: int, avoid: Array = [], tags: Array = []) -> Dictionary:
	var authored := _authored(kind, elements, level, avoid, tags)
	if not authored.is_empty() and randf() < AUTHORED_CHANCE:
		return authored
	var generated := {}
	for attempt in 6:
		generated = generate(kind, elements, level, tags)
		if not generated.get("id", "") in avoid:
			break
	if not generated.is_empty():
		return generated
	return authored


## Fim de zona com inimigo fixo (subtema): ele, mais um ajudante da zona nos níveis altos.
static func fixed(kind: String, enemy_id: String, elements: Array, level: int, tags: Array = []) -> Dictionary:
	var main := Registry.get_def("enemies", enemy_id)
	if main.is_empty():
		return pick(kind, elements, level, [], tags)
	var ids := [enemy_id]
	if kind == "boss" and level >= BOSS_HELPER_LEVEL:
		var helpers := _enemies(elements, ["normal"], level, tags)
		if not helpers.is_empty():
			ids.append(Rng.weighted_pick(helpers, func(e): return rank_weight(e, level)).id)
	var found := []
	for id in ids:
		var el: String = Registry.get_def("enemies", id).element
		if not el in found:
			found.append(el)
	return {"id": "fixed:%s:%s" % [kind, enemy_id], "kind": kind, "tier": level, "enemies": ids,
		"_elements": found, "fixed": true}


## Multiplicadores dos inimigos: {hp, damage}.
static func scale(kind: String, level: int) -> Dictionary:
	var hp := 1.0 + HP_PER_LEVEL * (level - 1)
	var damage := 1.0 + DAMAGE_PER_LEVEL * (level - 1)
	if kind == "miniboss":
		hp *= MINIBOSS_HP
		damage *= MINIBOSS_DAMAGE
	elif kind == "elite":
		hp *= ELITE_HP
		damage *= ELITE_DAMAGE
	return {"hp": hp, "damage": damage}


## "Slime de Tinta, Broto Traquinas" (nomes traduzidos dos inimigos do encontro).
static func enemy_names(encounter: Dictionary) -> String:
	return ", ".join(encounter.get("enemies", []).map(
		func(id): return Registry.display_name("enemies", id)))


# ---------------------------------------------------------------- geração

static func generate(kind: String, elements: Array, level: int, tags: Array = []) -> Dictionary:
	var team: Array = []
	match kind:
		"fight":
			team = _fight_team(elements, level, 1.0, ["normal"], tags)
		"elite":
			team = _fight_team(elements, level, ELITE_BUDGET, ["normal", "elite"], tags)
		"miniboss":
			team = _miniboss_team(elements, level, tags)
		"boss":
			team = _boss_team(elements, level, tags)
	if team.is_empty():
		return {}
	var ids: Array = team.map(func(e): return e.id)
	var found := []
	for e in team:
		if not e.element in found:
			found.append(e.element)
	var sorted_ids := ids.duplicate()
	sorted_ids.sort()
	return {"id": "gen:%s:%s" % [kind, "+".join(sorted_ids)], "kind": kind, "tier": level,
		"enemies": ids, "_elements": found}


## Sorteia vários times e fica com o melhor: ameaça perto do orçamento e,
## com 2 ou mais inimigos, pelo menos dois elementos da zona (se a zona tiver dois).
static func _fight_team(elements: Array, level: int, budget_mult := 1.0, roles := ["normal"], tags: Array = []) -> Array:
	var pool := _pool(elements, roles, level, tags)
	if pool.is_empty():
		return []
	var available := elements.filter(func(el): return pool.any(func(e): return e.element == el)).size()
	var budget := (BASE_BUDGET + BUDGET_PER_LEVEL * (level - 1)) * budget_mult
	var best := []
	var best_score := INF
	for attempt in 40:
		var team := []
		for i in randi_range(1, MAX_ENEMIES):
			team.append(Rng.weighted_pick(pool, func(e): return rank_weight(e, level)))
		var threat := 0.0
		for e in team:
			threat += e._threat
		var score := absf(threat - budget) * randf_range(0.8, 1.2)   # um pouco de sorte
		var kinds := []
		for e in team:
			if not e.element in kinds:
				kinds.append(e.element)
		var mixed := kinds.size() >= mini(2, available)
		if team.size() == 1:
			score += budget * SOLO_PENALTY
		elif not mixed:
			score += budget * UNMIXED_PENALTY
		if score < best_score:
			best = team
			best_score = score
	return best


## Um dos 3 mais fortes da zona (comuns ou de elite).
static func _miniboss_team(elements: Array, level: int, tags: Array = []) -> Array:
	var pool := _pool(elements, ["normal", "elite"], level, tags)
	pool.sort_custom(func(a, b): return a._threat > b._threat)
	return [pool.slice(0, 3).pick_random()] if not pool.is_empty() else []


static func _boss_team(elements: Array, level: int, tags: Array = []) -> Array:
	var bosses := _pool(elements, ["boss"], level, tags)
	if bosses.is_empty():
		return []
	var boss: Dictionary = bosses.pick_random()
	var team := [boss]
	if level >= BOSS_HELPER_LEVEL:
		var other := elements.filter(func(el): return el != boss.element)
		var helpers := _enemies(other if not other.is_empty() else elements, ["normal"], level, tags)
		if helpers.is_empty():
			helpers = _enemies(other if not other.is_empty() else elements, ["normal"], level)
		if not helpers.is_empty():
			team.append(Rng.weighted_pick(helpers, func(e): return rank_weight(e, level)))
	return team


## Inimigos de algum destes elementos com algum destes papéis, que o rank deixa
## aparecer neste nível (peso > 0) e, com `tags`, que tenham alguma delas.
static func _enemies(elements: Array, roles: Array, level: int, tags: Array = []) -> Array:
	return Registry.all("enemies").filter(func(e):
		return e.element in elements and e.get("role", "normal") in roles and rank_weight(e, level) > 0.0 \
			and (tags.is_empty() or e.get("tags", []).any(func(t): return t in tags)))


## Os inimigos possíveis, afrouxando quando não há nenhum: sem as tags, depois sem os elementos.
static func _pool(elements: Array, roles: Array, level: int, tags: Array) -> Array:
	var pool := _enemies(elements, roles, level, tags)
	if pool.is_empty() and not tags.is_empty():
		pool = _enemies(elements, roles, level)
	if pool.is_empty():
		pool = _enemies(Elements.ALL, roles, level)
	return pool


## Peso do inimigo no sorteio pelo rank dele, no nível da zona.
static func rank_weight(enemy: Dictionary, level: int) -> float:
	var r := Registry.rank_of(enemy)
	if level < int(r.get("min_level", 1)):
		return 0.0
	return maxf(0.0, float(r.get("weight", 100)) + float(r.get("weight_per_level", 0)) * (level - 1))


## Encontro escrito à mão cujos inimigos são todos dos elementos da zona (e, com
## `tags`, todos com alguma delas).
static func _authored(kind: String, elements: Array, level: int, avoid: Array, tags: Array = []) -> Dictionary:
	var pool := Registry.all("encounters").filter(func(e):
		return e.kind == kind and e.tier <= level and not e.id in avoid \
			and e._elements.all(func(el): return el in elements) \
			and (tags.is_empty() or e.enemies.all(func(id): return Registry.get_def("enemies", id).get("tags", []).any(func(t): return t in tags))))
	return pool.pick_random() if not pool.is_empty() else {}
