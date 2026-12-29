class_name ItemFactory
extends RefCounted
## Cria instâncias de Item: sorteia raridade, sockets, cartas, afixos e skills.
##
## Orçamento (rarities.json): a raridade do item dá um total de pontos ("budget") e
## tudo no item gasta pontos: cartas, skills, afixos e sockets (SOCKET_COST cada).
## Uma carta/skill/afixo custa os "points" da raridade DELE; "points" no próprio
## JSON vence (afixos negativos, "maldições", têm points < 0). O sorteio:
##   1. paga o que é fixo no item (cartas, skills, sockets) e os sockets e as cartas
##      sorteados ("random_cards", por tag)
##   2. sorteia afixos e skills (com peso) que caibam no que sobrou + "debt" da raridade,
##      até acabar o orçamento ou os espaços (máximo de "affixes" e "skills" da raridade)
##   3. se ficou negativo, sorteia maldições até voltar a 0 ou mais
##   4. aceita se sobrar entre 0 e "slack"; senão rerola. Cada reroll aceita
##      SLACK_GROWTH a mais de sobra, então sempre termina (no limite, fica o melhor).
## Não há mais trava de tier: um item comum pode ter uma skill rara, se couber.
## Piso: automático pelo orçamento, ou "min_rarity" no item para escolher na mão (ver min_tier).
## Raridade "fixed" (Exótico): o item é único e fixo, como relíquia e gema: nada é
## sorteado, nunca sai por sorteio de raridade e só aparece uma vez por run.
##
## Requisitos (afixos e skills sorteados): só aparece o que faz sentido no item.
## Ficam no JSON do afixo ou da skill, para o jogo base e os mods usarem igual:
##   "requires": {"cards": true}                   o item precisa ter alguma carta
##   "requires": {"elements": ["fire", "water"]}   precisa ter carta de UM desses elementos
##   "requires": {"tags": ["poison"]}              precisa ter carta com UMA dessas tags
## Em skills com parâmetro, "{element}" vira o elemento da referência: a Fúria Elemental
## tem "requires": {"elements": ["{element}"]}, e o afixo "Verdejante" (element "wood")
## só cai em item com carta de Madeira. Ver meets_requirements.
##
## Cartas sorteadas: "random_cards": [{"tags": [todas], "any": [uma delas]}], uma
## carta por entrada. Tags de carta: as do JSON + as derivadas (ver Registry._card_tags).
##
## Tags de ITEM (o "tags" do item: "sword", "boots", "armor"...) são o que ele É. Cartas,
## afixos e skills dizem em que itens podem entrar com "item_tags" (o item precisa ter
## UMA delas): "Corte" com "item_tags": ["sword"] só cai em espada; "Chute" com
## ["legs"] só em botas. Vale para cartas sorteadas, afixos (inclusive as cartas que o
## afixo traz) e skills. Sem "item_tags", cabe em qualquer item.
## Tema da run (Game.tag_weights, de relíquias e builds): multiplica a chance de CAIR
## item com aquela tag (random_loot), até THEME_MAX. Ex.: {"sword": 2} = espadas 2×.

const COINS := "base:coins"
const SOCKET_COST := 2
const SLACK_GROWTH := 1
const MAX_ATTEMPTS := 20
const THEME_MAX := 5.0


## Moedas somando `amount`, em quantas pilhas forem precisas.
static func coins(amount: int) -> Array:
	var stacks := []
	while amount > 0:
		var stack := create(COINS)
		if stack == null:
			break
		stack.count = mini(amount, stack.max_stack())
		amount -= stack.count
		stacks.append(stack)
	return stacks


static func create(item_id: String, forced_tier: int = -1) -> Item:
	var definition := Registry.get_def("items", item_id)
	if definition.is_empty():
		push_error("Item inexistente: " + item_id)
		return null
	if definition.get("kind", "item") in ["gem", "gold", "relic"] or is_fixed(definition):
		var fixed := Item.new(definition)
		fixed.rarity = Registry.rarity_of(definition)   # gema/moeda/relíquia: fixa, sem sorteios
		return fixed

	var rarity := _roll_rarity(forced_tier, min_tier(definition))
	var best: Item = null
	for attempt in MAX_ATTEMPTS:
		var item := _roll_item(definition, rarity)
		var slack := int(rarity.get("slack", 1)) + attempt * SLACK_GROWTH
		if item.budget_left >= 0 and item.budget_left <= slack:
			return item
		if best == null or _gap(item) < _gap(best):
			best = item
	return best


