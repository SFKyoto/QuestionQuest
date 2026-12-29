class_name Battle
extends RefCounted
## Uma luta, SEM interface. A tela só chama estes métodos e mostra o estado.
##
## Turno do jogador:  start_turn() -> play() quantas vezes a energia deixar -> end_turn()
## end_turn(): descarta a mão, inimigos executam a intenção, começa o próximo turno.
##
## Efeitos de carta (chaves de "hit"/"miss" no JSON; ver Registry._clean_card_effect):
##   damage, block, heal       como antes
##   hits N                    o dano acontece N vezes
##   pierce                    o dano ignora o bloqueio
##   all_enemies               acerta todos os inimigos vivos
##   splash F                  os OUTROS inimigos levam F × o dano do golpe (0.5 = metade)
##   <status> N                qualquer status de statuses.json ("poison": 3); dot e
##                             debuff vão para o(s) alvo(s), buff para o jogador (ver Status)
##   draw N / energy N         compra cartas / ganha energia agora
##   self {<status>: N}        status em VOCÊ, de qualquer tipo (cartas de dois gumes:
##                             "self": {"burn": 4} = você ganha Queimadura 4)
## Inimigos usam as mesmas chaves nos moves: attack, hits, block, heal e status
## (buff nele mesmo, dot e debuff no jogador).

const HAND_SIZE := 5
const GENERATION_BONUS := 1.25   # carta que segue o ciclo de geração da anterior
const TIER_SHIFT_BONUS := 0.15   # por tier da pergunta acima (+) ou abaixo (−) do da carta
const COMBO_BONUS := 2           # dano extra por acerto seguido

var bag: Backpack
var enemies: Array = []
var draw_pile: Array = []
var hand: Array = []
var discard: Array = []
var energy := 0
var block := 0
var combo := 0
var last_elements: Array = []   # elementos do último acerto (ciclo de geração; multielemental = 2)
var question_element := ""      # elemento da última pergunta sorteada (multielemental: um dos dois)
var player_status := {}  # Veneno, Fraco, Vulnerável, Força do jogador (ver Status)
var turn := 0
var status_damage := {} # id do status -> dano causado nesta luta (relatórios)
## Só para a simulação (--legacy-damage): bônus percentuais multiplicando, como até a
## 0.5.0, para comparar com quem jogou aquela versão.
static var legacy_multiply := false
var _hits_taken := {}    # dono (Enemy ou PLAYER) -> golpes levados neste turno (Erosão)
const PLAYER := "player"
var messages: Array = [] # histórico legível para a tela
var last_calc := {}       # conta do último golpe de carta no alvo escolhido (log)
var _zone_on_attack := {} # tema de zona: status que todo ataque inimigo aplica em você


## scale = {hp, damage} de Encounters.scale(); vazio = inimigos com a força do JSON.
## scale.on_attack = {status: n} que todo ataque inimigo aplica (tema de zona, Game.enemy_scale).
func _init(encounter: Dictionary, backpack: Backpack, scale: Dictionary = {}) -> void:
	bag = backpack
	_zone_on_attack = scale.get("on_attack", {})
	Game.sync_max_hp()     # rede de segurança: alguma mudança na mochila que não sincronizou
	for id in encounter.enemies:
		enemies.append(Enemy.new(Registry.get_def("enemies", id),
			scale.get("hp", 1.0), scale.get("damage", 1.0), encounter.get("kind", "fight")))
	draw_pile = Deck.build(bag)
	draw_pile.shuffle()
	var ctx := {"heal": 0}
	Skills.trigger("battle_start", ctx, bag)
	_heal_player(ctx.heal)
	_apply_skill_statuses(ctx)
	start_turn()
	Playtest.fight_started(self)                   # PLAYTEST


func alive_enemies() -> Array:
	return enemies.filter(func(e): return not e.is_dead())


func state() -> String:
	if Game.player_hp <= 0:
		return "lost"
	if alive_enemies().is_empty():
		return "won"
	return "ongoing"


# ---------------------------------------------------------------- turno

