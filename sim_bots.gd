extends RefCounted
## Bots da simulação (teste.gd): arquétipos de jogador, para medir o balanceamento com
## estilos diferentes de jogo. Cada bot decide o caminho no mapa, o que guarda (recompensa,
## loja, chão), onde põe na mochila, o descanso e como joga as cartas.
##
##   randy     Randy, o Random: tudo ao acaso, inclusive a build inicial
##   fernando  Fernando, o Fanático: um elemento só; ignora itens sem ele (relíquias,
##             gemas e moedas servem); prefere zonas e lutas onde o elemento dele é forte
##   bia       Bia, a Bielementarista: dois elementos que se ajudam (um gera o outro)
##   mat       Mat, o Matemático: números — mais dano por energia, combos e ciclo de geração
##   jack      Jack, o Faz-tudo: os 5 elementos, com o melhor Wu Xing possível na mochila
##   duda      Duda, a Defensora: sobreviver — bloqueio e cura, foge de elites, descansa cedo
##   olga      Olga, a Ousada: risco — entra em toda elite e joga para o dano
##
## A chance de acertar cada pergunta é a mesma para todos (accuracy, por tier): os bots
## medem as escolhas de jogo, não o quanto o jogador estudou.

const BOTS := {
	"randy": {"name": "Randy, o Random", "play": "random", "items": "random", "path": "random"},
	"fernando": {"name": "Fernando, o Fanático", "items": "focus", "focus": 1, "path": "element"},
	"bia": {"name": "Bia, a Bielementarista", "items": "focus", "focus": 2, "path": "element"},
	"mat": {"name": "Mat, o Matemático", "items": "power", "placement": "best", "path": "deck",
		"w_block": 0.4, "w_setup": 1.5},
	"jack": {"name": "Jack, o Faz-tudo", "items": "wuxing", "placement": "best", "path": "deck"},
	"duda": {"name": "Duda, a Defensora", "items": "power", "path": "safe", "w_block": 2.5,
		"w_item_defense": 1.5, "rest_heal_below": 0.8, "shop_heal_below": 0.7},
	"olga": {"name": "Olga, a Ousada", "items": "power", "path": "risk", "w_block": 0.4},
}
## Valores padrão de cada bot (o que não aparece em BOTS).
const DEFAULTS := {
	"play": "smart",          # "random" | "smart" (melhor carta e alvo, um passo à frente)
	"items": "power",         # "random" | "focus" | "power" | "wuxing"
	"focus": 0,               # elementos da build ("focus"): 1 ou 2
	"placement": "auto",      # "auto" (primeiro lugar livre) | "best" (maior poder no deck)
	"path": "random",         # "random" | "element" | "deck" | "safe" | "risk"
	"w_block": 1.0,           # peso de bloqueio e cura na luta
	"w_setup": 0.5,           # peso de preparar o ciclo de geração para as próximas cartas
	"w_item_defense": 0.6,    # peso de bloqueio e cura ao avaliar um item
	"elite_min_hp": 0.7,      # só entra em elite com pelo menos esta fração da vida
	"rest_heal_below": 0.6,   # no descanso, cura abaixo desta fração (senão treina)
	"shop_heal_below": 0.5,   # na loja, compra curativo abaixo desta fração
}

var id := ""
var cfg := {}
var focus: Array = []         # elementos que a build aceita ([] = todos)
var stats: Dictionary         # contadores da teste.gd (lojas, elites, perdidos...)
var accuracy: Dictionary      # tier -> chance de acerto


static func create(bot_id: String, sim_stats: Dictionary, accuracy_by_tier: Dictionary):
	var bot = load("res://sim_bots.gd").new()
	bot.id = bot_id
	bot.cfg = DEFAULTS.merged(BOTS[bot_id], true)
	bot.stats = sim_stats
	bot.accuracy = accuracy_by_tier
	return bot


func display_name() -> String:
	return cfg.name


## Build inicial: o Randy sorteia uma; os outros usam a padrão (ou a escolhida no teste).
func start_build(forced: String) -> String:
	if forced != "":
		return forced
	if cfg.play == "random":
		return Registry.all("builds").pick_random().id
	return ""


## Depois de Game.new_run: escolhe os elementos pelo deck inicial.
func setup() -> void:
	var counts := {}
	for element in Elements.ALL:
		counts[element] = 0
	for card in Deck.build(Game.backpack):
		for e in Elements.of_card(card):
			counts[e] += 1
	match int(cfg.focus):
		1:                                     # o elemento que o deck inicial mais tem
			var order: Array = Elements.ALL.duplicate()
			order.shuffle()
			order.sort_custom(func(a, b): return counts[a] > counts[b])
			focus = [order[0]]
		2:                                     # o par que se ajuda (A gera B) mais presente
			var best := []
			var best_count := -1
			var starts: Array = Elements.ALL.duplicate()
			starts.shuffle()
			for e in starts:
				var pair := [e, Elements.GENERATES[e]]
				var n: int = counts[pair[0]] + counts[pair[1]]
				if n > best_count:
					best = pair
					best_count = n
			focus = best
		_:
			focus = []


