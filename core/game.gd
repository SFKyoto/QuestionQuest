extends Node
## Autoload "Game": estado da run atual. Sobrevive às trocas de cena.
##
## A run é um mapa global de zonas (WorldMap). Cada zona tem um submapa de andares
## (ZoneMap) que termina num semiboss ou, a cada BOSS_EVERY zonas, num chefe.
## Fluxo: mapa global -> mapa da zona -> (luta | descanso | loja) -> mapa da zona ...
## A mochila é um popup que abre em qualquer tela (só consulta durante a batalha).
##
## O CHÃO é uma área sem grade (FloorArea) ao lado da mochila. Recompensas, compras e
## moedas caem nele, e o que sobrar no chão some quando o jogador anda para o próximo
## nó (ou zona). As opções de recompensa flutuam no chão até o jogador guardar
## `picks` delas na mochila; aí as outras somem (claim_rewards).

const GRID_SIZE := Vector2i(6, 5)
const BACKPACK_MAX := Vector2i(8, 7)  # cada expansão soma 1 coluna ou 1 linha, alternando
const BASE_HP := 50
const BASE_MAX_COMBO := 3
const BASE_ENERGY := 3

const ZONES_PER_RUN := 9       # camadas do mapa global
const BOSS_EVERY := 3          # zona 3, 6, 9... termina em chefe; as outras em semiboss
const WORLD_COLUMNS := 5       # largura do mapa global (3 a 5 zonas por camada)
const ZONE_FLOORS := 7         # andares por zona; o último é o semiboss/chefe
const ZONE_COLUMNS := 5        # largura do mapa da zona
const HEAL_AFTER_FIGHT := 8
## Recompensa de cada tipo de luta: quantos itens aparecem, quantos o jogador
## escolhe e a raridade mínima (-1 = qualquer; 2 = raro ou melhor).
const REWARDS := {
	"fight": {"options": 3, "picks": 1, "min_tier": -1},
	"elite": {"options": 3, "picks": 1, "min_tier": 1},
	"miniboss": {"options": 3, "picks": 1, "min_tier": 2},
	"boss": {"options": 5, "picks": 2, "min_tier": 2},
}
## Ouro ganho por luta vencida: [mínimo, máximo] por tipo de nó. Cai no chão como moedas.
const GOLD_REWARD := {"fight": [15, 25], "elite": [30, 30], "miniboss": [40, 40], "boss": [80, 80]}
## Descanso: escolher entre curar uma parte da vida ou aumentar a vida máxima.
const REST_HEAL_PCT := 0.3
const REST_MAX_HP := 4
## Roubar a loja: consequências crescentes na run.
const ROBBED_PRICE_MULT := 1.75
const ROBBED_ENEMY_MULT := 0.10
const SHOP_BAN_AT := 2
const SHOP_CASH_BASE := 35
const SHOP_CASH_PER_LEVEL := 5
const WANTED_POSTER := "base:wanted_poster"


var backpack: Backpack
var floor_area: FloorArea      # o chão (no Godot, "floor" já é o nome de uma função)
var player_hp := 0
var _known_max_hp := 0         # vida máxima na última sync_max_hp (para achar a diferença)
var bonus_max_hp := 0          # vida máxima ganha em descansos (soma à dos itens)
var backpack_expansions := 0   # quantas vezes a mochila foi aumentada nesta run
var shops_robbed := 0          # quantas lojas o jogador atacou/roubou nesta run
var pact := {}                 # Pacto de Punição ativo (Pact.CONDITIONS: id -> rank)
var fights_won := 0
var world: WorldMap
var zone_map: ZoneMap          # null até escolher a primeira zona
var pending_reward := {}       # {options: [Item], picks: int, taken: [Item]}: escolha em aberto
## Ofertas da escolha de recompensa: área própria, ao lado do chão. Cada opção tem um
## lugar fixo (Item.home_pos): solta fora da mochila, volta para ele. A escolha só fecha
## com confirm_rewards (botão), para não sumir nada sem querer.
var offer_area := FloorArea.new(OFFER_SIZE)
const OFFER_SIZE := Vector2(6, 4)
const FLOOR_SIZE := Vector2(6, 4)
var asked_questions := {}      # id -> ordem em que saiu nesta run (QuestionBank.pick evita repetir)
var _asked_count := 0
## Tema da run: {tag: multiplicador} no peso do sorteio de itens, cartas, afixos e skills
## que têm a tag (relíquias e builds iniciais mexem aqui; ver ItemFactory.theme_mult).
var tag_weights := {}
var build_id := ""             # build inicial desta run (builds.json); "" = itens "starter"
## Relíquias por tipo de nó: quantas caem no chão (além das opções de recompensa).
const RELIC_DROPS := {"elite": 1, "miniboss": 1, "boss": 1}
## Onde a run está, para o Continuar (RunSave): "world_map", "zone_map", "node" (a tela do
## nó atual; luta recomeça do começo) ou "reward" (escolha de recompensa em aberto).
var screen := "world_map"
const SAVE_VERSION := 1
## Estatísticas desta run (aba Estatísticas): "chave" e "chave:elemento" -> número.
## Chaves: cards, questions, correct, damage_dealt, damage_taken, block_gained,
## block_used, dot. Vão também para o perfil do jogador ao fim de cada luta (flush_stats).
var run_stats := {}
var _unflushed := {}


