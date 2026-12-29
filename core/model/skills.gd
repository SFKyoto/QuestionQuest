class_name Skills
extends RefCounted

## Skills: o "vocabulário" de comportamentos que itens, afixos, gemas e cartas usam.
## Uma skill = GATILHO (quando) + EFEITO (o quê) + condições + parâmetros.

## Momentos em que o jogo dispara skills.
const TRIGGERS := [
	"passive", "build_deck", "battle_start", "turn_start",
	"calc_damage", "answer_correct", "answer_wrong", "enemy_attack",
]

## Efeitos que o código sabe executar. Efeito novo = novo nome aqui + um case no apply.
const EFFECTS := [
	"add_stat", "add_damage", "mult_damage", "heal", "gain_block", "gain_energy",
	"reduce_damage", "keep_combo", "add_card", "power_self", "power_adjacent",
	"gain_status", "enemy_status",
]
## gain_status / enemy_status: "status": id, "value": stacks. Em você / em todos os
## inimigos vivos. Valem nos gatilhos battle_start e turn_start (a Battle aplica).

const STATS := ["power", "max_hp", "armor", "max_combo", "energy"]


## Junta a definição (skills.json) com os parâmetros da referência.
## ref: "base:heal"  ou  {"skill": "base:heal", "value": 3}
static func resolve(ref) -> Dictionary:
	var id: String = ref if ref is String else ref.get("skill", "")
	var def := Registry.get_def("skills", id)
	if def.is_empty():
		return {}
	var skill := def.duplicate()
	if ref is Dictionary:
		for k in ref:
			if k != "skill":
				skill[k] = ref[k]
	return skill

## "Nome: descrição" já traduzida, com os placeholders preenchidos.
static func describe(skill: Dictionary) -> String:
	return "%s: %s" % [Registry.display_name("skills", skill.id), describe_text(skill)]


## Só a explicação, já traduzida e com os placeholders preenchidos (sem o nome).
static func describe_text(skill: Dictionary) -> String:
	var params := {}
	for k in skill:
		var v = skill[k]
		if v is float and v == floorf(v):
			v = int(v)          # 3.0 -> 3 no texto
		params[k] = v
	if skill.has("value"):
		params["value_pct"] = int(round(float(skill.value) * 100))
	if skill.has("chance"):
		params["chance_pct"] = int(round(float(skill.chance) * 100))
	if skill.has("element"):
		params["element"] = Elements.display(skill.element)
	if skill.has("card"):
		params["card_name"] = Registry.display_name("cards", skill.card)
	if skill.has("status"):
		params["status_name"] = Status.display(str(skill.status))

	var text := Registry.text("skills", skill.id, ".desc", skill.get("desc", ""))
	return text.format(params)

# ---------------------------------------------------------------- execução
## ctx de cada gatilho:
##   build_deck      {deck}
##   battle_start    {heal}
##   calc_damage     {card, damage, pct, enemy, combo, adds, bonuses, preview}
##                   add_damage soma em damage; mult_damage soma em pct (bônus percentual)
##   answer_correct  {card, heal, combo}
##   answer_wrong    {card, damage_taken, keep_combo, combo}
## ("passive" não é disparado: é lido direto por Item.stats())

static func trigger(trigger_name: String, ctx: Dictionary, bag: Backpack) -> void:
	for item in bag.active_items():
		for skill in item.skills():
			if skill.trigger == trigger_name and _conditions_ok(skill, item, ctx):
				_apply(skill, item, ctx, bag)
	# skills da própria carta jogada (só valem para ela)
	if ctx.has("card"):
		for ref in ctx.card.get("skills", []):
			var skill := resolve(ref)
			if skill.get("trigger") == trigger_name and _conditions_ok(skill, ctx.card.source, ctx):
				_apply(skill, ctx.card.source, ctx, bag)


## Conta do dano (Battle.damage_calc): cada skill que somou ou multiplicou deixa o nome.
static func _note(ctx: Dictionary, key: String, skill: Dictionary, amount: float) -> void:
	if ctx.has(key):
		ctx[key].append({"name": Registry.display_name("skills", skill.id), "value": amount})