# ---------------------------------------------------------------- mapa

func pick_zone(zones: Array) -> Dictionary:
	if cfg.path in ["random", "safe", "risk"] or zones.size() == 1:
		return zones.pick_random()
	var best: Dictionary = zones[0]
	var best_score := -INF
	for zone in zones:
		var score := _elements_score(zone.get("elements", [])) + randf() * 0.01
		if score > best_score:
			best = zone
			best_score = score
	return best


func pick_node(options: Array) -> Dictionary:
	var node := _choose_node(options)
	if node.kind == "elite":
		stats.elites += 1
	return node


func _choose_node(options: Array) -> Dictionary:
	if cfg.play == "random":
		return options.pick_random()
	var hp_frac := float(Game.player_hp) / Game.max_hp()
	var by_kind := func(kind): return options.filter(func(n): return n.kind == kind)
	if cfg.path == "risk" and not by_kind.call("elite").is_empty():
		return by_kind.call("elite").pick_random()
	if hp_frac < float(cfg.rest_heal_below):            # machucado: descanso, senão loja
		for kind in ["rest", "shop"]:
			if not by_kind.call(kind).is_empty():
				return by_kind.call(kind)[0]
	var allowed := options.filter(func(n):
		return n.kind != "elite" or (cfg.path != "safe" and hp_frac >= float(cfg.elite_min_hp)))
	if allowed.is_empty():
		allowed = options
	if cfg.path in ["element", "deck"]:                 # luta contra quem o meu elemento vence
		var best: Dictionary = allowed[0]
		var best_score := -INF
		for node in allowed:
			var score := randf() * 0.01
			var enemies: Array = node.get("encounter", {}).get("enemies", [])
			if not enemies.is_empty():
				var els := enemies.map(func(e): return str(Registry.get_def("enemies", e).get("element", "")))
				score += _elements_score(els)
			else:
				score += 1.0                             # descanso/loja: neutro
			if score > best_score:
				best = node
				best_score = score
		return best
	return allowed.pick_random()


## Quanto os meus elementos batem nestes elementos de inimigo (média do multiplicador).
func _elements_score(enemy_elements: Array) -> float:
	var weights := _my_element_weights()
	var total := 0.0
	var n := 0
	for z in enemy_elements:
		if not Elements.is_valid(z):
			continue
		for e in weights:
			total += weights[e] * Elements.damage_multiplier(e, z)
		n += 1
	return total / maxi(n, 1)


## Peso de cada elemento meu: o foco da build, ou o deck atual.
func _my_element_weights() -> Dictionary:
	var weights := {}
	if not focus.is_empty() and cfg.path == "element":
		for e in focus:
			weights[e] = 1.0 / focus.size()
		return weights
	var deck := Deck.build(Game.backpack)
	for card in deck:
		for e in Elements.of_card(card):
			weights[e] = weights.get(e, 0.0) + 1.0 / maxi(deck.size(), 1)
	return weights


# ---------------------------------------------------------------- descanso e loja

func visit_rest() -> void:
	var option := "heal" if Game.player_hp < Game.max_hp() * float(cfg.rest_heal_below) else "train"
	if cfg.play == "random":
		option = ["heal", "train"].pick_random()
	Game.rest(option)
	stats.rests += 1


func visit_shop() -> void:
	stats.shops += 1
	var heal_below := randf() if cfg.play == "random" else float(cfg.shop_heal_below)
	while Game.player_hp < Game.max_hp() * heal_below and Game.buy_heal():
		pass
	var stock := Game.shop_stock().filter(func(e): return not e.sold and e.price <= Game.gold())
	if cfg.play == "random":
		stock.shuffle()
	else:
		stock = stock.filter(func(e): return item_value(e.item) > 0.0)
		stock.sort_custom(func(a, b): return item_value(a.item) > item_value(b.item))
	if not stock.is_empty() and Game.buy(stock[0]):
		stats.bought += 1
	# mochila maior quando sobra ouro (como um jogador que perde itens por falta de espaço)
	if Game.expansion_price() > 0 and Game.gold() >= Game.expansion_price() + 40 and Game.buy_expansion():
		stats.expanded = stats.get("expanded", 0) + 1
	store_floor()


# ---------------------------------------------------------------- itens