func start_turn() -> void:
	turn += 1
	_hits_taken = {}
	block = int(block * Status.block_keep(player_status))   # 0, salvo poder (Fortificado)
	var energy_delta := Status.energy_delta(player_status)  # Ímpeto: antes de ele decair
	_player_status_moment("turn_start")
	if Game.player_hp <= 0:
		return
	var ctx := {"energy": Game.max_energy(), "block": 0, "heal": 0}
	Skills.trigger("turn_start", ctx, bag)
	energy = maxi(0, ctx.energy + energy_delta)
	_gain_player_block(ctx.block)
	_heal_player(ctx.heal)
	_apply_skill_statuses(ctx)
	if Game.player_hp <= 0:
		return
	draw(HAND_SIZE)
	for e in alive_enemies():
		e.choose_intent()


func draw(count: int) -> void:
	for i in count:
		if draw_pile.is_empty():
			draw_pile = discard
			discard = []
			draw_pile.shuffle()
		if draw_pile.is_empty():
			return
		hand.append(draw_pile.pop_back())


func end_turn() -> void:
	var pt_before := Playtest.before_turn_end(self)   # PLAYTEST
	_end_turn()
	Playtest.turn_ended(self, pt_before)           # PLAYTEST


func _end_turn() -> void:
	discard.append_array(hand)
	hand.clear()
	_player_status_moment("turn_end")
	if Game.player_hp <= 0:
		return
	_hits_taken.erase(PLAYER)
	for e in alive_enemies():
		_enemy_act(e)
		if Game.player_hp <= 0:
			return
	start_turn()


func _enemy_act(e: Enemy) -> void:
	var kept := int(e.block * Status.block_keep(e.status))   # antes do decaimento do começo do turno
	_enemy_status_moment(e, "turn_start")
	if e.is_dead():
		return
	var move := e.intent
	e.block = kept + _block_gain(e, e.move_value(move, "block"))
	if e.is_dead():
		return
	var before := e.hp
	e.hp = mini(e.hp + e.move_value(move, "heal"), e.max_hp)
	Status.on_heal(e.status, e.hp - before)
	if move.has("attack"):
		for i in int(move.get("hits", 1)):
			var nth := int(_hits_taken.get(PLAYER, 0)) + 1
			var ctx := {"enemy": e, "damage": float(enemy_hit_damage(e, move, nth))}
			Skills.trigger("enemy_attack", ctx, bag)
			var damage := int(round(ctx.damage))
			var absorbed := mini(block, damage)
			block -= absorbed
			Game.player_hp -= damage - absorbed
			Game.count("damage_taken", damage - absorbed)
			Game.count("block_used", absorbed)
			_hits_taken[PLAYER] = nth
			messages.append(tr("battle.log.enemy") % [e.display_name(), damage - absorbed, absorbed])
			if Game.player_hp <= 0:
				return
			_status_moment(e, "on_hit_dealt")
			_player_status_moment("on_hit_taken")
			if e.is_dead():
				return
		_status_moment(e, "on_attack")
		for id in _zone_on_attack:
			Status.add(player_status, id, _zone_on_attack[id])
	var applied := Status.in_effect(move)
	for id in applied:
		if Status.for_everyone(id):
			for h in _holders():
				Status.add(_statuses_of(h), id, applied[id])
		elif not Status.for_caster(id):
			Status.add(player_status, id, applied[id])
	_enemy_status_moment(e, "on_act")
	_enemy_status_moment(e, "turn_end")
	# buffs dele entram depois do fim do turno: valem até a próxima ação (ver Status)
	for id in applied:
		if Status.for_caster(id):
			Status.add(e.status, id, applied[id])


# ---------------------------------------------------------------- status: donos
## Um "dono" de status é null (o jogador) ou um Enemy.

func _player_status_moment(moment: String) -> void:
	_status_moment(null, moment)


func _enemy_status_moment(e: Enemy, moment: String) -> void:
	_status_moment(e, moment)