func _ready() -> void:
	new_run()


## build: id em builds.json; vazio = a primeira liberada (ou os itens "starter", sem builds).
func new_run(build := "", run_pact: Dictionary = {}) -> void:
	backpack = Backpack.new(GRID_SIZE)
	floor_area = FloorArea.new(FLOOR_SIZE)
	offer_area = FloorArea.new(OFFER_SIZE)
	fights_won = 0
	bonus_max_hp = 0
	backpack_expansions = 0
	shops_robbed = 0
	pact = Pact.clean(run_pact)
	pending_reward = {}
	asked_questions = {}
	_asked_count = 0
	tag_weights = {}
	run_stats = {}
	_unflushed = {}
	# os itens iniciais já começam guardados (no chão eles sumiriam ao andar)
	var def := Registry.get_def("builds", build) if build != "" else default_build()
	build_id = def.get("id", "")
	var start_items: Array = def.get("items", [])
	if def.is_empty():
		start_items = Registry.all("items").filter(func(d): return d.get("starter", false)).map(func(d): return d.id)
	if def.has("relic"):
		start_items = start_items + [def.relic]
	for id in start_items:
		var item := ItemFactory.plain(id)
		if item and not backpack.auto_place(item):
			drop_to_floor(item)
	for t in def.get("tag_weights", {}):
		tag_weights[t] = float(def.tag_weights[t])
	for stack in ItemFactory.coins(int(def.get("gold", 0))):
		if not backpack.auto_place(stack):
			drop_to_floor(stack)
	player_hp = max_hp()
	_known_max_hp = player_hp
	world = WorldMap.new(ZONES_PER_RUN, BOSS_EVERY, WORLD_COLUMNS)
	zone_map = null
	screen = "world_map"
	var pt := get_node_or_null("/root/Playtest")   # PLAYTEST (no início do jogo ainda não existe)
	if pt:                                         # PLAYTEST
		pt.run_started()                           # PLAYTEST


# ---------------------------------------------------------------- atributos da mochila

func stat_total(stat: String) -> float:
	var total := 0.0
	for item in backpack.active_items():
		total += item.stats().get(stat, 0.0)
	return total


func max_hp() -> int:
	return BASE_HP + bonus_max_hp + int(stat_total("max_hp"))


func max_combo() -> int:
	return BASE_MAX_COMBO + int(stat_total("max_combo"))


func armor() -> int:
	return int(stat_total("armor"))


func heat() -> int:
	return Pact.total_heat(pact)


func heal(amount: int) -> void:
	if amount > 0:
		amount = maxi(1, roundi(amount * Pact.heal_mult(pact)))
	player_hp = mini(player_hp + amount, max_hp())


## Chamar depois de qualquer mudança na mochila (ou em bonus_max_hp).
## A vida atual acompanha a DIFERENÇA da vida máxima: +6 de máxima dá +6 de vida,
## sem encher; tirar o item tira os 6 de volta. Tirar um item nunca mata (mínimo 1),
## e a vida nunca fica acima do máximo.
func sync_max_hp() -> void:
	var now := max_hp()
	var delta := now - _known_max_hp
	_known_max_hp = now
	if player_hp > 0:              # morto continua morto (a luta é que decide isso)
		player_hp = clampi(player_hp + delta, 1, now)


func max_energy() -> int:
	return BASE_ENERGY + int(stat_total("energy"))


# ---------------------------------------------------------------- chão e ouro

## Põe um item no chão, num canto vazio (ou por cima, se não houver).
func drop_to_floor(item: Item) -> void:
	floor_area.auto_place(item)


## Andar para outro nó/zona: o que ficou no chão se perde, inclusive opções de recompensa.
func clear_floor() -> void:
	pending_reward = {}
	floor_area = FloorArea.new(FLOOR_SIZE)
	offer_area = FloorArea.new(OFFER_SIZE)