## Quanto o bot quer este item (≤ 0 = não quer). Moedas sempre valem.
func item_value(item: Item) -> float:
	if item.is_gold():
		return 100.0
	if cfg.items == "random":
		return randf() + 0.01
	if item.is_relic():
		return 6.0
	if cfg.items == "focus" and not _in_focus(item):
		return -1.0
	if item.is_gem():
		return 3.0
	var value := 0.0
	for card_id in item.cards:
		var card := Deck.make_card(card_id, item)
		if card.is_empty():
			continue
		value += _card_value(card)
	if cfg.items == "focus":
		value += 2.0 * item.elements().filter(func(e): return e in focus).size()
	elif cfg.items == "wuxing":                       # elemento que ainda falta na mochila
		var have := {}
		for other in Game.backpack.items:
			if other != item:
				for e in other.elements():
					have[e] = true
		for e in item.elements():
			if not have.has(e):
				value += 6.0
	return value


## Valor de uma carta fora da luta: dano esperado + defesa + status.
func _card_value(card: Dictionary) -> float:
	var p := _chance(card)
	var dmg := float(card.hit.get("damage", 0) + card.get("power", 0.0)) * int(card.hit.get("hits", 1))
	dmg += float(card.hit.get("damage2", 0))
	var value := p * dmg + (1.0 - p) * float(card.miss.get("damage", 0))
	var defense := p * float(card.hit.get("block", 0) + card.hit.get("heal", 0))
	value += float(cfg.w_item_defense) * defense
	for amount in Status.in_effect(card.hit).values():
		value += 1.5 * p * float(amount)
	if card.hit.get("all_enemies", false):
		value *= 1.5
	return value / maxf(1.0, float(card.cost))


func _in_focus(item: Item) -> bool:
	if focus.is_empty() or item.is_gold() or item.is_gem() or item.is_relic():
		return true
	return item.elements().any(func(e): return e in focus)


## Guarda na mochila o que quiser do chão (moedas juntam nas pilhas).
## O que não couber se perde quando ele andar.
func store_floor() -> void:
	for item in Game.floor_area.items.duplicate():
		if not item in Game.floor_area.items:
			continue                              # opção de recompensa que já sumiu
		if item_value(item) <= 0.0:
			continue
		Game.floor_area.remove(item)
		if not _store(item):
			if item.count > 0:
				Game.floor_area.place(item, item.floor_pos)
			stats.lost += 1
		Game.claim_rewards()
	Game.sync_max_hp()


## Escolha de recompensa: as opções que ele mais quer, até o limite.
func take_offers() -> void:
	var options: Array = Game.offer_area.items.duplicate()
	if cfg.play == "random":
		options.shuffle()
	else:
		options = options.filter(func(o): return item_value(o) > 0.0)
		options.sort_custom(func(a, b): return item_value(a) > item_value(b))
	for option in options:
		if Game.picks_left() <= 0:
			break
		Game.offer_area.remove(option)
		if _store(option):
			Game.take_option(option)
		else:
			Game.send_offer_home(Game.offer_area, option)
			stats.lost += 1
	Game.sync_max_hp()


## Põe o item na mochila (no melhor lugar, para quem liga para isso); se não couber,
## tira itens que ele quer menos, até caber. Sem jeito, devolve tudo como estava.
func _store(item: Item) -> bool:
	if _place(item):
		return true
	if cfg.items == "random":
		return false
	var value := item_value(item)
	var worse := Game.backpack.items.filter(func(o): return not o.is_gold() and not o.is_relic() \
		and item_value(o) < value)
	worse.sort_custom(func(a, b): return item_value(a) < item_value(b))
	var removed := []
	for other in worse:
		removed.append({"item": other, "pos": other.pos, "o": other.orientation()})
		Game.backpack.remove(other)
		if _place(item):
			for r in removed:
				Game.floor_area.auto_place(r.item)   # fica no chão e some quando ele andar
			return true
	for r in removed:                             # não coube nem assim: desfaz
		r.item.set_orientation(r.o)
		Game.backpack.place(r.item, r.pos)
	return false


func _place(item: Item) -> bool:
	if cfg.placement != "best" or item.is_gold():
		return Game.backpack.auto_place(item)
	# todas as posições e giros: fica onde o deck soma mais poder (Wu Xing, skills de vizinho)
	var best_score := -INF
	var best_pos := Vector2i(-1, -1)
	var best_o := {}
	var start := item.orientation()
	var bag := Game.backpack
	for turn in 4:
		for y in bag.size.y:
			for x in bag.size.x:
				var origin := Vector2i(x, y)
				if not bag.fits(item, origin):
					continue
				bag.place(item, origin)
				var score := _deck_power()
				bag.remove(item)
				if score > best_score:
					best_score = score
					best_pos = origin
					best_o = item.orientation()
		item.rotate()
	item.set_orientation(start)
	if best_pos.x < 0:
		return Game.backpack.auto_place(item)
	item.set_orientation(best_o)
	return bag.place(item, best_pos)