## Um momento (Status.MOMENTS) dos status de um dono: dano, splash, lifesteal e spread.
func _status_moment(h, moment: String) -> void:
	for t in Status.trigger(_statuses_of(h), moment):
		if _is_dead(h):
			return
		var dealt := _hurt(h, t.damage, t.blockable)
		status_damage[t.id] = int(status_damage.get(t.id, 0)) + dealt
		messages.append(tr("battle.log.status") % [_name_of(h), dealt, Status.display(t.id)])
		var splashed := 0
		if t.splash > 0.0:
			for o in _side_others(h):
				splashed += _hurt(o, int(round(t.damage * t.splash)), t.blockable)
		if h != null:                          # dano por turno nos inimigos (estatísticas)
			Game.count("damage_dealt", dealt + splashed)
			Game.count("dot", dealt + splashed, _status_element(t.id))
		if t.lifesteal > 0.0 and h != null:
			_heal_player(int(round(dealt * t.lifesteal)))
		if not t.spread.is_empty():
			var to: Array = _side_others(h)
			if t.spread.to == "all_others":
				to = _holders().filter(func(o): return o != h)
			elif t.spread.to == "one_other":
				to = [to.pick_random()] if not to.is_empty() else []
			for o in to:
				Status.add(_statuses_of(o), t.spread.status, t.spread.amount)


## Todos os donos vivos: o jogador e os inimigos.
func _holders() -> Array:
	return [null] + alive_enemies()


## Os aliados do dono (o jogador não tem).
func _side_others(h) -> Array:
	return [] if h == null else alive_enemies().filter(func(e): return e != h)


func _statuses_of(h) -> Dictionary:
	return player_status if h == null else h.status


func _is_dead(h) -> bool:
	return Game.player_hp <= 0 if h == null else h.is_dead()


func _name_of(h) -> String:
	return tr("ui.battle.you") if h == null else h.display_name()


## Dano de status num dono; blockable = o bloqueio dele absorve. Devolve o que tirou de vida.
func _hurt(h, amount: int, blockable: bool) -> int:
	if amount <= 0:
		return 0
	if h != null:
		return h.take_damage(amount, not blockable)
	var absorbed: int = mini(block, amount) if blockable else 0
	block -= absorbed
	Game.player_hp -= amount - absorbed
	Game.count("damage_taken", amount - absorbed)
	Game.count("block_used", absorbed)
	return amount - absorbed


## Elemento de um status, para as estatísticas; fusões (Brasa, Magma...) = "fusion".
static func _status_element(id: String) -> String:
	var element: String = Registry.get_def("statuses", id).get("element", "")
	return element if element in Elements.ALL else "fusion"


## Bloqueio que o jogador ganha (carta, skill), já com quebra-bloqueio, contado nas estatísticas.
func _gain_player_block(amount: int) -> void:
	var gained := _block_gain(null, amount)
	block += gained
	Game.count("block_gained", gained)


## O dono vai ganhar `amount` de bloqueio: os quebra-bloqueio (Estilhaço) comem parte
## e viram dano nele. Devolve quanto bloqueio ele de fato ganha.
func _block_gain(h, amount: int) -> int:
	amount = int(amount * Status.block_gain_mult(_statuses_of(h)))   # Derretido
	if amount <= 0:
		return 0
	var r := Status.break_block(_statuses_of(h), amount)
	if r.damage > 0:
		var dealt := _hurt(h, r.damage, false)
		messages.append(tr("battle.log.status") % [_name_of(h), dealt, Status.display(r.id)])
	return r.block


## Status que skills (relíquias e afins) deram neste gatilho: ctx.status em você,
## ctx.enemy_status em todos os inimigos vivos.
func _apply_skill_statuses(ctx: Dictionary) -> void:
	for id in ctx.get("status", {}):
		Status.add(player_status, id, ctx.status[id])
	for id in ctx.get("enemy_status", {}):
		for e in alive_enemies():
			Status.add(e.status, id, ctx.enemy_status[id])


func _heal_player(amount: int) -> void:
	var before := Game.player_hp
	Game.heal(amount)
	Status.on_heal(player_status, Game.player_hp - before)


## Dano de UM golpe do move do inimigo, como a intenção mostra (nth = qual golpe que o
## jogador leva no turno): (ataque + Força/Enredado dele) × Fraco dele × Vulnerável do
## jogador + Marcado/Erosão do jogador − armadura.
func enemy_hit_damage(e: Enemy, move: Dictionary, nth := 1) -> int:
	var damage := float(e.move_value(move, "attack") + Status.damage_bonus(e.status))
	damage *= Status.damage_mult(e.status, player_status)
	damage += Status.hit_taken_bonus(player_status, nth)
	return maxi(0, int(round(damage)) - Game.armor())


# ---------------------------------------------------------------- jogar carta

## target: um Enemy para cartas "enemy", ou null para cartas "self".
func can_play(card: Dictionary, target) -> bool:
	if not card in hand or energy < card.cost:
		return false
	if card.target == "enemy":
		return target is Enemy and not target.is_dead()
	return target == null


