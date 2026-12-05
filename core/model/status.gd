class_name Status
extends RefCounted
## Status de luta, definidos em content/<pack>/statuses.json (mods podem criar os seus).
## Jogador (Battle.player_status) e inimigos (Enemy.status) guardam {id: stacks};
## 0 some do dicionário. Os ids são completos ("base:poison").
##
## Campos de um status no JSON:
##   kind              "dot", "debuff" ou "buff". Buff vai para quem usa a carta/move;
##                     dot e debuff vão para o alvo.
##   element           elemento dono (opcional; sem ele, o status é universal)
##   color             cor do nome na tela
##   tick              momento em que causa dano: um de MOMENTS (sem tick = sem dano)
##   damage_per_stack  dano por stack no tick (padrão 1)
##   blockable         o bloqueio do dono absorve o dano do tick (padrão false)
##   decay             {"when": momento ou "never", "mode": "one" | "all" | "half"}, ou uma
##                     lista dessas regras (perde de jeitos diferentes em momentos diferentes)
##                     one = perde 1; all = zera; half = fica com a metade (para baixo)
##   applies_to        "everyone": a carta/move põe o status em TODOS, inclusive em quem
##                     usou (Esmagamento da Terra). Sem ele, vale o "kind".
##   spread            no tick, passa stacks para outros: {"status": id (padrão: ele mesmo),
##                     "fraction": F (dos stacks atuais, para baixo), "to": "one_other"
##                     (um aliado do dono) | "side_others" (todos os aliados) | "all_others"
##                     (todos, dos dois lados)}
##   splash            no tick, os aliados do dono levam F × o dano
##   lifesteal         no tick de um inimigo, o jogador cura F × o dano causado
##   heal_removes      true: quando o dono cura, perde stacks iguais à cura
##   block_breaker     true: quando o dono ganha bloqueio, cada stack anula 1 ponto e vira
##                     dano (damage_per_stack por ponto), gastando o stack
##   fusion            {"of": [a, b]}: quando o dono tem a e b, os dois perdem o menor valor
##                     e este status ganha esse valor (geração do Wu Xing: Madeira+Fogo...)
##
## Controle do Wu Xing: dois status com elemento, do mesmo "kind" e de um kind de
## CANCEL_KINDS (hoje só "dot"), em que um elemento controla o outro (Água apaga Fogo),
## se cancelam no dono: os dois perdem o menor valor.
## Fusões e cancelamentos acontecem sempre que um status é adicionado (Status.add).
##   modifiers         damage_dealt_mult   × no dano que o dono causa (se tiver stack)
##                     damage_taken_mult   × no dano que o dono recebe (se tiver stack)
##                     damage_dealt_per_stack  + por stack no dano de cada golpe do dono
##                       (negativo: Enredado tira dano de cada golpe)
##                     damage_dealt_pct_per_stack  +F × stacks no dano do dono (Fluxo: 0.05)
##                     damage_taken_per_stack  + por stack em cada golpe que o dono LEVA
##                     erosion_per_stack   o n-ésimo golpe que o dono leva no turno
##                       ganha +n × stacks × F (Erosão: 1º +2, 2º +4 com 2 stacks)
##                     block_gain_mult     × no bloqueio que o dono ganha (Derretido)
##                     energy_per_stack    energia a mais/menos por stack no começo do
##                       turno do jogador (Ímpeto: -1), antes do decaimento
##   grants            {"status": id, "per_stack": F, "when": momento}: nesse momento o
##                     dono ganha floor(stacks × F) daquele status (Crescimento -> Força)
##   grows             {"amount": N, "when": momento}: o status ganha N sozinho nesse
##                     momento, se o dono já tiver (Fluxo cresce a cada acerto)
##   tick_bonus        {"status": id, "per_stack": N}: quando AQUELE status do dono faz
##                     tick, causa +N por stack deste (Soterrado aumenta o Esmagamento)
##   overrides         PODER: enquanto o dono tiver este status, muda as regras de outros:
##                     {"base:strength": {"decay": {...}}} troca campos daquele status
##                     (decay, modifiers, tick, damage_per_stack, blockable);
##                     {"block": {"keep": 0.5}} guarda essa fração do bloqueio na virada
##                     do turno (o padrão é perder tudo).
##
## Momentos, sempre do turno do DONO do status:
##   turn_start  começo do turno (jogador: start_turn; inimigo: antes da ação)
##   on_act      depois de cada carta jogada pelo jogador / da ação do inimigo
##   turn_end    fim do turno (jogador: end_turn; inimigo: depois da ação)
##   on_correct  / on_wrong: quando o jogador responde uma pergunta (vale para os status
##               de TODOS, não só do jogador: o Orvalho num inimigo dói a cada acerto)
##   on_attack   depois de uma carta de dano do jogador / de um move de ataque do inimigo
##   on_hit_dealt / on_hit_taken: a cada golpe que o dono dá / leva
## Buffs que um inimigo dá a si mesmo entram DEPOIS do fim do turno dele, para valerem
## até a próxima ação (senão um "preparo" com Força zerada no fim do turno não serviria).
##
## Nas cartas e nos moves, o status entra como chave de "hit"/"miss"/move: "poison": 3.
## Sem namespace, vale o do pacote base ("poison" = "base:poison"); mods usam "mod:id".