## Ouro = moedas DENTRO da mochila. Moedas no chão ainda não são do jogador.
func gold() -> int:
	return backpack.total_count(ItemFactory.COINS)


## Tira `amount` das pilhas de moedas da mochila (as menores primeiro).
func spend(amount: int) -> bool:
	if gold() < amount:
		return false
	var stacks := backpack.items.filter(func(i): return i.def.id == ItemFactory.COINS)
	stacks.sort_custom(func(a, b): return a.count < b.count)
	for stack in stacks:
		var taken := mini(stack.count, amount)
		stack.count -= taken
		amount -= taken
		if stack.count == 0:
			backpack.remove(stack)
		if amount == 0:
			break
	return true


## Recebe ouro direto na mochila (venda na loja). O que não couber vai para o chão.
func add_gold(amount: int) -> void:
	for stack in ItemFactory.coins(amount):
		if not backpack.auto_place(stack):
			drop_to_floor(stack)


# ---------------------------------------------------------------- perguntas

## Marca a pergunta como feita nesta run. Saiu de novo: passa a ser a mais recente.
func mark_asked(question_id: String) -> void:
	_asked_count += 1
	asked_questions[question_id] = _asked_count


# ---------------------------------------------------------------- mapa

func current_zone() -> Dictionary:
	return world.current


## Nó do submapa escolhido (a luta que vem a seguir ou a que está acontecendo).
func current_node() -> Dictionary:
	return zone_map.current if zone_map else {}


func zone_number() -> int:
	return int(current_zone().get("layer", 0)) + 1


func floor_number() -> int:
	return int(current_node().get("layer", 0)) + 1


func choose_zone(zone: Dictionary) -> bool:
	var pt_options := world.available()            # PLAYTEST
	if not world.choose(zone):
		return false
	Playtest.zone_chosen(zone, pt_options)         # PLAYTEST
	clear_floor()
	zone_map = ZoneMap.new(world.current, ZONE_FLOORS, ZONE_COLUMNS)
	Profile.reach_zone(zone_number())
	return true


func choose_node(node: Dictionary) -> bool:
	var pt_options := zone_map.available() if zone_map else []   # PLAYTEST
	if zone_map == null or not zone_map.choose(node):
		return false
	Playtest.node_chosen(node, pt_options)         # PLAYTEST
	clear_floor()
	save_run("node")                 # sair no meio do nó volta para ele (a luta recomeça)
	return true


func next_encounter() -> Dictionary:
	return current_node().get("encounter", {})


## Força dos inimigos: nível e tipo de nó (Encounters.scale) × dificuldade do tema da
## zona × notoriedade por lojas roubadas; "on_attack" = status que todo ataque inimigo aplica.
func enemy_scale() -> Dictionary:
	var kind: String = current_node().get("kind", "fight")
	var base_kind := "fight" if kind == "shop" else kind
	var s := Encounters.scale(base_kind, int(current_zone().get("level", 1)))
	var mult := ZoneThemes.difficulty(current_zone()) * (1.0 + ROBBED_ENEMY_MULT * shops_robbed)
	s.hp *= mult * Pact.enemy_hp_mult(pact)
	s.damage *= mult * Pact.enemy_damage_mult(pact)
	s.on_attack = ZoneThemes.on_attack(current_zone())
	return s


# ---------------------------------------------------------------- progresso

## Primeira build liberada, na ordem do JSON ({} se não houver builds).
func default_build() -> Dictionary:
	for b in Registry.all("builds"):
		if Profile.is_unlocked(b):
			return b
	return {}


## Run perdida (a tela de luta chama): conta no perfil.
func lose_run() -> void:
	Playtest.run_ended(false)                      # PLAYTEST
	flush_stats()
	Profile.end_run(false)
	RunSave.delete()


## Chamado ao vencer uma luta: cura, moedas no chão e as opções de recompensa.
## Devolve {healed, gold, next}, sendo next:
##   "zone_map"  -> ainda há andares nesta zona
##   "world_map" -> zona concluída, escolher a próxima
##   "victory"   -> última zona concluída, fim da run
## Tema da run de verdade: tag_weights × os "tag_weights" das relíquias ativas na mochila.
func theme_weights() -> Dictionary:
	var weights := tag_weights.duplicate()
	if world != null:                           # tema da zona atual (loot puxado)
		var zone_w := ZoneThemes.tag_weights(current_zone())
		for t in zone_w:
			weights[t] = float(weights.get(t, 1.0)) * float(zone_w[t])
	if backpack == null:
		return weights
	for item in backpack.active_items():
		var own: Dictionary = item.def.get("tag_weights", {})
		for t in own:
			weights[t] = float(weights.get(t, 1.0)) * float(own[t])
	return weights