## Pergunta para a carta: tópico do elemento, no tier da carta (QuestionBank.card_tier:
## raridade + 1). Sem pergunta nova nesse tier, vem uma de um tier acima ou abaixo, que
## dá bônus ou penalidade no dano (QuestionBank.shift).
## Evita as que já saíram na run (Game.asked_questions), não só nesta luta.
func pick_question(card: Dictionary) -> Dictionary:
	question_element = Elements.of_card(card).pick_random()       # multielemental: qualquer um dos dois
	var bonus := Pact.question_tier_bonus(Game.pact)
	var q := QuestionBank.pick(question_element, QuestionBank.card_tier(card, bonus), Game.asked_questions)
	if not q.is_empty():
		Game.mark_asked(q.id)
	return q


## Resolve a carta depois que o jogador respondeu.
func play(card: Dictionary, target, question: Dictionary, correct: bool) -> void:
	var pt_before := Playtest.before_card(self, card, question)   # PLAYTEST
	_play(card, target, question, correct)
	Playtest.card_played(self, card, target, question, correct, pt_before)   # PLAYTEST


func _play(card: Dictionary, target, question: Dictionary, correct: bool) -> void:
	energy -= card.cost
	hand.erase(card)
	discard.append(card)
	var effect: Dictionary = card.hit if correct else card.miss
	if correct:
		combo = mini(combo + 1, Game.max_combo())

	var targets := _targets(card, target, effect)
	var dealt := 0
	last_calc = {}
	if effect.get("damage", 0) > 0:
		for t in targets:
			dealt += _deal_damage(card, t, question, effect, correct, t == target)
		_player_status_moment("on_attack")       # Precisão gasta depois da carta inteira
	var applied := Status.in_effect(effect)
	for id in applied:
		if Status.for_everyone(id):
			for h in _holders():
				Status.add(_statuses_of(h), id, applied[id])
		elif Status.for_caster(id):
			Status.add(player_status, id, applied[id])
		else:
			for t in targets:
				Status.add(t.status, id, applied[id])
	var own := Status.in_effect(effect.get("self", {}))
	for id in own:
		Status.add(player_status, id, own[id])
	energy += int(effect.get("energy", 0))
	draw(int(effect.get("draw", 0)))

	var ctx := {"card": card, "combo": combo, "keep_combo": false,
		"block": int(effect.get("block", 0)), "heal": int(effect.get("heal", 0))}
	Skills.trigger("answer_correct" if correct else "answer_wrong", ctx, bag)
	_gain_player_block(ctx.block)
	_heal_player(ctx.heal)
	Game.count("cards")
	for e in Elements.of_card(card):                             # multielemental conta nos dois
		Game.count("cards:" + e)
	_count_damage(card, effect, target, dealt)
	if not question.is_empty():
		var qe: String = question_element if question_element in Elements.of_card(card) else card.element
		Game.count("questions", 1, qe)
		Game.count("correct", 1 if correct else 0, qe)

	if correct:
		last_elements = Elements.of_card(card)
	elif not ctx.keep_combo:
		combo = 0
		last_elements = []

	messages.append(tr("battle.log.hit" if correct else "battle.log.miss") % [
		Registry.display_name("cards", card.id), dealt, ctx.block, ctx.heal])
	if not last_calc.is_empty():
		messages.append(damage_text(card, last_calc))
	if not correct:
		var penalty := Pact.wrong_answer_damage(Game.pact)
		if penalty > 0:
			Game.player_hp -= penalty
			Game.count("damage_taken", penalty)
			messages.append(tr("battle.log.strict_grading") % penalty)
	# por último: o bônus acima usou o tier efetivo de ANTES desta resposta
	if not question.is_empty():
		QuestionStats.record(question, correct)
	for h in _holders():                       # Orvalho e afins: reagem à resposta
		_status_moment(h, "on_correct" if correct else "on_wrong")
	_player_status_moment("on_act")