## Item "de fábrica" para a build inicial: raridade mais baixa que ele aceita, sem
## afixos, skills ou sockets sorteados; só as cartas sorteadas ("random_cards") entram.
## Gema, moeda, relíquia e Exótico saem como sempre (fixos).
static func plain(item_id: String) -> Item:
	var definition := Registry.get_def("items", item_id)
	if definition.is_empty():
		push_error("Item inexistente: " + item_id)
		return null
	if definition.get("kind", "item") != "item" or is_fixed(definition):
		return create(item_id)
	var item := Item.new(definition)
	item.rarity = _roll_rarity(0, min_tier(definition))
	for slot in definition.get("random_cards", []):
		var card := _random_card(slot, definition)
		if not card.is_empty():
			item.cards.append(card.id)
	return item


## Item aleatório para recompensa (respeita "drop" e "weight" do item).
## min_tier >= 0: a raridade é no mínimo essa (tesouros). Gemas mantêm a raridade fixa delas.
## kind_filter: "" (qualquer coisa), "item" (equipamento: sem gema) ou "gem".
## Itens únicos (Exótico) que o jogador já tem não caem de novo.
## Itens com "drops_from" nunca entram aqui: só caem do inimigo deles (enemy_drops).
static func random_loot(min_tier: int = -1, kind_filter := "") -> Item:
	var owned := _owned_ids()
	var pool := Registry.all("items").filter(func(d):
		var kind: String = d.get("kind", "item")
		return d.get("drop", true) and not d.get("locked", false) and kind != "relic" and kind != "gold" and not d.has("drops_from") \
			and (kind_filter == "" or kind == kind_filter) \
			and not (is_fixed(d) and d.id in owned))
	var picked := _weighted_pick(pool, func(d): return float(d.get("weight", 10)) * theme_mult(d.get("tags", [])))
	if picked.is_empty():
		return null
	var item := create(picked.id)
	if min_tier >= 0 and not item.is_gem() and not is_fixed(picked) and item.rarity_tier() < min_tier:
		item = create(picked.id, min_tier)
	return item


## Raridade fixa no JSON (Exótico): item único, sem sorteio.
static func is_fixed(definition: Dictionary) -> bool:
	return definition.has("rarity") and Registry.rarity_of(definition).get("fixed", false)


## Ids de tudo que o jogador tem agora (mochila e chão).
static func _owned_ids() -> Array:
	var owned := []
	if Game.backpack == null:
		return owned
	for it in Game.backpack.items + Game.floor_area.items:
		owned.append(it.def.id)
	return owned


## Relíquia aleatória que o jogador ainda não tem (nem no chão). null se acabaram.
static func random_relic(exclude: Array = []) -> Item:
	var owned := _owned_ids() + exclude
	var pool := Registry.all("items").filter(func(d):
		return d.get("kind", "item") == "relic" and not d.get("locked", false) and not d.id in owned and not d.has("drops_from"))
	var picked := _weighted_pick(pool, func(d): return float(d.get("weight", 10)))
	return create(picked.id) if not picked.is_empty() else null


## Itens ligados a inimigos ("drops_from": [ids de inimigo]): vencer uma luta com um
## desses inimigos SEMPRE dá o item, se o jogador ainda não o tem (mochila ou chão).
## Ex.: Omnitrix (mod Blackout) só cai do Vilgax.
static func enemy_drops(enemy_ids: Array) -> Array:
	var owned := _owned_ids()
	var drops := []
	for d in Registry.all("items"):
		if d.id in owned or not d.get("drops_from", []).any(func(e): return e in enemy_ids):
			continue
		var item := create(d.id)
		if item:
			drops.append(item)
			owned.append(d.id)
	return drops


## Pontos que a carta/skill/afixo gasta do orçamento do item.
static func points_of(entry: Dictionary) -> int:
	if entry.has("points"):
		return int(entry.points)
	return int(Registry.rarity_of(entry).get("points", 1))


## Produto dos multiplicadores do tema da run para as tags que a entrada tem.
static func theme_mult(tags: Array) -> float:
	var mult := 1.0
	var weights := Game.theme_weights()
	for t in weights:
		if t in tags:
			mult *= float(weights[t])
	return clampf(mult, 0.0, THEME_MAX)


## A carta pode entrar NESTE item? ("item_tags" da carta: o item precisa ter UMA delas;
## sem "item_tags", a carta cabe em qualquer item.)
static func card_fits_item(card: Dictionary, item_def: Dictionary) -> bool:
	return _tags_match(card.get("item_tags", []), item_def.get("tags", []))


## A carta tem as tags da entrada de "random_cards"? (todas de "tags", uma de "any")
static func card_matches(card: Dictionary, slot: Dictionary) -> bool:
	var tags: Array = card.get("_tags", [])
	for t in slot.get("tags", []):
		if not t in tags:
			return false
	var any: Array = slot.get("any", [])
	return any.is_empty() or any.any(func(t): return t in tags)


