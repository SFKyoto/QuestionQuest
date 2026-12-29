class_name Pact
extends RefCounted
## Pacto de Punição (New Game+ estilo caveiras de Hades): condições opcionais
## escolhidas antes de começar a run. Cada rank ativo soma caveiras (heat).

const CONDITIONS := [
	{"id": "hard_labor", "cost": 1, "max_rank": 3},
	{"id": "calisthenics", "cost": 1, "max_rank": 3},
	{"id": "lasting_consequences", "cost": 1, "max_rank": 3},
	{"id": "convenience_fee", "cost": 1, "max_rank": 2},
	{"id": "hard_exam", "cost": 2, "max_rank": 2},
	{"id": "exam_timer", "cost": 2, "max_rank": 2},
	{"id": "strict_grading", "cost": 2, "max_rank": 2},
	{"id": "less_choice", "cost": 2, "max_rank": 1},
]

const HARD_LABOR_STEP := 0.15
const CALISTHENICS_STEP := 0.15
const HEAL_PENALTY_STEP := 0.25
const MIN_HEAL_MULT := 0.25
const SHOP_PRICE_STEP := 0.35
const TIMER_LIMITS := [0.0, 20.0, 12.0]
const STRICT_GRADING_STEP := 3


static func def_of(id: String) -> Dictionary:
	for c in CONDITIONS:
		if c.id == id:
			return c
	return {}


## Normaliza o dicionário de pacto: só IDs conhecidos e ranks entre 1 e max_rank.
static func clean(pact: Dictionary) -> Dictionary:
	var out := {}
	for c in CONDITIONS:
		var r := clampi(int(pact.get(c.id, 0)), 0, int(c.max_rank))
		if r > 0:
			out[c.id] = r
	return out


static func rank(pact: Dictionary, id: String) -> int:
	var d := def_of(id)
	if d.is_empty():
		return 0
	return clampi(int(pact.get(id, 0)), 0, int(d.max_rank))


static func total_heat(pact: Dictionary) -> int:
	var total := 0
	for c in CONDITIONS:
		total += rank(pact, c.id) * int(c.cost)
	return total


static func max_heat() -> int:
	var total := 0
	for c in CONDITIONS:
		total += int(c.max_rank) * int(c.cost)
	return total


static func enemy_damage_mult(pact: Dictionary) -> float:
	return 1.0 + HARD_LABOR_STEP * rank(pact, "hard_labor")


static func enemy_hp_mult(pact: Dictionary) -> float:
	return 1.0 + CALISTHENICS_STEP * rank(pact, "calisthenics")


static func heal_mult(pact: Dictionary) -> float:
	return maxf(MIN_HEAL_MULT, 1.0 - HEAL_PENALTY_STEP * rank(pact, "lasting_consequences"))


static func shop_price_mult(pact: Dictionary) -> float:
	return 1.0 + SHOP_PRICE_STEP * rank(pact, "convenience_fee")


static func question_tier_bonus(pact: Dictionary) -> int:
	return rank(pact, "hard_exam")


static func question_time_limit(pact: Dictionary) -> float:
	var r := rank(pact, "exam_timer")
	return float(TIMER_LIMITS[mini(r, TIMER_LIMITS.size() - 1)])


static func wrong_answer_damage(pact: Dictionary) -> int:
	return STRICT_GRADING_STEP * rank(pact, "strict_grading")


static func reward_option_penalty(pact: Dictionary) -> int:
	return rank(pact, "less_choice")


static func display_name(id: String) -> String:
	return TranslationServer.translate("ui.pact." + id)


static func describe(id: String, current_rank: int) -> String:
	var r := maxi(current_rank, 0)
	match id:
		"hard_labor":
			var shown := r if r > 0 else 1
			return TranslationServer.translate("ui.pact.hard_labor_desc") % roundi(HARD_LABOR_STEP * shown * 100.0)
		"calisthenics":
			var shown := r if r > 0 else 1
			return TranslationServer.translate("ui.pact.calisthenics_desc") % roundi(CALISTHENICS_STEP * shown * 100.0)
		"lasting_consequences":
			var shown := r if r > 0 else 1
			var pct := roundi(minf(1.0 - MIN_HEAL_MULT, HEAL_PENALTY_STEP * shown) * 100.0)
			return TranslationServer.translate("ui.pact.lasting_consequences_desc") % pct
		"convenience_fee":
			var shown := r if r > 0 else 1
			return TranslationServer.translate("ui.pact.convenience_fee_desc") % roundi(SHOP_PRICE_STEP * shown * 100.0)
		"hard_exam":
			var shown := r if r > 0 else 1
			return TranslationServer.translate("ui.pact.hard_exam_desc") % shown
		"exam_timer":
			var secs := int(TIMER_LIMITS[clampi(r if r > 0 else 1, 1, TIMER_LIMITS.size() - 1)])
			return TranslationServer.translate("ui.pact.exam_timer_desc") % secs
		"strict_grading":
			var shown := r if r > 0 else 1
			return TranslationServer.translate("ui.pact.strict_grading_desc") % (STRICT_GRADING_STEP * shown)
		"less_choice":
			return TranslationServer.translate("ui.pact.less_choice_desc")
	return ""