const POISON := "base:poison"
const WEAK := "base:weak"
const VULNERABLE := "base:vulnerable"
const STRENGTH := "base:strength"

const KINDS := ["dot", "debuff", "buff"]
const MOMENTS := ["turn_start", "on_act", "turn_end", "on_correct", "on_wrong",
	"on_attack", "on_hit_dealt", "on_hit_taken"]
const CANCEL_KINDS := ["dot"]
const SPREAD_TO := ["one_other", "side_others", "all_others"]
const DECAY_MODES := ["one", "all", "half"]
const MODIFIERS := ["damage_dealt_mult", "damage_taken_mult", "damage_dealt_per_stack",
	"damage_dealt_pct_per_stack", "damage_taken_per_stack", "erosion_per_stack",
	"block_gain_mult", "energy_per_stack"]
## Campos que um poder pode trocar em outro status, e o alvo especial do bloqueio.
const OVERRIDABLE := ["decay", "modifiers", "tick", "damage_per_stack", "blockable",
	"spread", "splash", "lifesteal", "heal_removes", "block_breaker", "grants", "grows", "tick_bonus"]
const MAX_REACTIONS := 10

## Contagem de fusões e cancelamentos desde o último reset (só para relatórios/testes):
## "fusion:<id>" e "cancel:<a>><b>" -> quantos stacks reagiram.
static var reactions := {}
const BLOCK := "block"


## "poison" -> "base:poison"; "mod:x" -> "mod:x". "" se não for um status.
static func resolve(key: String) -> String:
	if key.contains(":"):
		return key if not Registry.get_def("statuses", key).is_empty() else ""
	var id := "base:" + key
	return id if not Registry.get_def("statuses", id).is_empty() else ""


static func def(key: String) -> Dictionary:
	return Registry.get_def("statuses", resolve(key))


## Status que uma carta (hit/miss) ou um move aplica: {id: stacks}.
static func in_effect(effect: Dictionary) -> Dictionary:
	var result := {}
	for key in effect:
		var id := resolve(str(key))
		if id != "" and int(effect[key]) != 0:
			result[id] = int(effect[key])
	return result


## Buff: vai para quem usou a carta/move, não para o alvo.
static func for_caster(key: String) -> bool:
	return def(key).get("kind", "") == "buff" and not for_everyone(key)


## "applies_to": "everyone": vai para todos os vivos, inclusive quem usou.
static func for_everyone(key: String) -> bool:
	return def(key).get("applies_to", "") == "everyone"


## Soma stacks e, se ganhou, resolve fusões e cancelamentos do Wu Xing neste dono.
static func add(statuses: Dictionary, key: String, amount: int) -> void:
	_raw_add(statuses, key, amount)
	if amount > 0:
		react(statuses)


static func _raw_add(statuses: Dictionary, key: String, amount: int) -> void:
	var id := resolve(key)
	if amount == 0 or id == "":
		return
	statuses[id] = int(statuses.get(id, 0)) + amount
	if statuses[id] <= 0:
		statuses.erase(id)


## Geração funde (fusion.of), controle cancela. Repete até nada mudar.
static func react(statuses: Dictionary) -> void:
	for guard in MAX_REACTIONS:
		var changed := false
		for d in Registry.all("statuses"):
			var parts: Array = d.get("fusion", {}).get("of", [])
			if parts.size() == 2 and amount(statuses, parts[0]) > 0 and amount(statuses, parts[1]) > 0:
				var n := mini(amount(statuses, parts[0]), amount(statuses, parts[1]))
				_raw_add(statuses, parts[0], -n)
				_raw_add(statuses, parts[1], -n)
				_raw_add(statuses, d.id, n)
				reactions["fusion:" + d.id] = int(reactions.get("fusion:" + d.id, 0)) + n
				changed = true
		for a in statuses.keys():
			for b in statuses.keys():
				if a != b and amount(statuses, a) > 0 and amount(statuses, b) > 0 and cancels(a, b):
					var n := mini(amount(statuses, a), amount(statuses, b))
					_raw_add(statuses, a, -n)
					_raw_add(statuses, b, -n)
					var key := "cancel:%s>%s" % [a, b]
					reactions[key] = int(reactions.get(key, 0)) + n
					changed = true
		if not changed:
			return


