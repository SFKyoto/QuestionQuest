class_name QuestionBank
extends RefCounted

## Liga perguntas a elementos. Sem estado próprio: só consulta Registry e Settings.

## "theme", "subtheme", "custom" ou "" = (tópico inexistente)
static func topic_kind(topic_id: String) -> String:
	if Settings.custom_themes.has(topic_id):
		return "custom"
	if not Registry.get_def("themes", topic_id).is_empty():
		return "theme"
	if not Registry.get_def("subthemes", topic_id).is_empty():
		return "subtheme"
	return ""


static func topic_name(topic_id: String) -> String:
	match topic_kind(topic_id):
		"custom": return Settings.custom_themes[topic_id].name
		"theme": return Registry.display_name("themes", topic_id)
		"subtheme": return Registry.display_name("subthemes", topic_id)
	return "?"


static func subthemes_of(theme_id: String) -> Array:
	return Registry.all("subthemes").filter(func(s): return s.theme == theme_id)


static func matches(q: Dictionary, topic_id: String) -> bool:
	match topic_kind(topic_id):
		"theme":
			return topic_id in q._themes
		"subtheme":
			return topic_id in q.get("subthemes", [])
		"custom":
			for s in Settings.custom_themes[topic_id].subthemes:
				if s in q.get("subthemes", []):
					return true
	return false


static func pool_for_topic(topic_id: String) -> Array:
	return Registry.all("questions").filter(func(q): return matches(q, topic_id))


static func pool_for_element(element: String) -> Array:
	return pool_for_topic(Settings.allocation.get(element, ""))


# ---------------------------------------------------------------- dificuldade em 3 camadas
## Fórmula de raw/question-quest/progressao-e-dificuldade.md (seção 3). Tudo em TAXA DE
## ACERTO; o tier (★ a ★★★★★) só é derivado no fim.
##   1. padrão: acerto esperado pela "difficulty" do pacote (m_default)
##   2. global ancorada no padrão: m_g' = (c_g·m_default + n_g·m_g) / (c_g + n_g)
##      (sem backend ainda: n_g = 0, então m_g' = m_default)
##   3. pessoal com peso limitado: s = (1 − α)·n_p / (n_p + c);  m_f = (1 − s)·m_g' + s·m_p
## O global nunca pesa menos que α: com α = 0,35 e c = 6, o pessoal pesa 32,5% com 6
## respostas, 50% com 20 e no máximo 65%.

const DEFAULT_ACCURACY := {1: 0.85, 2: 0.70, 3: 0.55, 4: 0.40, 5: 0.25}   # m_default por "difficulty"
const GLOBAL_PRIOR := 5.0      # c_g: "respostas virtuais" do padrão
const GLOBAL_FLOOR := 0.35     # α: peso mínimo do global
const PERSONAL_SPEED := 6.0    # c: quão rápido o pessoal chega ao peso máximo
## Cortes do tier pelo acerto esperado, no meio entre os padrões vizinhos:
## m_f >= 0,775 -> ★ · >= 0,625 -> ★★ · >= 0,475 -> ★★★ · >= 0,325 -> ★★★★ · abaixo -> ★★★★★
const TIER_CUTS := [0.775, 0.625, 0.475, 0.325]
const MAX_TIER := 5


## Acerto esperado deste jogador nesta pergunta (m_f), de 0 a 1.
static func expected_accuracy(q: Dictionary) -> float:
	var m_default: float = DEFAULT_ACCURACY[clampi(int(q.get("difficulty", 1)), 1, MAX_TIER)]
	var n_g := 0.0                 # respostas globais: entra aqui quando houver backend
	var m_g := 0.0
	var m_global := (GLOBAL_PRIOR * m_default + n_g * m_g) / (GLOBAL_PRIOR + n_g)
	var n_p := float(QuestionStats.seen(q))
	var m_p := QuestionStats.accuracy(q) if n_p > 0 else 0.0
	var s := (1.0 - GLOBAL_FLOOR) * n_p / (n_p + PERSONAL_SPEED)
	return (1.0 - s) * m_global + s * m_p


## Tier efetivo (1 a 5): o que a carta pede e as estrelas do popup usam.
static func tier(q: Dictionary) -> int:
	var m := expected_accuracy(q)
	for i in TIER_CUTS.size():
		if m >= TIER_CUTS[i]:
			return i + 1
	return MAX_TIER


# ---------------------------------------------------------------- sorteio

## Sorteia a pergunta de uma carta. Ordem de preferência:
##   1. não saiu nesta run (asked: id -> ordem em que saiu, ver Game.asked_questions);
##      se todas já saíram, a metade que saiu há mais tempo;
##   2. o tier da carta; se não houver, um tier acima ou abaixo (os dois juntos), e assim
##      por diante. Fora do tier da carta a pergunta dá bônus ou penalidade (shift);
##   3. as que o jogador viu menos vezes no histórico de todas as runs (QuestionStats).
static func pick(element: String, wanted_tier: int, asked: Dictionary = {}) -> Dictionary:
	var pool := pool_for_element(element)
	if pool.is_empty():
		pool = Registry.all("questions")        # tópico vazio: não trava a luta
	if pool.is_empty():
		return {}
	pool = _not_recent(pool, asked)
	pool = _closest_tier(pool, clampi(wanted_tier, 1, MAX_TIER))
	return _least_seen(pool).pick_random()


static func _closest_tier(pool: Array, wanted: int) -> Array:
	var by_tier := {}
	for q in pool:
		var t := tier(q)
		if not by_tier.has(t):
			by_tier[t] = []
		by_tier[t].append(q)
	for distance in MAX_TIER:
		var near := []
		for t in [wanted - distance, wanted + distance] if distance > 0 else [wanted]:
			near.append_array(by_tier.get(t, []))
		if not near.is_empty():
			return near
	return pool


## Tier que a carta pede: raridade + 1 + bônus do pacto (comum ★ … épica ★★★★, lendária e exótica ★★★★★).
static func card_tier(card: Dictionary, tier_bonus := 0) -> int:
	return clampi(int(card.get("tier", 0)) + 1 + tier_bonus, 1, MAX_TIER)


## Quantos tiers a pergunta está acima (+) ou abaixo (−) do tier da carta. O poder da
## carta vem da carta; a pergunta só muda o dano quando foge do tier dela.
static func shift(card: Dictionary, q: Dictionary, tier_bonus := 0) -> int:
	return 0 if q.is_empty() else tier(q) - card_tier(card, tier_bonus)


static func _not_recent(pool: Array, asked: Dictionary) -> Array:
	var fresh := pool.filter(func(q): return not asked.has(q.id))
	if not fresh.is_empty():
		return fresh
	var by_age := pool.duplicate()
	by_age.sort_custom(func(a, b): return asked[a.id] < asked[b.id])
	return by_age.slice(0, ceili(by_age.size() / 2.0))


static func _least_seen(pool: Array) -> Array:
	var fewest := -1
	for q in pool:
		var n := QuestionStats.seen(q)
		if fewest == -1 or n < fewest:
			fewest = n
	return pool.filter(func(q): return QuestionStats.seen(q) == fewest)