## Partes do dano da carta: [{element, amount}]. A primeira leva a Força e, no acerto, o
## poder da carta; carta multielemental tem uma segunda parte ("damage2") do element2.
func damage_parts(card: Dictionary, effect: Dictionary, correct: bool) -> Array:
	var first := float(effect.get("damage", 0)) + Status.damage_bonus(player_status)
	if correct:
		first += card.power
	var parts := [{"element": card.element, "amount": first}]
	var els := Elements.of_card(card)
	if els.size() > 1 and float(effect.get("damage2", 0)) > 0.0:
		parts.append({"element": els[1], "amount": float(effect.damage2)})
	return parts


## O último acerto gera algum elemento desta carta? (ciclo de geração: bônus de dano)
func generates(card: Dictionary) -> bool:
	var els := Elements.of_card(card)
	return last_elements.any(func(l): return Elements.GENERATES[l] in els)


## Dano das cartas nas estatísticas: o total, e cada elemento com a fatia dele.
func _count_damage(card: Dictionary, effect: Dictionary, target, dealt: int) -> void:
	Game.count("damage_dealt", dealt)
	var parts := damage_parts(card, effect, true)
	if parts.size() == 1 or not target is Enemy:
		Game.count("damage_dealt:" + card.element, dealt)
		return
	var weights := parts.map(func(p): return maxf(0.0, p.amount * Elements.damage_multiplier(p.element, target.element())))
	var total: float = weights.reduce(func(a, b): return a + b, 0.0)
	var given := 0
	for i in parts.size():
		var share := dealt - given if i == parts.size() - 1 else roundi(dealt * weights[i] / maxf(total, 0.001))
		given += share
		Game.count("damage_dealt:" + parts[i].element, share)


## Alvos da carta: o inimigo escolhido, todos os vivos ("all_enemies") ou nenhum (carta "self").
func _targets(card: Dictionary, target, effect: Dictionary) -> Array:
	if card.target != "enemy" or not target is Enemy:
		return []
	return alive_enemies() if effect.get("all_enemies", false) else [target]


## Conta de UM golpe da carta no alvo. Os bônus percentuais SOMAM entre si (não
## multiplicam), para nenhuma pilha de bônus explodir o dano:
##   dano = (dano da carta + poder + Força + combo + skills que somam)
##          × (1 + elemento + ciclo + pergunta + skills % + status %)
## Multielemental: cada parte usa o bônus de elemento dela.
## target null = sem alvo (prévia na mão: sem elemento nem status do inimigo).
## shift = tiers da pergunta acima (+) ou abaixo (−) do da carta (0 = sem bônus). preview = a prévia da carta: conta o
## combo como se a resposta fosse certa e ignora skills de sorte.
## Devolve {per_hit, base, adds: [{name, value}], bonuses: [{name, pct}], mult}.
func damage_calc(card: Dictionary, target: Enemy, effect: Dictionary, correct: bool,
		shift := 0, preview := false) -> Dictionary:
	var base := float(effect.get("damage", 0))
	var adds := []
	var bonuses := []
	var strength := Status.damage_bonus(player_status)
	if strength != 0:
		adds.append({"name": tr("ui.card.strength"), "value": strength})
	var flat := 0.0                                       # entra só na primeira parte
	if correct:
		if card.power != 0:
			adds.append({"name": tr("battle.calc.power"), "value": card.power})
		var now := mini(combo + 1, Game.max_combo()) if preview else combo
		if now > 1:
			flat += COMBO_BONUS * (now - 1)
			adds.append({"name": tr("battle.calc.combo"), "value": COMBO_BONUS * (now - 1)})
		if generates(card):
			bonuses.append({"name": tr("battle.calc.cycle"), "pct": GENERATION_BONUS - 1.0})
		if shift != 0:
			bonuses.append({"name": tr("battle.calc.question") % shift, "pct": TIER_SHIFT_BONUS * shift})
		var ctx := {"card": card, "enemy": target, "combo": now, "damage": 0.0, "pct": 0.0,
			"adds": [], "bonuses": [], "preview": preview}
		Skills.trigger("calc_damage", ctx, bag)
		flat += ctx.damage
		adds.append_array(ctx.adds)
		for b in ctx.bonuses:
			bonuses.append({"name": b.name, "pct": b.value})
	for b in Status.damage_bonuses(player_status, target.status if target else {}):
		bonuses.append({"name": Status.display(b.id), "pct": b.pct})
	var shared := 0.0
	var shared_mult := 1.0                                # conta antiga (até 0.5.0): multiplicava
	for b in bonuses:
		shared += b.pct
		shared_mult *= maxf(0.0, 1.0 + b.pct)

	var total := 0.0
	var amount_sum := 0.0
	var part_hits: Array = []
	var parts := damage_parts(card, effect, correct)
	for i in parts.size():
		var amount: float = parts[i].amount + (flat if i == 0 else 0.0)
		var element_pct := 0.0
		if target:
			element_pct = Elements.damage_multiplier(parts[i].element, target.element()) - 1.0
			if element_pct != 0.0:
				bonuses.append({"name": "%s/%s" % [Elements.display(parts[i].element),
					Elements.display(target.element())], "pct": element_pct})
		var part_total: float
		if legacy_multiply:
			part_total = amount * shared_mult * maxf(0.0, 1.0 + element_pct)
		else:
			part_total = amount * maxf(0.0, 1.0 + shared + element_pct)
		total += part_total
		part_hits.append(maxi(0, int(round(part_total))))
		amount_sum += amount
	var per_hit := maxi(0, int(round(total)))
	return {"per_hit": per_hit, "part_hits": part_hits, "base": base, "amount": amount_sum, "adds": adds,
		"bonuses": bonuses, "mult": total / amount_sum if amount_sum > 0.0 else 1.0}