# ---------------------------------------------------------------- sorteios

## Pontos do que é fixo no item (cartas, skills e sockets do JSON).
static func fixed_points(definition: Dictionary) -> int:
	var total := int(definition.get("sockets", 0)) * SOCKET_COST
	for card_id in definition.get("cards", []):
		total += points_of(Registry.get_def("cards", card_id))
	for ref in definition.get("skills", []):
		total += points_of(Skills.resolve(ref))
	return total


## Piso de raridade do item (tier):
##   - "min_rarity" no JSON, se houver: vale ele, mesmo que o orçamento não pague o que
##     é fixo no item. Assim o item sai amaldiçoado DE PROPÓSITO ("base:common" numa
##     Katana = Katana comum cheia de maldições).
##   - sem "min_rarity": piso automático, a menor raridade cujo budget + debt paga o
##     fixo (uma Katana nunca é comum). Nenhuma paga: a mais alta.
static func min_tier(definition: Dictionary) -> int:
	if definition.has("min_rarity"):
		return Registry.tier_of({"rarity": definition.min_rarity})
	var fixed := fixed_points(definition)
	var best := -1
	var top := 0
	for r in Registry.all("rarities"):
		top = maxi(top, int(r.tier))
		if int(r.get("budget", 0)) + int(r.get("debt", 0)) >= fixed and (best < 0 or int(r.tier) < best):
			best = int(r.tier)
	return best if best >= 0 else top


## forced_tier abaixo do piso sobe para o piso.
static func _roll_rarity(forced_tier: int, min_tier := 0) -> Dictionary:
	var rollable := Registry.all("rarities").filter(func(r): return not r.get("fixed", false))
	var pool := rollable.filter(func(r): return int(r.tier) >= min_tier)
	if pool.is_empty():
		pool = rollable
	if forced_tier >= 0:
		var lowest: Dictionary = pool[0]
		for r in pool:
			if int(r.tier) == forced_tier:
				return r
			if int(r.tier) < int(lowest.tier):
				lowest = r
		if forced_tier < int(lowest.tier):
			return lowest
	return _weighted_pick(pool, func(r): return float(r.get("weight", 1)))


## Uma tentativa de sorteio; Item.budget_left = o que sobrou (pode ser negativo).
static func _roll_item(definition: Dictionary, rarity: Dictionary) -> Item:
	var item := Item.new(definition)
	item.rarity = rarity
	var left := int(rarity.get("budget", 0))
	for card_id in item.cards:
		left -= points_of(Registry.get_def("cards", card_id))
	for ref in definition.get("skills", []):
		left -= points_of(Skills.resolve(ref))
	var extra_sockets := _roll_range(rarity.get("sockets", [0, 0]))
	item.sockets += extra_sockets
	left -= item.sockets * SOCKET_COST
	for slot in definition.get("random_cards", []):
		var card := _random_card(slot, definition)
		if not card.is_empty():
			item.cards.append(card.id)
			left -= points_of(card)

	var affix_cap := _range_max(rarity.get("affixes", [0, 0]))
	var skill_cap := int(definition.get("random_skill_slots", 0)) + _range_max(rarity.get("skills", [0, 0]))
	var debt := int(rarity.get("debt", 0))
	while left > 0:
		var limit := left + debt
		var options := _candidates(item, affix_cap, skill_cap, func(p): return p > 0 and p <= limit)
		if options.is_empty():
			break
		var picked := _weighted_pick(options, func(o): return o.weight)
		_apply(item, picked)
		left -= picked.points
	while left < 0:                     # maldições: qualquer espaço livre de afixo/skill
		var options := _candidates(item, 2, 99, func(p): return p < 0)
		if options.is_empty():
			break
		var picked := _weighted_pick(options, func(o): return o.weight)
		_apply(item, picked)
		left -= picked.points
	for a in item.affixes:
		item.cards.append_array(a.get("cards", []))
	item.budget_left = left
	return item


