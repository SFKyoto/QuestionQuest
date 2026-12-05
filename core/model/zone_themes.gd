class_name ZoneThemes
extends RefCounted
## Temas de zona (zone_themes.json): o que muda numa zona além do nível. Não confundir
## com os temas de PERGUNTAS (themes/subthemes.json).
##
## Tema (sem "subtheme"): um por zona, sorteado por "weight". O "Normal" é a zona de sempre.
##   elements   -> como os elementos da zona são escolhidos:
##                 {"mode": "pair"}  o par de sempre (padrão)
##                 {"mode": "all"}   os cinco
##                 {"mode": "main", "main": [elementos], "partner": {modo: peso}}
##                    um principal (sorteado da lista) e o parceiro: "generates" (o que o
##                    alimenta no Wu Xing; para Madeira, Água), "any" (outro qualquer) ou
##                    "none" (só o principal)
##   difficulty -> multiplica vida e dano dos inimigos (padrão 1)
##   reward     -> {"gold": mult, "tier_bonus": n}; sem ele, segue a dificuldade: ouro ×
##                 difficulty e +1 na raridade mínima do loot a partir de TIER_BONUS_AT
##   enemy_on_attack -> {status: n}: todo ataque inimigo aplica isso em você
##   tag_weights     -> {tag: mult}: o loot desta zona puxa essas tags (como o tema da run)
##   min_level  -> só a partir deste nível de zona
##
## Subtema ("subtheme": true): um recorte por cima do tema, opcional.
##   themes     -> com quais temas combina ([] = qualquer)
##   only_end   -> só em zonas que terminam assim ("boss", "miniboss"; [] = qualquer)
##   chance     -> chance de aplicar numa zona que pode recebê-lo
##   enemy_tags -> só inimigos com alguma dessas tags ("tags" em enemies.json). Sem
##                 "elements" próprio, os elementos da zona passam a ser os desses inimigos.
##   boss / miniboss -> inimigo fixo do fim da zona (aparece no mapa)
##   e também difficulty, reward, enemy_on_attack, tag_weights e elements, como no tema.
## Ex.: subtema Ben 10 (mod Blackout): só zonas de chefe, só inimigos do Ben 10, Vilgax fixo.

const TIER_BONUS_AT := 1.25


## Sorteia tema e subtema de uma zona do mapa global. Devolve os campos que entram no
## nó da zona: theme, subtheme, elements (só se o tema mudar o par), enemy_tags,
## boss_enemy / miniboss_enemy. {} se não houver temas (aí a zona fica como sempre).
static func roll(level: int, end: String) -> Dictionary:
	var themes := Registry.all("zone_themes").filter(func(t):
		return not t.get("subtheme", false) and level >= int(t.get("min_level", 1)))
	if themes.is_empty():
		return {}
	var theme := Rng.weighted_pick(themes, func(t): return float(t.get("weight", 10)))
	var result := {"theme": theme.id, "subtheme": ""}
	var elements := _elements(theme.get("elements", {}))
	var subs := Registry.all("zone_themes").filter(func(s):
		return s.get("subtheme", false) and level >= int(s.get("min_level", 1)) \
			and (s.get("themes", []).is_empty() or theme.id in s.themes) \
			and (s.get("only_end", []).is_empty() or end in s.only_end))
	subs.shuffle()
	for s in subs:
		if randf() >= float(s.get("chance", 0.25)):
			continue
		result.subtheme = s.id
		result.enemy_tags = s.get("enemy_tags", [])
		if s.has("elements"):
			elements = _elements(s.elements)
		elif not result.enemy_tags.is_empty():
			elements = _tagged_elements(result.enemy_tags)
		if end == "boss" and s.has("boss"):
			result.boss_enemy = s.boss
		if end == "miniboss" and s.has("miniboss"):
			result.miniboss_enemy = s.miniboss
		break
	if not elements.is_empty():
		result.elements = elements
	return result


## Elementos pela regra; [] = "pair" (o mapa global sorteia o par de sempre).
static func _elements(rule: Dictionary) -> Array:
	match rule.get("mode", "pair"):
		"all":
			return Elements.ALL.duplicate()
		"main":
			var options: Array = rule.get("main", Elements.ALL)
			var main: String = options.pick_random()
			var partner := _weighted_key(rule.get("partner", {"none": 1}))
			match partner:
				"generates":
					for e in Elements.ALL:
						if Elements.GENERATES[e] == main:
							return [main, e]
				"any":
					return [main, Elements.ALL.filter(func(e): return e != main).pick_random()]
			return [main]
	return []


## Elementos dos inimigos com alguma das tags (sem repetir, na ordem de Elements.ALL).
static func _tagged_elements(tags: Array) -> Array:
	var found := []
	for e in Registry.all("enemies"):
		if e.get("tags", []).any(func(t): return t in tags) and not e.element in found:
			found.append(e.element)
	return Elements.ALL.filter(func(e): return e in found)


static func _weighted_key(weights: Dictionary) -> String:
	var keys := weights.keys()
	if keys.is_empty():
		return "none"
	var picked := Rng.weighted_pick(keys.map(func(k): return {"k": k, "w": float(weights[k])}),
		func(o): return o.w)
	return picked.get("k", "none")


# ---------------------------------------------------------------- efeitos na zona

## Tema e subtema da zona (defs; {} se não houver).
static func parts(zone: Dictionary) -> Array:
	var result := []
	for key in ["theme", "subtheme"]:
		var d := Registry.get_def("zone_themes", str(zone.get(key, "")))
		if not d.is_empty():
			result.append(d)
	return result


static func difficulty(zone: Dictionary) -> float:
	var mult := 1.0
	for d in parts(zone):
		mult *= float(d.get("difficulty", 1.0))
	return mult


## {"gold": mult, "tier_bonus": n} da zona (tema × subtema).
static func reward(zone: Dictionary) -> Dictionary:
	var gold := 1.0
	var bonus := 0
	for d in parts(zone):
		var r: Dictionary = d.get("reward", {})
		var diff := float(d.get("difficulty", 1.0))
		gold *= float(r.get("gold", diff))
		bonus += int(r.get("tier_bonus", 1 if diff >= TIER_BONUS_AT else 0))
	return {"gold": gold, "tier_bonus": bonus}


static func on_attack(zone: Dictionary) -> Dictionary:
	var result := {}
	for d in parts(zone):
		var own: Dictionary = d.get("enemy_on_attack", {})
		for id in own:
			result[id] = int(result.get(id, 0)) + int(own[id])
	return result


static func tag_weights(zone: Dictionary) -> Dictionary:
	var result := {}
	for d in parts(zone):
		var own: Dictionary = d.get("tag_weights", {})
		for t in own:
			result[t] = float(result.get(t, 1.0)) * float(own[t])
	return result


## Símbolo da zona no mapa: o do subtema, senão o do tema ("image"). null = zona Normal.
static func icon(zone: Dictionary) -> Texture2D:
	var p := parts(zone)
	p.reverse()
	for d in p:
		var tex := Registry.texture_of(d)
		if tex != null:
			return tex
	return null


## Cor do contorno do símbolo (a do subtema, senão a do tema).
static func color(zone: Dictionary) -> Color:
	var p := parts(zone)
	p.reverse()
	for d in p:
		if d.has("color"):
			return Color.from_string(d.color, Color.WHITE)
	return Color("cfd3dc")


## "Veneno · Ben 10" (só o que não for a zona Normal).
static func display(zone: Dictionary) -> String:
	var names := []
	for d in parts(zone):
		if not d.get("plain", false):
			names.append(Registry.display_name("zone_themes", d.id))
	return " · ".join(names)
