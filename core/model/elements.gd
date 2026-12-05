class_name  Elements
extends RefCounted

const WOOD := "wood"
const FIRE := "fire"
const EARTH := "earth"
const METAL := "metal"
const WATER := "water"

const ALL := [WOOD, FIRE, EARTH, METAL, WATER]

const COLORS := {
	WOOD: Color("4db04f"), FIRE: Color("e0613b"), EARTH: Color("c7a145"),
	METAL: Color("b0bfc4"), WATER: Color("3b8ce0"),
}

const GENERATES := {WOOD: FIRE, FIRE: EARTH, EARTH: METAL, METAL: WATER, WATER: WOOD}
const OVERCOMES := {WOOD: EARTH, EARTH: WATER, WATER: FIRE, FIRE: METAL, METAL: WOOD}

## Elementos de uma carta (def do JSON ou carta do deck): [element] ou [element, element2].
## Carta multielemental: dano separado por elemento ("damage" e "damage2"), pergunta de
## qualquer um dos dois e conta como os dois no ciclo de geração e no Wu Xing dos itens.
static func of_card(card: Dictionary) -> Array:
	var result: Array = [card.get("element", "")]
	var second: String = card.get("element2", "")
	if second != "" and second != result[0]:
		result.append(second)
	return result

static func is_valid(element: String) -> bool:
	return element in ALL

static func display(element: String) -> String:
	return TranslationServer.translate("element." + element)

static func description(element: String) -> String:
	return TranslationServer.translate(element + ".desc")

static func color(element: String) -> Color:
	return COLORS.get(element, Color.WHITE)

static func damage_multiplier(attacker: String, defender: String) -> float:
	if OVERCOMES.get(attacker) == defender:
		return 2.0
	if OVERCOMES.get(defender) == attacker:
		return 0.5
	if GENERATES.get(attacker) == defender:
		return 0.75
	if GENERATES.get(defender) == attacker:
		return 1.25
	return 1.0