## Soma do poder das cartas do deck (o que Wu Xing e skills de vizinho somam ao dano).
func _deck_power() -> float:
	var total := 0.0
	for card in Deck.build(Game.backpack):
		total += float(card.get("power", 0.0))
		total += 0.01                              # item ativo (requisitos ok) vale um pouco
	return total


# ---------------------------------------------------------------- luta

## Joga a luta toda. Devolve a vida mínima.
func play(battle: Battle) -> int:
	var min_hp := Game.player_hp
	while battle.state() == "ongoing" and battle.turn < 60:
		while true:
			var move := _choose_move(battle)
			if move.is_empty():
				break
			var card: Dictionary = move.card
			var q := battle.pick_question(card)
			var tier := QuestionBank.tier(q) if not q.is_empty() else 2
			var correct := randf() < float(accuracy.get(tier, 0.7))
			stats.answers += 1
			stats.correct += int(correct)
			battle.play(card, move.target, q, correct)
			min_hp = mini(min_hp, Game.player_hp)
			if battle.state() != "ongoing":
				break
		if battle.state() == "ongoing":
			battle.end_turn()
			min_hp = mini(min_hp, Game.player_hp)
	return min_hp


## Próxima jogada: {card, target}, ou {} para encerrar o turno.
func _choose_move(battle: Battle) -> Dictionary:
	var moves := []
	var alive := battle.alive_enemies()
	for card in battle.hand:
		var targets: Array = alive if card.target == "enemy" else [null]
		for t in targets:
			if battle.can_play(card, t):
				moves.append({"card": card, "target": t})
	if moves.is_empty():
		return {}
	if cfg.play == "random":
		return moves.pick_random()
	var incoming := _incoming(battle)
	var best: Dictionary = moves[0]
	var best_score := -INF
	for m in moves:
		var score := _move_score(battle, m.card, m.target, incoming) + randf() * 0.001
		if score > best_score:
			best = m
			best_score = score
	return best


## Dano que os inimigos vão causar no fim do turno (intenções de ataque).
func _incoming(battle: Battle) -> int:
	var total := 0
	for e in battle.alive_enemies():
		if e.intent.has("attack"):
			total += battle.enemy_hit_damage(e, e.intent) * int(e.intent.get("hits", 1))
	return total


## Valor de jogar esta carta neste alvo agora, por energia gasta.
func _move_score(battle: Battle, card: Dictionary, target, incoming: int) -> float:
	var p := _chance(card)
	var score := 0.0
	if int(card.hit.get("damage", 0)) > 0 or int(card.miss.get("damage", 0)) > 0:
		var targets: Array = battle.alive_enemies() if card.hit.get("all_enemies", false) else [target]
		for e in targets:
			if e == null:
				continue
			var hit := battle.preview_hp_loss(card, e, true)
			var miss := battle.preview_hp_loss(card, e, false)
			score += p * hit + (1.0 - p) * miss
			if hit >= e.hp:                       # mata: tira o ataque dele deste turno
				var threat := battle.enemy_hit_damage(e, e.intent) if e.intent.has("attack") else 0
				score += p * (5.0 + float(cfg.w_block) * threat)
	var block := p * float(card.hit.get("block", 0)) + (1.0 - p) * float(card.miss.get("block", 0))
	var heal := p * float(card.hit.get("heal", 0)) + (1.0 - p) * float(card.miss.get("heal", 0))
	var need := maxf(0.0, incoming - battle.block)
	score += float(cfg.w_block) * minf(block, need)
	score += 0.8 * float(cfg.w_block) * minf(heal, Game.max_hp() - Game.player_hp)
	for amount in Status.in_effect(card.hit).values():
		score += 1.5 * p * float(amount)
	score += 3.0 * (int(card.hit.get("energy", 0)) + int(card.hit.get("draw", 0)))
	# preparar o ciclo: esta carta gera o elemento de outras da mão (bônus na próxima)
	for other in battle.hand:
		if other == card:
			continue
		for e in Elements.of_card(card):
			if Elements.GENERATES[e] in Elements.of_card(other):
				score += float(cfg.w_setup) * 2.0
				break
	return score / maxf(1.0, float(card.cost))


## Chance esperada de acerto da carta (o tier pedido é o da carta + 1, até 5).
func _chance(card: Dictionary) -> float:
	return float(accuracy.get(mini(int(card.get("tier", 1)) + 1, 5), 0.7))