func finish_fight() -> Dictionary:
	var enc := next_encounter()
	for id in enc.get("enemies", []):    # inimigos derrotados (requisitos de build)
		count("kills:" + str(id))
	flush_stats()
	fights_won += 1
	var kind: String = current_node().get("kind", "fight")
	if enc.get("robbery", false):
		return _finish_shop_robbery()
	var is_ambush: bool = enc.get("ambush", false)
	if is_ambush:
		current_node()["encounter"] = {}
	var reward_kind := "fight" if is_ambush else kind
	Profile.add("fights")
	if reward_kind in ["elite", "miniboss", "boss"]:
		Profile.add({"elite": "elites", "miniboss": "minibosses", "boss": "bosses"}[reward_kind])
	var hp_before := player_hp
	# depois de um chefe (fim de "ato") a vida volta toda, como em Slay the Spire
	heal(max_hp() if reward_kind == "boss" else HEAL_AFTER_FIGHT)
	var gold_range: Array = GOLD_REWARD.get(reward_kind, GOLD_REWARD.fight)
	var zone_reward := ZoneThemes.reward(current_zone())    # zona mais difícil, recompensa maior
	var gold_won := roundi(randi_range(gold_range[0], gold_range[1]) * float(zone_reward.gold))
	for stack in ItemFactory.coins(gold_won):
		drop_to_floor(stack)

	var next := next_after_node()
	if next == "victory":
		Profile.end_run(true)
		Profile.record_heat(heat())
	pending_reward = {}
	if next != "victory":
		var rule: Dictionary = REWARDS.get(reward_kind, REWARDS.fight)
		var option_count := maxi(2, int(rule.options) - Pact.reward_option_penalty(pact))
		var options := []
		for i in option_count:
			var min_tier: int = rule.min_tier
			if zone_reward.tier_bonus > 0:
				min_tier = maxi(min_tier, 0) + int(zone_reward.tier_bonus)
			var item := ItemFactory.random_loot(min_tier)
			if item:
				options.append(item)
		offer_area = FloorArea.new(OFFER_SIZE)
		for item in options:
			offer(offer_area, item)             # flutuam presas até o jogador escolher
		for i in RELIC_DROPS.get(reward_kind, 0):      # relíquia: extra, fora das opções
			var relic := ItemFactory.random_relic()
			if relic:
				drop_to_floor(relic)
		for item in ItemFactory.enemy_drops(enc.get("enemies", [])):
			drop_to_floor(item)                 # item do inimigo ("drops_from"): sempre cai
		pending_reward = {"options": options, "picks": mini(rule.picks, options.size()), "taken": []}
		Playtest.reward_offered(options, pending_reward.picks, player_hp - hp_before, gold_won)   # PLAYTEST
		save_run("reward")
	else:
		Playtest.run_ended(true)                   # PLAYTEST
		RunSave.delete()
	return {"healed": player_hp - hp_before, "gold": gold_won, "next": next}


func _finish_shop_robbery() -> Dictionary:
	Profile.add("fights")
	shops_robbed += 1
	var node := current_node()
	node["robbed"] = true
	node["encounter"] = {}
	var hp_before := player_hp
	heal(HEAL_AFTER_FIGHT)
	var stolen := 0
	for entry in shop_stock():
		if not entry.sold:
			entry.sold = true
			if node.has("shop_area"):
				shop_area().remove(entry.item)
			drop_to_floor(entry.item)
			stolen += 1
	var gold_won := SHOP_CASH_BASE + SHOP_CASH_PER_LEVEL * int(current_zone().get("level", 1))
	for stack in ItemFactory.coins(gold_won):
		drop_to_floor(stack)
	_grant_wanted_poster()
	offer_area = FloorArea.new(OFFER_SIZE)
	pending_reward = {}
	save_run("zone_map")
	return {"healed": player_hp - hp_before, "gold": gold_won, "stolen": stolen,
		"robbery": true, "banned": is_shop_banned(), "next": next_after_node()}


func is_reward_option(item: Item) -> bool:
	return item in pending_reward.get("options", [])


## Item de oferta (opção de escolha ainda não confirmada, ou item da loja ainda não pago).
func is_offer(item: Item) -> bool:
	return is_reward_option(item) or (current_node().get("kind", "") == "shop" and shop_price(item) >= 0)


## Põe uma oferta na área dela e grava o lugar fixo.
func offer(area: FloorArea, item: Item) -> void:
	area.auto_place(item)
	item.home_pos = item.floor_pos
	item.home_orientation = item.orientation()