## `a` controla `b` no Wu Xing (Água -> Fogo), e os dois são do mesmo "kind"?
static func cancels(a: String, b: String) -> bool:
	var da := def(a)
	var db := def(b)
	var ea: String = da.get("element", "")
	var eb: String = db.get("element", "")
	return ea != "" and eb != "" and Elements.OVERCOMES.get(ea, "") == eb \
		and da.get("kind") == db.get("kind") and da.get("kind") in CANCEL_KINDS


## O dono ganhou `gained` de bloqueio: os quebra-bloqueio (Estilhaço) anulam parte.
## Devolve {"block": o que sobra do ganho, "damage": dano causado, "id": quem quebrou}.
static func break_block(statuses: Dictionary, gained: int) -> Dictionary:
	var result := {"block": gained, "damage": 0, "id": ""}
	for id in statuses.keys():
		var d := effective(statuses, id)
		if not d.get("block_breaker", false) or result.block <= 0:
			continue
		var n := mini(amount(statuses, id), result.block)
		_raw_add(statuses, id, -n)
		result.block -= n
		result.damage += n * int(d.get("damage_per_stack", 1))
		result.id = id
	return result


## O dono curou `healed`: quem tem heal_removes perde esse tanto.
static func on_heal(statuses: Dictionary, healed: int) -> void:
	if healed <= 0:
		return
	for id in statuses.keys():
		if effective(statuses, id).get("heal_removes", false):
			_raw_add(statuses, id, -healed)


static func amount(statuses: Dictionary, key: String) -> int:
	return int(statuses.get(resolve(key), 0))


## Definição do status `key` como vale para este dono: a do JSON com as trocas dos
## poderes que ele tem (ver "overrides"). Dois poderes no mesmo campo: o último vence.
static func effective(statuses: Dictionary, key: String) -> Dictionary:
	var id := resolve(key)
	var d := def(id)
	for power in statuses:
		var change: Dictionary = def(power).get("overrides", {}).get(id, {})
		if not change.is_empty():
			d = d.merged(change, true)
	return d


## Fração do bloqueio que fica na virada do turno (poder com overrides.block.keep).
static func block_keep(statuses: Dictionary) -> float:
	var keep := 0.0
	for power in statuses:
		keep = maxf(keep, float(def(power).get("overrides", {}).get(BLOCK, {}).get("keep", 0.0)))
	return clampf(keep, 0.0, 1.0)


## Um momento do turno do dono: devolve cada tick [{id, damage, blockable, splash,
## lifesteal, spread}] (Battle aplica) e faz o decaimento de quem decai neste momento,
## depois de calcular o tick. As regras são lidas antes de qualquer decaimento.
## spread = {} ou {"status", "amount", "to"} (amount já calculado, antes do decaimento).
static func trigger(statuses: Dictionary, moment: String) -> Array:
	var ticks := []
	var rules := {}
	for id in statuses:
		rules[id] = effective(statuses, id)
	for id in rules:
		var d: Dictionary = rules[id]
		var stacks := amount(statuses, id)
		var grant: Dictionary = d.get("grants", {})
		if grant.get("when", "") == moment and stacks > 0:
			add(statuses, grant.get("status", ""), int(floor(stacks * float(grant.get("per_stack", 1.0)))))
		var grow: Dictionary = d.get("grows", {})
		if grow.get("when", "") == moment and stacks > 0:
			add(statuses, id, int(grow.get("amount", 1)))
			stacks = amount(statuses, id)
		if d.get("tick", "") == moment and stacks > 0:
			var bonus := 0                        # Soterrado e afins: + no tick deste status
			for other in rules:
				var tb: Dictionary = rules[other].get("tick_bonus", {})
				if tb.get("status", "") == id:
					bonus += amount(statuses, other) * int(tb.get("per_stack", 1))
			var spread := {}
			var rule: Dictionary = d.get("spread", {})
			if not rule.is_empty():
				var n := int(floor(stacks * float(rule.get("fraction", 0.5))))
				if n > 0:
					spread = {"status": resolve(rule.get("status", id)), "amount": n, "to": rule.get("to", "one_other")}
			ticks.append({"id": id, "damage": stacks * int(d.get("damage_per_stack", 1)) + bonus,
				"blockable": d.get("blockable", false), "splash": float(d.get("splash", 0.0)),
				"lifesteal": float(d.get("lifesteal", 0.0)), "spread": spread})
		for decay in decay_rules(d):
			if decay.get("when", "never") == moment:
				_decay(statuses, id, decay.get("mode", "one"))
	return ticks


