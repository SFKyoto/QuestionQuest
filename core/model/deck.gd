class_name Deck
extends RefCounted
## Monta o deck a partir da mochila. Na batalha, cada carta é um dicionário-instância:
##   {id, element, power, tier, skills, source}
## "source" é o Item que gerou a carta (usado por scope "self", adjacência, etc).
## "wuxing" = [{item, delta}]: o que cada vizinho somou ou tirou pelo Wu Xing (tooltip).

## Wu Xing entre itens vizinhos na mochila: cada carta ganha poder por vizinho que tem
## carta do elemento que GERA o dela (Madeira alimenta Fogo) e perde por vizinho do
## elemento que a CONTROLA (Água apaga Fogo). Cada vizinho conta uma vez por regra.
const WUXING_GENERATE := 1
const WUXING_CONTROL := -1


static func make_card(card_id: String, source: Item) -> Dictionary:
	var definition := Registry.get_def("cards", card_id)
	if definition.is_empty():
		return {}
	return {
		"id": card_id,
		"element": definition.element,
		"element2": definition.get("element2", ""),        # multielemental (ver Elements.of_card)
		"cost": definition.cost,
		"target": definition.target,
		"hit": definition.hit,
		"miss": definition.miss,
		"power": source.stats().get("power", 0.0),   # bônus somado ao dano do acerto
		"tier": Registry.tier_of(definition),   # raridade da CARTA (não do item) -> pergunta
		"skills": definition.get("skills", []),
		"source": source,
		"wuxing": [],
	}

## Valores com acerto/erro, na ordem em que aparecem no texto da carta. Os status
## (Status.in_effect) entram entre os dois grupos.
const EFFECT_ORDER := ["damage", "block", "heal"]
const EFFECT_ORDER_AFTER := ["draw", "energy"]
## Marcas da carta que a tooltip explica como palavra-chave.
const FLAG_KEYWORDS := ["all_enemies", "pierce", "splash", "hits"]


## "Dano 9×2/2 · Veneno 3/1 · Área · Perfura" (acerto/erro). power_bonus soma ao dano do acerto.
## shown_damage >= 0 troca o dano do acerto pela conta da luta (prévia, Battle.damage_calc);
## damage_color pinta esse número (BBCode: só para RichTextLabel).
## Nas multielementais, shown_damage2 / damage2_color fazem o mesmo para o segundo elemento.
static func effect_text(card: Dictionary, power_bonus: float = 0.0, shown_damage := -1,
		damage_color := "", shown_damage2 := -1, damage2_color := "") -> String:
	var parts := []
	var hit_status := Status.in_effect(card.hit)
	var miss_status := Status.in_effect(card.miss)
	var status_ids := hit_status.keys()
	for id in miss_status:
		if not id in status_ids:
			status_ids.append(id)
	for key in EFFECT_ORDER + status_ids + EFFECT_ORDER_AFTER:
		if key in status_ids:
			parts.append("%s %d/%d" % [Status.display(key), int(hit_status.get(key, 0)), int(miss_status.get(key, 0))])
			continue
		var on_hit := int(card.hit.get(key, 0))
		if key == "damage" and card.hit.has("damage"):
			on_hit += int(power_bonus)
		var on_miss := int(card.miss.get(key, 0))
		if key == "damage" and Elements.of_card(card).size() > 1:   # "Dano Metal 3/1 + Fogo 3/1"
			var second: String = card.element2
			var dmg := TranslationServer.translate("ui.card.damage")
			var hit1_txt := str(shown_damage if shown_damage >= 0 else on_hit)
			if shown_damage >= 0 and damage_color != "":
				hit1_txt = "[color=%s]%s[/color]" % [damage_color, hit1_txt]
			var raw2 := int(card.hit.get("damage2", 0))
			var hit2_txt := str(shown_damage2 if shown_damage2 >= 0 else raw2)
			if shown_damage2 >= 0 and damage2_color != "":
				hit2_txt = "[color=%s]%s[/color]" % [damage2_color, hit2_txt]
			var first_txt := "%s %s/%d" % [Elements.display(card.element), hit1_txt, on_miss]
			var second_txt := "%s %s/%d" % [Elements.display(second), hit2_txt, int(card.miss.get("damage2", 0))]
			parts.append("%s %s + %s%s" % [dmg, first_txt, second_txt, _hits_suffix(card)])
			continue
		if on_hit <= 0 and on_miss <= 0:
			continue
		var label := TranslationServer.translate("ui.card." + key)
		var hit_txt := str(on_hit)
		if key == "damage" and shown_damage >= 0:
			hit_txt = str(shown_damage)
			if damage_color != "":
				hit_txt = "[color=%s]%s[/color]" % [damage_color, hit_txt]
		if key == "damage" and int(card.hit.get("hits", 1)) > 1:
			parts.append("%s %s×%d/%d" % [label, hit_txt, int(card.hit.hits), on_miss])
		else:
			parts.append("%s %s/%d" % [label, hit_txt, on_miss])
	# marcas: valem se aparecerem no acerto (o erro costuma repetir)
	if card.hit.get("all_enemies", false):
		parts.append(TranslationServer.translate("ui.card.all_enemies"))
	if card.hit.get("pierce", false):
		parts.append(TranslationServer.translate("ui.card.pierce"))
	if card.hit.has("splash"):
		parts.append(TranslationServer.translate("ui.card.splash") % int(round(float(card.hit.splash) * 100)))
	# dois gumes: status em quem joga ("self")
	var hit_self := Status.in_effect(card.hit.get("self", {}))
	var miss_self := Status.in_effect(card.miss.get("self", {}))
	var self_ids := hit_self.keys()
	for id in miss_self:
		if not id in self_ids:
			self_ids.append(id)
	for id in self_ids:
		parts.append(TranslationServer.translate("ui.card.self") % ("%s %d/%d" % [
			Status.display(id), int(hit_self.get(id, 0)), int(miss_self.get(id, 0))]))
	return " · ".join(parts)