## A oferta volta para o lugar dela, com o giro de quando foi posta lá: girada, uma
## peça comprida ficaria por cima da vizinha.
func send_offer_home(area: FloorArea, item: Item) -> void:
	item.set_orientation(item.home_orientation)
	area.place(item, item.home_pos)


## Quantas opções ainda dá para pegar na escolha em aberto.
func picks_left() -> int:
	if pending_reward.is_empty():
		return 0
	return pending_reward.picks - pending_reward.get("taken", []).size()


## Pegar uma opção (ela entrou na mochila): false se já pegou o máximo.
func take_option(item: Item) -> bool:
	if not is_reward_option(item):
		return false
	var taken: Array = pending_reward.get_or_add("taken", [])
	if item in taken:
		return true
	if picks_left() <= 0:
		return false
	taken.append(item)
	offer_area.remove(item)
	return true


## A opção saiu da mochila antes de confirmar: volta para o lugar dela.
func return_option(item: Item) -> void:
	pending_reward.get("taken", []).erase(item)
	backpack.remove(item)
	floor_area.remove(item)
	for host in backpack.items + floor_area.items:
		host.gems.erase(item)
	send_offer_home(offer_area, item)


## Acerta "taken" com o que está de fato na mochila (inclusive gema num socket dela).
## Chamar depois de mudanças na mochila. Não fecha a escolha: isso é confirm_rewards.
func claim_rewards() -> void:
	if pending_reward.is_empty():
		return
	var taken: Array = pending_reward.get_or_add("taken", [])
	for option in pending_reward.options:
		var inside := _in_backpack(option)
		if inside and not option in taken:
			taken.append(option)
			offer_area.remove(option)
		elif not inside and option in taken:
			taken.erase(option)


## Confirma a escolha: as opções pegas ficam, as outras somem.
func confirm_rewards() -> void:
	claim_rewards()
	var taken: Array = pending_reward.get("taken", [])
	if not pending_reward.is_empty():              # PLAYTEST
		Playtest.reward_taken(taken, pending_reward.get("options", []))   # PLAYTEST
	for option in pending_reward.get("options", []):
		if option in taken:
			continue
		offer_area.remove(option)
		floor_area.remove(option)
		for item in floor_area.items + backpack.items:
			item.gems.erase(option)
	offer_area = FloorArea.new(OFFER_SIZE)
	pending_reward = {}


## Fechar a recompensa (sair sem mais escolhas) = confirmar o que já foi pego.
func end_reward() -> void:
	confirm_rewards()


func _in_backpack(item: Item) -> bool:
	if item in backpack.items:
		return true
	return backpack.items.any(func(i): return item in i.gems)


## Para onde ir depois do nó atual (luta, descanso ou loja).
func next_after_node() -> String:
	if not zone_map.is_finished():
		return "zone_map"
	return "victory" if world.is_finished() else "world_map"


# ---------------------------------------------------------------- descanso

func rest_heal_amount() -> int:
	return maxi(1, roundi(max_hp() * REST_HEAL_PCT * Pact.heal_mult(pact)))


## O nó de descanso só pode ser usado uma vez ("done").
func rest(option: String) -> void:
	if current_node().get("done", false):
		return
	Playtest.rest_chosen(option)                   # PLAYTEST
	match option:
		"heal":
			player_hp = mini(player_hp + rest_heal_amount(), max_hp())
		"train":
			bonus_max_hp += REST_MAX_HP
			sync_max_hp()              # +4 de máxima = +4 de vida
	current_node()["done"] = true


## Opção de descanso no lugar de curar ou treinar: tira uma gema do socket (ela é destruída).
func rest_remove_gem(item: Item, gem: Item) -> bool:
	if current_node().get("done", false) or not _destroy_gem(item, gem):
		return false
	Playtest.rest_chosen("remove_gem")             # PLAYTEST
	current_node()["done"] = true
	return true


# ---------------------------------------------------------------- gemas e mochila

## Gemas encaixadas que o jogador pode tirar: [{item, gem}], da mochila e do chão.
func socketed_gems() -> Array:
	var result := []
	for item in backpack.items + floor_area.items:
		for gem in item.gems:
			result.append({"item": item, "gem": gem})
	return result


func _destroy_gem(item: Item, gem: Item) -> bool:
	if not gem in item.gems:
		return false
	item.gems.erase(gem)
	sync_max_hp()                  # a gema podia dar vida máxima
	return true