## "decay" pode ser uma regra ou uma lista delas.
static func decay_rules(d: Dictionary) -> Array:
	var decay = d.get("decay", [])
	return decay if decay is Array else [decay]


static func _decay(statuses: Dictionary, id: String, mode: String) -> void:
	match mode:
		"all":
			statuses.erase(id)
		"half":
			_raw_add(statuses, id, -(amount(statuses, id) - amount(statuses, id) / 2))
		_:
			_raw_add(statuses, id, -1)


## Dano extra por golpe de quem tem estes status (Força).
static func damage_bonus(attacker: Dictionary) -> int:
	var bonus := 0
	for id in attacker:
		bonus += amount(attacker, id) * int(effective(attacker, id).get("modifiers", {}).get("damage_dealt_per_stack", 0))
	return bonus


## Bônus percentuais do dano que `attacker` causa em `defender`, cada status com o seu:
## [{id, pct}] (Precisão +1.0, Fraco -0.25, Fluxo 5 +0.25, Vulnerável +0.5). Os bônus SOMAM
## entre si e com os outros da luta (elemento, pergunta, skills); ver Battle.damage_calc.
static func damage_bonuses(attacker: Dictionary, defender: Dictionary) -> Array:
	var result := []
	for id in attacker:
		var mods: Dictionary = effective(attacker, id).get("modifiers", {})
		var pct := float(mods.get("damage_dealt_mult", 1.0)) - 1.0
		pct += amount(attacker, id) * float(mods.get("damage_dealt_pct_per_stack", 0.0))
		if pct != 0.0:
			result.append({"id": id, "pct": pct})
	for id in defender:
		var pct := float(effective(defender, id).get("modifiers", {}).get("damage_taken_mult", 1.0)) - 1.0
		if pct != 0.0:
			result.append({"id": id, "pct": pct})
	return result


## Multiplicador do dano que `attacker` causa em `defender`: 1 + a soma dos bônus.
static func damage_mult(attacker: Dictionary, defender: Dictionary) -> float:
	var mult := 1.0
	for b in damage_bonuses(attacker, defender):
		mult += b.pct
	return maxf(0.0, mult)


## Dano a mais no `nth` golpe (1 = primeiro) que o dono leva neste turno (Marcado, Erosão).
static func hit_taken_bonus(statuses: Dictionary, nth: int) -> int:
	var bonus := 0.0
	for id in statuses:
		var mods: Dictionary = effective(statuses, id).get("modifiers", {})
		bonus += amount(statuses, id) * float(mods.get("damage_taken_per_stack", 0.0))
		bonus += amount(statuses, id) * float(mods.get("erosion_per_stack", 0.0)) * nth
	return int(round(bonus))


## × no bloqueio que o dono ganha (Derretido).
static func block_gain_mult(statuses: Dictionary) -> float:
	var mult := 1.0
	for id in statuses:
		mult *= float(effective(statuses, id).get("modifiers", {}).get("block_gain_mult", 1.0))
	return mult


## Energia a mais/menos no começo do turno do jogador (Ímpeto).
static func energy_delta(statuses: Dictionary) -> int:
	var delta := 0.0
	for id in statuses:
		delta += amount(statuses, id) * float(effective(statuses, id).get("modifiers", {}).get("energy_per_stack", 0.0))
	return int(round(delta))


static func display(key: String) -> String:
	return Registry.display_name("statuses", resolve(key))


static func description(key: String) -> String:
	var id := resolve(key)
	return Registry.text("statuses", id, ".desc", def(id).get("description", ""))


static func color(key: String) -> Color:
	return Color.from_string(def(key).get("color", "#cccccc"), Color(0.8, 0.8, 0.8))


## "Veneno 3 · Fraco 1" com cores (bbcode), na ordem do JSON.
static func text(statuses: Dictionary) -> String:
	var parts := []
	for d in Registry.all("statuses"):
		if amount(statuses, d.id) > 0:
			parts.append("[color=#%s]%s %d[/color]" % [color(d.id).to_html(false), display(d.id), amount(statuses, d.id)])
	return " · ".join(parts)