## Afixos e skills que ainda cabem no item: [{kind, entry, points, weight}].
static func _candidates(item: Item, affix_cap: int, skill_cap: int, points_ok: Callable) -> Array:
	var result := []
	var tags: Array = item.def.get("tags", [])     # para os "item_tags" de afixos e skills
	# cartas que o item terá: as dele + as dos afixos já sorteados (as do candidato entram no teste)
	var cards: Array = item.cards.duplicate()
	for a in item.affixes:
		cards.append_array(a.get("cards", []))
	if item.affixes.size() < affix_cap:
		var used := item.affixes.map(func(a): return a.slot)
		for a in Registry.all("affixes"):
			var p := points_of(a)
			if not a.slot in used and points_ok.call(p) \
					and _tags_match(a.get("item_tags", []), tags) \
					and affix_fits(a, cards + a.get("cards", [])) \
					and a.get("cards", []).all(func(cid): return card_fits_item(Registry.get_def("cards", cid), item.def)) \
					and a.get("skills", []).all(func(ref): return _tags_match(Skills.resolve(ref).get("item_tags", []), tags)):
				result.append({"kind": "affix", "entry": a, "points": p, "weight": _content_weight(a)})
	if item.extra_skills.size() < skill_cap:
		var owned := item.skills().map(func(s): return s.id)
		for s in Registry.all("skills"):
			var p := points_of(s)
			if s.get("random", true) and not s.id in owned and points_ok.call(p) \
					and _tags_match(s.get("item_tags", []), tags) \
					and meets_requirements(s, cards):
				result.append({"kind": "skill", "entry": s, "points": p, "weight": _content_weight(s)})
	return result


static func _apply(item: Item, picked: Dictionary) -> void:
	if picked.kind == "affix":
		item.affixes.append(picked.entry)
	else:
		item.extra_skills.append(picked.entry.id)


static func _random_card(slot: Dictionary, item_def: Dictionary) -> Dictionary:
	var pool := Registry.all("cards").filter(func(c):
		return not c.get("token", false) and card_matches(c, slot) and card_fits_item(c, item_def))
	return _weighted_pick(pool, _content_weight)


## Distância até o aceitável: sobrar é ruim, faltar (negativo) é pior.
static func _gap(item: Item) -> float:
	return float(item.budget_left) if item.budget_left >= 0 else -2.0 * item.budget_left


# ---------------------------------------------------------------- requisitos

## A skill (já resolvida, com os parâmetros da referência) cumpre o "requires" dela
## num item com estas cartas?
static func meets_requirements(skill: Dictionary, card_ids: Array) -> bool:
	return _requires_ok(skill.get("requires", {}), card_ids, skill)


## O afixo inteiro faz sentido? ("requires" dele + requisitos de cada skill dele,
## com os parâmetros da referência: {"skill": "base:elemental_fury", "element": "wood"})
static func affix_fits(affix: Dictionary, card_ids: Array) -> bool:
	if not _requires_ok(affix.get("requires", {}), card_ids, affix):
		return false
	for ref in affix.get("skills", []):
		var skill := Skills.resolve(ref)
		if not skill.is_empty() and not meets_requirements(skill, card_ids):
			return false
	return true


## `params` preenche os "{...}" (os parâmetros da skill resolvida, ou o próprio afixo).
static func _requires_ok(requires, card_ids: Array, params: Dictionary) -> bool:
	if not requires is Dictionary or requires.is_empty():
		return true
	if requires.get("cards", false) and card_ids.is_empty():
		return false
	var wanted: Array = requires.get("elements", []).map(func(e): return str(e).format(params))
	if not wanted.is_empty():
		var elements := _elements_of(card_ids)
		if not wanted.any(func(e): return e in elements):
			return false
	var wanted_tags: Array = requires.get("tags", []).map(func(t): return str(t).format(params))
	if not wanted_tags.is_empty():
		var tags := _tags_of(card_ids)
		if not wanted_tags.any(func(t): return t in tags):
			return false
	return true


static func _elements_of(card_ids: Array) -> Array:
	var result := []
	for id in card_ids:
		for element in Elements.of_card(Registry.get_def("cards", id)):
			if element != "" and not element in result:
				result.append(element)
	return result


static func _tags_of(card_ids: Array) -> Array:
	var result := []
	for id in card_ids:
		for t in Registry.get_def("cards", id).get("_tags", []):
			if not t in result:
				result.append(t)
	return result


# ---------------------------------------------------------------- utilidades

static func _roll_range(range_pair) -> int:
	if range_pair is Array and range_pair.size() == 2:
		return randi_range(int(range_pair[0]), int(range_pair[1]))
	return 0


static func _range_max(range_pair) -> int:
	return int(range_pair[1]) if range_pair is Array and range_pair.size() == 2 else 0


## Peso de carta/afixo/skill: "weight" próprio ou o "weight" da raridade dele.
static func _content_weight(entry: Dictionary) -> float:
	return float(entry.get("weight", Registry.rarity_of(entry).get("weight", 10)))


static func _tags_match(required: Array, tags: Array) -> bool:
	return required.is_empty() or required.any(func(t): return t in tags)


static func _weighted_pick(pool: Array, weight_of: Callable) -> Dictionary:
	var total := 0.0
	for e in pool:
		total += weight_of.call(e)
	var roll := randf() * total
	for e in pool:
		roll -= weight_of.call(e)
		if roll <= 0.0:
			return e
	return pool.back() if not pool.is_empty() else {}