## Para onde a próxima expansão cresce: Vector2i(1, 0) coluna, (0, 1) linha,
## ZERO se não houver mais. Alterna coluna e linha, começando pela coluna.
func next_expansion() -> Vector2i:
	if backpack_expansions >= Shop.EXPAND_PRICES.size():
		return Vector2i.ZERO
	var can_col := backpack.size.x < BACKPACK_MAX.x
	var can_row := backpack.size.y < BACKPACK_MAX.y
	if can_col and (backpack_expansions % 2 == 0 or not can_row):
		return Vector2i(1, 0)
	return Vector2i(0, 1) if can_row else Vector2i.ZERO


## Preço da próxima expansão, ou -1 se não houver mais.
func expansion_price() -> int:
	if next_expansion() == Vector2i.ZERO:
		return -1
	return Shop.EXPAND_PRICES[backpack_expansions]


## A mochila cresce para a direita ou para baixo, então nada que já está nela sai do lugar.
func buy_expansion() -> bool:
	if shop_services_blocked():
		return false
	var grow := next_expansion()
	if grow == Vector2i.ZERO or not spend(expansion_price()):
		return false
	backpack.size += grow
	backpack_expansions += 1
	Playtest.shop_action("shop_service", {"service": "expansion", "size": [backpack.size.x, backpack.size.y]})   # PLAYTEST
	return true


# ---------------------------------------------------------------- loja

func shop_price_mult() -> float:
	return (ROBBED_PRICE_MULT if shops_robbed > 0 else 1.0) * Pact.shop_price_mult(pact)


func shop_services_blocked() -> bool:
	return shops_robbed > 0


func is_shop_banned() -> bool:
	return shops_robbed >= SHOP_BAN_AT


func is_shop_fight() -> bool:
	return current_node().get("kind", "") == "shop" and not current_node().get("encounter", {}).is_empty()


func start_shop_robbery() -> bool:
	var node := current_node()
	if node.get("kind", "") != "shop" or node.get("robbed", false):
		return false
	if not shop_stock().any(func(e): return not e.sold):
		return false
	var enemies := ["base:shopkeeper"] if shops_robbed == 0 else ["base:shopkeeper", "base:guild_guard"]
	node["encounter"] = {"id": "shop:robbery", "kind": "boss", "enemies": enemies, "robbery": true}
	save_run("node")
	return true


func start_shop_ambush() -> void:
	current_node()["encounter"] = {"id": "shop:ambush", "kind": "elite",
		"enemies": ["base:guild_guard", "base:guild_guard"], "ambush": true}
	save_run("node")


## Entrega o Cartaz de Procurado preso na mochila; se ela estiver cheia, derruba um item
## não preso para o chão para abrir espaço sem perder o item.
func _grant_wanted_poster() -> void:
	if backpack.items.any(func(i): return i.def.id == WANTED_POSTER):
		return
	var poster := ItemFactory.create(WANTED_POSTER)
	if poster == null:
		return
	if not backpack.auto_place(poster):
		var removable := backpack.items.filter(func(i): return not i.is_locked())
		if not removable.is_empty():
			var displaced: Item = removable.back()
			backpack.remove(displaced)
			drop_to_floor(displaced)
		backpack.auto_place(poster)
	sync_max_hp()


## Estoque da loja do nó atual. É sorteado na primeira visita e guardado no próprio nó.
func shop_stock() -> Array:
	var node := current_node()
	if not node.has("stock"):
		node["stock"] = Shop.make_stock(node.get("shop_type", "mixed"), shop_price_mult())
		Playtest.shop_entered(node.get("shop_type", "mixed"), node.stock)   # PLAYTEST
	return node.stock


func shop_type() -> String:
	return current_node().get("shop_type", "mixed")


## Estoque da loja como área flutuante (para a tela): os itens não vendidos, espalhados.
## Guardada no nó, como o estoque.
func shop_area() -> FloorArea:
	var node := current_node()
	if not node.has("shop_area"):
		var area := FloorArea.new(OFFER_SIZE)
		for entry in shop_stock():
			if not entry.sold:
				offer(area, entry.item)
		node["shop_area"] = area
	return node.shop_area


## Preço de um item do estoque (-1 se não está à venda).
func shop_price(item: Item) -> int:
	for entry in shop_stock():
		if entry.item == item and not entry.sold:
			return entry.price
	return -1


## Compra feita arrastando da loja: só paga e marca como vendido; quem colocou o item
## na mochila/chão foi a tela.
func buy_item(item: Item) -> bool:
	for entry in shop_stock():
		if entry.item == item and not entry.sold and spend(entry.price):
			entry.sold = true
			shop_area().remove(item)
			Playtest.shop_action("shop_buy", {"item": Playtest.item_info(item), "price": entry.price})   # PLAYTEST
			return true
	return false