static func _conditions_ok(skill: Dictionary, item: Item, ctx: Dictionary) -> bool:
	if ctx.has("card"):
		if skill.get("scope", "any") == "self" and ctx.card.source != item:
			return false
		if skill.has("element") and not skill.element in Elements.of_card(ctx.card):
			return false
	if int(ctx.get("combo", 0)) < int(skill.get("min_combo", 0)):
		return false
	if skill.has("chance"):
		if ctx.get("preview", false):     # prévia na carta: sorte não entra no número
			return false
		if randf() >= float(skill.chance):
			return false
	return true


## Quantas vezes aplicar:
##   sem "per"            -> 1
##   "per": "adjacent"    -> nº de vizinhos; filtros opcionais: "per_element" (vizinho com
##                           carta desse elemento) e "per_kind" (vizinho desse kind: "gold" = moedas)
##   "per": "adjacent_gold" -> soma das moedas nos vizinhos "gold" ÷ "per_amount" (padrão 10)
##   "per": "gold"        -> moedas na mochila ÷ "per_amount" (padrão 10), arredondado para baixo
static func times(skill: Dictionary, item: Item, bag: Backpack) -> int:
	match skill.get("per", ""):
		"adjacent":
			var n := 0
			for other in bag.neighbors(item):
				if skill.has("per_element") and not _gives_element(other, skill.per_element):
					continue
				if skill.has("per_kind") and other.def.get("kind", "item") != skill.per_kind:
					continue
				n += 1
			return n
		"adjacent_gold":
			var coins := 0
			for other in bag.neighbors(item):
				if other.is_gold():
					coins += other.count
			return coins / maxi(1, int(skill.get("per_amount", 10)))
		"gold":
			return bag.total_count(ItemFactory.COINS) / maxi(1, int(skill.get("per_amount", 10)))
	return 1


static func _gives_element(item: Item, element: String) -> bool:
	for card_id in item.cards:
		if element in Elements.of_card(Registry.get_def("cards", card_id)):
			return true
	return false


static func _apply(skill: Dictionary, item: Item, ctx: Dictionary, bag: Backpack) -> void:
	var n := times(skill, item, bag)
	if n == 0:
		return
	var value := float(skill.get("value", 0))
	match skill.effect:
		"add_stat":
			pass   # tratado em Item.stats()
		"add_damage":
			ctx.damage += value * n
			_note(ctx, "adds", skill, value * n)
		"mult_damage":
			if ctx.has("pct"):              # calc_damage: bônus percentual, SOMA com os outros
				ctx.pct += value * n
				_note(ctx, "bonuses", skill, value * n)
			else:
				ctx.damage *= 1.0 + value * n
		"heal":
			ctx.heal = int(ctx.get("heal", 0)) + int(value * n)
		"gain_block":
			ctx.block = int(ctx.get("block", 0)) + int(value * n)
		"gain_energy":
			ctx.energy = int(ctx.get("energy", 0)) + int(value * n)
		"reduce_damage":
			ctx.damage = maxf(0.0, ctx.damage - value * n)
		"keep_combo":
			ctx.keep_combo = true
		"add_card":
			for i in n * int(skill.get("count", 1)):
				var card := Deck.make_card(skill.get("card", ""), item)
				if not card.is_empty():
					ctx.deck.append(card)
		"power_self":
			for card in ctx.deck:
				if card.source == item:
					card.power += value * n
		"gain_status", "enemy_status":
			var key: String = "status" if skill.effect == "gain_status" else "enemy_status"
			var bucket: Dictionary = ctx.get_or_add(key, {})
			var id := Status.resolve(str(skill.get("status", "")))
			if id != "":
				bucket[id] = int(bucket.get(id, 0)) + int(value * n)
		"power_adjacent":
			var near := bag.neighbors(item)
			for card in ctx.deck:
				if card.source in near and (not skill.has("target_element") or skill.target_element in Elements.of_card(card)):
					card.power += value