## Prévia da barra de vida: quanto de VIDA o alvo perderia com a carta, no acerto
## (no tier da carta, shift = 0, como o número da carta) ou no erro. Conta golpes, bloqueio,
## perfurar e o bônus por golpe levado (Erosão). Não muda nada na luta.
func preview_hp_loss(card: Dictionary, target: Enemy, correct: bool) -> int:
	var effect: Dictionary = card.hit if correct else card.miss
	if float(effect.get("damage", 0)) + float(effect.get("damage2", 0)) <= 0.0:
		return 0
	var per_hit: int = damage_calc(card, target, effect, correct, 0, true).per_hit
	var block := target.block
	var hp := target.hp
	var lost := 0
	for i in int(effect.get("hits", 1)):
		if hp - lost <= 0:
			break
		var nth := int(_hits_taken.get(target, 0)) + i + 1
		var amount := per_hit + Status.hit_taken_bonus(target.status, nth)
		var absorbed := 0 if effect.get("pierce", false) else mini(block, amount)
		block -= absorbed
		lost += amount - absorbed
	return mini(lost, maxi(hp, 0))


## "Conta: 30 +4 poder +1 Força = 35 × 350%(+100% Metal/Madeira, +100% Precisão…) = 123"
func damage_text(card: Dictionary, calc: Dictionary) -> String:
	var sum := "%d" % int(round(calc.base))
	for a in calc.adds:
		sum += " %+d %s" % [int(round(a.value)), a.name]
	var bonus_texts: Array = calc.bonuses.map(func(b): return "%+d%% %s" % [int(round(b.pct * 100)), b.name])
	var mult := "%d%%" % int(round(calc.mult * 100))
	if not bonus_texts.is_empty():
		mult += " (%s)" % ", ".join(bonus_texts)
	return tr("battle.log.calc") % [Registry.display_name("cards", card.id), sum,
		int(round(calc.amount)), mult, calc.per_hit]


## main = é o alvo escolhido (só ele espalha o "splash" nos outros).
func _deal_damage(card: Dictionary, target: Enemy, question: Dictionary, effect: Dictionary, correct: bool, main := true) -> int:
	var shift_val := QuestionBank.shift(card, question, Pact.question_tier_bonus(Game.pact)) if correct else 0
	var calc := damage_calc(card, target, effect, correct, shift_val)
	if main:
		last_calc = calc
	var per_hit: int = calc.per_hit
	var hits := int(effect.get("hits", 1))
	var total := 0
	for i in hits:
		if target.is_dead():
			break
		var nth := int(_hits_taken.get(target, 0)) + 1
		total += target.take_damage(per_hit + Status.hit_taken_bonus(target.status, nth), effect.get("pierce", false))
		_hits_taken[target] = nth
		_player_status_moment("on_hit_dealt")
		_status_moment(target, "on_hit_taken")
	if main and effect.has("splash") and not effect.get("all_enemies", false):
		var splash := int(round(per_hit * hits * float(effect.splash)))
		for other in alive_enemies():
			if other != target:
				total += other.take_damage(splash)
	return total