## Venda feita soltando um item na loja (da mochila ou do chão): o item some e as
## moedas entram. Moedas, opções de recompensa e itens presos não se vendem.
func sell_item(item: Item) -> bool:
	if item.is_gold() or item.is_locked() or is_reward_option(item):
		return false
	backpack.remove(item)
	floor_area.remove(item)
	add_gold(Shop.sell_price(item))
	Playtest.shop_action("shop_sell", {"item": Playtest.item_info(item), "price": Shop.sell_price(item)})   # PLAYTEST
	return true


## Compra paga com as moedas da mochila; o item comprado cai no chão.
func buy(entry: Dictionary) -> bool:
	if entry.sold or not spend(entry.price):
		return false
	entry.sold = true
	if current_node().has("shop_area"):
		shop_area().remove(entry.item)
	drop_to_floor(entry.item)
	Playtest.shop_action("shop_buy", {"item": Playtest.item_info(entry.item), "price": entry.price})   # PLAYTEST
	return true


## Vende um item do chão. As moedas vão direto para a mochila (ou para o chão, se não couber).
func sell(item: Item) -> bool:
	if not item in floor_area.items or item.is_gold() or item.is_locked() or is_reward_option(item):
		return false
	floor_area.remove(item)
	add_gold(Shop.sell_price(item))
	Playtest.shop_action("shop_sell", {"item": Playtest.item_info(item), "price": Shop.sell_price(item)})   # PLAYTEST
	return true


## Tira uma gema do socket pagando (a gema é destruída).
func shop_remove_gem(item: Item, gem: Item) -> bool:
	if shop_services_blocked():
		return false
	if not gem in item.gems or not spend(Shop.gem_remove_price(shop_type())):
		return false
	Playtest.shop_action("shop_service", {"service": "remove_gem", "item": item.def.id, "gem": gem.def.id})   # PLAYTEST
	return _destroy_gem(item, gem)


func buy_heal() -> bool:
	if shop_services_blocked():
		return false
	if player_hp >= max_hp() or not spend(Shop.HEAL_PRICE):
		return false
	heal(Shop.HEAL_AMOUNT)
	Playtest.shop_action("shop_service", {"service": "heal"})   # PLAYTEST
	return true


# ---------------------------------------------------------------- salvar e continuar

## Grava a run (RunSave). `at` muda o ponto de retomada (ver `screen`).
## Pontos de gravação: telas de mapa ao abrir, entrar num nó, vencer uma luta e o
## "Salvar e sair" do menu de pausa (fora da luta).
func save_run(at := "") -> void:
	if at != "":
		screen = at
	RunSave.save(to_save())


## A run em dados simples. Todos os itens (mochila, chão, ofertas, opções de recompensa
## e as gemas encaixadas neles) vão numa tabela só, e cada lugar guarda índices nela:
## assim uma opção de recompensa que está na mochila continua sendo O MESMO item.
func to_save() -> Dictionary:
	var table: Array = []
	for list in [backpack.items, floor_area.items, offer_area.items,
			pending_reward.get("options", []), pending_reward.get("taken", [])]:
		for item in list:
			_add_to_table(table, item)
	var items := []
	for item in table:
		var d: Dictionary = item.to_save()
		d.gems = _refs(table, item.gems)
		items.append(d)
	var reward := {}
	if not pending_reward.is_empty():
		reward = {"options": _refs(table, pending_reward.options), "picks": pending_reward.picks,
			"taken": _refs(table, pending_reward.taken)}
	return {
		"version": SAVE_VERSION, "screen": screen, "build_id": build_id, "items": items,
		"backpack": _refs(table, backpack.items), "backpack_size": backpack.size,
		"floor": _refs(table, floor_area.items), "offers": _refs(table, offer_area.items), "reward": reward,
		"player_hp": player_hp, "known_max_hp": _known_max_hp, "bonus_max_hp": bonus_max_hp,
		"backpack_expansions": backpack_expansions, "shops_robbed": shops_robbed, "pact": pact.duplicate(), "fights_won": fights_won,
		"asked_questions": asked_questions.duplicate(), "asked_count": _asked_count,
		"tag_weights": tag_weights.duplicate(), "stats": run_stats.duplicate(),
		"world": world.to_save(), "zone_map": zone_map.to_save() if zone_map else {},
		"playtest_run": Playtest.run_id,           # PLAYTEST
	}


static func _add_to_table(table: Array, item: Item) -> void:
	if item in table:
		return
	table.append(item)
	for gem in item.gems:
		_add_to_table(table, gem)


static func _refs(table: Array, list: Array) -> Array:
	return list.map(func(i): return table.find(i))