## Palavras-chave da carta que precisam de explicação: status e marcas ("all_enemies"...).
static func keywords(card: Dictionary) -> Array:
	var result := []
	for part in [card.hit, card.miss, card.hit.get("self", {}), card.miss.get("self", {})]:
		for key in part:
			var id := Status.resolve(key)
			if id != "" and not id in result:
				result.append(id)
			elif key in FLAG_KEYWORDS and not key in result:
				result.append(key)
	return result

## "×2" quando a carta bate mais de uma vez.
static func _hits_suffix(card: Dictionary) -> String:
	var hits := int(card.hit.get("hits", 1))
	return " ×%d" % hits if hits > 1 else ""


## Deck = cartas dos itens posicionados + efeitos de build_deck.
static func build(bag: Backpack) -> Array:
	var deck := []
	for item in bag.active_items():
		for card_id in item.cards:
			var card := make_card(card_id, item)
			if not card.is_empty():
				_apply_wuxing(card, bag)
				deck.append(card)
	var ctx := {"deck": deck}
	Skills.trigger("build_deck", ctx, bag)
	return ctx.deck


static func _apply_wuxing(card: Dictionary, bag: Backpack) -> void:
	for other in bag.neighbors(card.source):
		var delta := 0                                    # multielemental: soma o de cada elemento
		for element in Elements.of_card(card):
			delta += wuxing_delta(element, other.elements())
		if delta != 0:
			card.power += delta
			card.wuxing.append({"item": other, "delta": delta})


## Quanto um vizinho com estes elementos soma (ou tira) de uma carta deste elemento.
static func wuxing_delta(element: String, neighbor_elements: Array) -> int:
	var delta := 0
	if neighbor_elements.any(func(e): return Elements.GENERATES.get(e) == element):
		delta += WUXING_GENERATE
	if neighbor_elements.any(func(e): return Elements.OVERCOMES.get(e) == element):
		delta += WUXING_CONTROL
	return delta


## "Madeira×2, Fogo×3" na ordem dos elementos.
static func summary(deck: Array) -> String:
	var parts := []
	for element in Elements.ALL:
		var n := deck.filter(func(c): return element in Elements.of_card(c)).size()
		if n > 0:
			parts.append("%s×%d" % [Elements.display(element), n])
	return ", ".join(parts)