static func _pick(table: Array, ids: Array) -> Array:
	return ids.map(func(i): return table[i] if i >= 0 and i < table.size() else null) \
		.filter(func(x): return x != null)


## Volta a run salva. false (e nada muda) se o save não serve: versão diferente ou
## sem mapa. Itens cujo molde sumiu (mod removido) ficam de fora; item que não cabe
## mais no lugar dele na mochila vai para o chão.
func from_save(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION or data.get("world", {}).get("layers", []).is_empty():
		return false
	var table := []
	for d in data.get("items", []):
		var plain: Dictionary = d.duplicate()
		plain.gems = []
		table.append(Item.from_save(plain))
	for i in table.size():
		if table[i] != null:
			table[i].gems = _pick(table, data.items[i].get("gems", []))
	backpack = Backpack.new(data.get("backpack_size", GRID_SIZE))
	floor_area = FloorArea.new(FLOOR_SIZE)
	offer_area = FloorArea.new(OFFER_SIZE)
	for item in _pick(table, data.get("floor", [])):
		floor_area.items.append(item)
	for item in _pick(table, data.get("offers", [])):
		offer_area.items.append(item)
	for item in _pick(table, data.get("backpack", [])):
		if not backpack.place(item, item.pos):
			drop_to_floor(item)
	pending_reward = {}
	var reward: Dictionary = data.get("reward", {})
	if not reward.is_empty():
		var options := _pick(table, reward.options)
		pending_reward = {"options": options, "picks": mini(int(reward.picks), options.size()),
			"taken": _pick(table, reward.taken)}
	build_id = data.get("build_id", "")
	bonus_max_hp = int(data.get("bonus_max_hp", 0))
	backpack_expansions = int(data.get("backpack_expansions", 0))
	shops_robbed = int(data.get("shops_robbed", 0))
	var saved_pact: Variant = data.get("pact", {})
	pact = Pact.clean(saved_pact) if saved_pact is Dictionary else {}
	fights_won = int(data.get("fights_won", 0))
	asked_questions = data.get("asked_questions", {}).duplicate()
	_asked_count = int(data.get("asked_count", 0))
	tag_weights = data.get("tag_weights", {}).duplicate()
	run_stats = data.get("stats", {}).duplicate()
	_unflushed = {}
	world = WorldMap.new()
	world.restore(data.world)
	zone_map = null
	if not data.get("zone_map", {}).is_empty():
		zone_map = ZoneMap.new()
		zone_map.restore(data.zone_map)
		zone_map.zone = world.current
	screen = data.get("screen", "world_map")
	if zone_map == null:
		screen = "world_map"
	elif screen in ["node", "reward"] and zone_map.current.is_empty():
		screen = "zone_map"
	_known_max_hp = int(data.get("known_max_hp", max_hp()))
	player_hp = int(data.get("player_hp", max_hp()))
	sync_max_hp()                    # itens que mudaram de vida máxima desde o save
	player_hp = clampi(player_hp, 1, max_hp())
	return true


## Continuar: carrega o save. false = não havia save ou ele não serve (aí a run é nova).
func continue_run() -> bool:
	var data := RunSave.load_data()
	if data.is_empty() or not from_save(data):
		new_run()
		return false
	Playtest.run_continued(str(data.get("playtest_run", "")))   # PLAYTEST
	return true


## Cena onde a run salva continua.
func resume_scene() -> String:
	match screen:
		"zone_map":
			return "res://ui/map/zone_map_screen.tscn"
		"reward":
			return "res://ui/reward/reward_screen.tscn"
		"node":
			if is_shop_fight():
				return "res://ui/battle/battle_screen.tscn"
			var scenes: Dictionary = load("res://ui/map/zone_map_screen.gd").SCENES
			return scenes.get(current_node().get("kind", "fight"), scenes.fight)
	return "res://ui/map/world_map_screen.tscn"


# ---------------------------------------------------------------- estatísticas

## Soma `amount` ao contador `key` da run; com elemento, soma também em "key:elemento".
## (Uma chave já com ":" soma só nela: Battle._count_damage divide o dano por elemento.)
func count(key: String, amount := 1, element := "") -> void:
	if amount == 0:
		return
	for k in ([key] if element == "" else [key, key + ":" + element]):
		run_stats[k] = int(run_stats.get(k, 0)) + amount
		_unflushed[k] = int(_unflushed.get(k, 0)) + amount


## Passa para o perfil o que a run contou desde a última vez (fim de luta ou derrota).
## Sair no meio da luta não passa nada: a luta recomeça ao continuar.
func flush_stats() -> void:
	Profile.add_many(_unflushed)
	_unflushed = {}
