class_name Item
extends RefCounted
## Uma INSTÂNCIA de item. Várias tochas compartilham o mesmo `def` (do JSON),
## mas cada uma tem a própria raridade, afixos, cartas, skills sorteadas,
## gemas e posição na mochila.
##
##   def       -> o que o item É (molde, compartilhado, nunca alterar)
##   o resto   -> o que ESTA cópia sorteou/recebeu

var def: Dictionary
var rarity: Dictionary = {}
var affixes: Array = []        # defs de afixo (máx. 1 prefixo + 1 sufixo)
var cards: Array = []          # ids: fixas do item + slots aleatórios + afixos
var extra_skills: Array = []   # refs de skills sorteadas
var sockets := 0
var gems: Array = []           # Items do tipo gema encaixados
var pos := Vector2i.ZERO          # casa na mochila (grade)
var floor_pos := Vector2.ZERO     # posição livre no chão, em casas (FloorArea)
var home_pos := Vector2(-1, -1)   # oferta (loja/escolha): o lugar dela; solta fora da mochila, volta
var home_orientation := {}        # oferta: o giro com que ela foi posta no lugar (volta sempre nele)
var shape: Array = []          # Vector2i relativos a (0, 0)
var turns := 0                 # giros de 90° (horário) desde o formato do JSON; gira a imagem junto
var count := 1                 # quantidade na pilha (moedas); itens comuns são sempre 1
var budget_left := 0           # pontos do orçamento que sobraram no sorteio (ItemFactory)


func _init(definition: Dictionary) -> void:
	def = definition
	for c in definition.shape:
		shape.append(Vector2i(int(c[0]), int(c[1])))
	cards = definition.get("cards", []).duplicate()
	sockets = int(definition.get("sockets", 0))


func is_gem() -> bool:
	return def.get("kind", "item") == "gem"


## Relíquia: item fixo (sem cartas nem sorteios) com efeitos únicos; vem de miniboss,
## chefe e loja, nunca do loot comum. Ocupa casas na mochila como os outros.
func is_relic() -> bool:
	return def.get("kind", "item") == "relic"


func is_gold() -> bool:
	return def.get("kind", "item") == "gold"


func is_locked() -> bool:
	return bool(def.get("locked", false))


## Por que o item está DESATIVADO nesta mochila: chaves de tradução dos motivos
## (vazio = ativo). Item desativado fica no grid, mas não dá atributo, skill, carta
## nem conta como vizinho (Backpack.active_items).
## Motivo novo (requisito não cumprido, por exemplo) = uma regra aqui + uma chave
## "ui.item.reason.*" no ui.csv. Desativar só PARTE do item ainda não existe: seria
## filtrar dentro de stats()/skills()/cards em vez de tirar o item inteiro.
func disabled_reasons(_bag: Backpack) -> Array:
	var reasons := []
	if is_gem():
		reasons.append("ui.item.reason.loose_gem")   # encaixada, a gema está em item.gems, fora do grid
	return reasons


## Elementos das cartas do item, sem repetir (o que ele "é" para o Wu Xing entre vizinhos).
func elements() -> Array:
	var result := []
	for card_id in cards:
		for element in Elements.of_card(Registry.get_def("cards", card_id)):
			if element != "" and not element in result:
				result.append(element)
	return result


func is_active(bag: Backpack) -> bool:
	return disabled_reasons(bag).is_empty()


## Quantos cabem numa pilha ("stack" no JSON; padrão 1 = não empilha).
func max_stack() -> int:
	return int(def.get("stack", 1))


## Dá para juntar `other` nesta pilha? (mesmo item, empilhável e com espaço)
func can_stack_with(other: Item) -> bool:
	return other != self and other.def.id == def.id and max_stack() > 1 and count < max_stack()


func display_name() -> String:
	var text := Registry.display_name("items", def.id)
	for slot in ["prefix", "suffix"]:
		for a in affixes:
			if a.slot == slot:
				text += " " + Registry.display_name("affixes", a.id)
	return text


func color() -> Color:
	return Color.from_string(def.get("color", "#888888"), Color.GRAY)


func rarity_tier() -> int:
	return int(rarity.get("tier", 0))


func rarity_color() -> Color:
	return Color.from_string(rarity.get("color", "#ffffff"), Color.WHITE)


func free_sockets() -> int:
	return sockets - gems.size()


# ---------------------------------------------------------------- grid

func cells() -> Array:
	return shape.map(func(c): return pos + c)


func rotate() -> void:
	var rotated := []
	var lowest := Vector2i(999, 999)
	for c in shape:
		var r := Vector2i(-c.y, c.x)    # 90° horário
		rotated.append(r)
		lowest = lowest.min(r)
	shape = rotated.map(func(c): return c - lowest)
	turns = (turns + 1) % 4


## Formato e giro juntos, para guardar e desfazer (pegar e soltar na mochila).
func orientation() -> Dictionary:
	return {"shape": shape.duplicate(), "turns": turns}


func set_orientation(o: Dictionary) -> void:
	if o.is_empty():
		return
	shape = o.shape.duplicate()
	turns = o.turns


## Esta cópia em dados simples, para salvar a run (RunSave). O molde vai só pelo id.
func to_save() -> Dictionary:
	return {
		"id": def.id, "rarity": rarity.get("id", ""), "affixes": affixes.map(func(a): return a.id),
		"cards": cards.duplicate(), "extra_skills": extra_skills.duplicate(true), "sockets": sockets,
		"gems": gems.map(func(g): return g.to_save()), "pos": pos, "floor_pos": floor_pos,
		"home_pos": home_pos, "home_orientation": home_orientation.duplicate(true), "shape": shape.duplicate(), "turns": turns, "count": count,
		"budget_left": budget_left,
	}


## Item salvo de volta. null se o molde não existe mais (mod removido, por exemplo).
## Afixo ou gema que sumiram são deixados de fora; formato salvo que não bate com o do
## JSON (o item mudou de formato) volta ao do JSON, sem giro.
static func from_save(data: Dictionary) -> Item:
	var definition := Registry.get_def("items", str(data.get("id", "")))
	if definition.is_empty():
		return null
	var item := Item.new(definition)
	var r := Registry.get_def("rarities", str(data.get("rarity", "")))
	item.rarity = r if not r.is_empty() else Registry.rarity_of(definition)
	for id in data.get("affixes", []):
		var affix := Registry.get_def("affixes", id)
		if not affix.is_empty():
			item.affixes.append(affix)
	item.cards = data.get("cards", item.cards).filter(func(c): return not Registry.get_def("cards", c).is_empty())
	item.extra_skills = data.get("extra_skills", [])
	item.sockets = int(data.get("sockets", item.sockets))
	for g in data.get("gems", []):
		var gem := Item.from_save(g)
		if gem:
			item.gems.append(gem)
	item.pos = data.get("pos", Vector2i.ZERO)
	item.floor_pos = data.get("floor_pos", Vector2.ZERO)
	item.home_pos = data.get("home_pos", Vector2(-1, -1))
	var home_o: Dictionary = data.get("home_orientation", {})
	if home_o.get("shape", []).size() == item.shape.size():
		item.home_orientation = home_o
	var saved_shape: Array = data.get("shape", [])
	if saved_shape.size() == item.shape.size():
		item.shape = saved_shape.duplicate()
		item.turns = int(data.get("turns", 0))
	item.count = int(data.get("count", 1))
	item.budget_left = int(data.get("budget_left", 0))
	return item


## Imagem do item (campo "image" do JSON, relativo à pasta do pack), ou null.
func texture() -> Texture2D:
	return Registry.texture_of(def)


## Tamanho, em casas, do formato ORIGINAL (o do JSON): é o tamanho da imagem.
func base_size() -> Vector2i:
	var size := Vector2i.ZERO
	for c in def.shape:
		size = size.max(Vector2i(int(c[0]) + 1, int(c[1]) + 1))
	return size


# ---------------------------------------------------------------- skills e atributos

## Todas as skills ativas: do item, dos afixos, as sorteadas e as das gemas.
func skills() -> Array:
	var refs := []
	refs.append_array(def.get("skills", []))
	for a in affixes:
		refs.append_array(a.get("skills", []))
	refs.append_array(extra_skills)
	var result := []
	for ref in refs:
		var skill := Skills.resolve(ref)
		if not skill.is_empty():
			result.append(skill)
	for g in gems:
		result.append_array(g.skills())
	return result


## Soma de atributos: "stats" do item, da raridade, dos afixos e das gemas
## + skills passivas add_stat (inclusive as das gemas, via skills()).
func stats() -> Dictionary:
	var total := {}
	_add_stats(total, def.get("stats", {}))
	if not is_relic() and not rarity.get("fixed", false):   # relíquia/Exótico: só o que está escrito
		_add_stats(total, rarity.get("stats", {}))
	for a in affixes:
		_add_stats(total, a.get("stats", {}))
	for g in gems:
		_add_stats(total, g.def.get("stats", {}))
	for skill in skills():
		if skill.trigger == "passive" and skill.effect == "add_stat":
			total[skill.stat] = total.get(skill.stat, 0.0) + float(skill.get("value", 0))
	return total


static func _add_stats(total: Dictionary, add: Dictionary) -> void:
	for k in add:
		total[k] = total.get(k, 0.0) + float(add[k])


# ---------------------------------------------------------------- texto

## Dados da tooltip flutuante (ui/backpack/item_tooltip.gd desenha):
##   {title, color, subtitle, lines: [bbcode], keywords: [{title, color, text}]}
## As linhas principais são curtas: cartas como "Nome (Elemento)" e skills só pelo nome.
## As explicações ficam em `keywords`, que a tooltip mostra AO LADO (como as
## palavras-chave do Magic Arena).
## Com `bag` (e o item ativo nela), os valores são os REAIS naquela posição: poder ganho
## dos vizinhos em cada carta e quantos vizinhos cada skill de adjacência alcança.
func tooltip(bag: Backpack = null) -> Dictionary:
	var data := {"title": display_name(), "color": rarity_color(), "lines": [], "keywords": []}
	if is_gold():
		data.subtitle = "×%d" % count
		return data
	data.subtitle = tr("ui.item.gem") if is_gem() else Registry.display_name("rarities", rarity.get("id", ""))
	if is_relic():
		data.subtitle = tr("ui.item.relic") % data.subtitle
	if is_locked():
		data.lines.append("[color=#e57373]%s[/color]" % tr("ui.item.locked_desc"))
	var placed := bag != null and self in bag.items
	var active := placed and is_active(bag)
	if placed:
		for reason in disabled_reasons(bag):
			data.lines.append(_highlight(tr("ui.item.disabled") % tr(reason), false))

	# cartas: iguais (mesmo id e poder) viram uma linha "×2"
	var base_power: float = stats().get("power", 0.0)
	var groups := []
	var card_list: Array
	if active:
		card_list = Deck.build(bag).filter(func(c): return c.source == self)
	else:
		card_list = cards.map(func(id): return {"id": id, "power": base_power})
	for card in card_list:
		var found := groups.filter(func(g): return g.id == card.id and g.power == card.power)
		if found.is_empty():
			groups.append({"id": card.id, "power": card.power, "n": 1, "wuxing": card.get("wuxing", [])})
		else:
			found[0].n += 1
	if not groups.is_empty():
		data.lines.append(tr("ui.item.cards"))
	var givers := _power_givers(bag) if active else []
	for g in groups:
		var c := Registry.get_def("cards", g.id)
		var card_name := Registry.display_name("cards", g.id)
		var color := Elements.color(c.element).to_html(false)
		var line := "  • [color=#%s]%s[/color]" % [color, card_name]   # a cor e o quadro da carta já dizem o elemento
		if g.n > 1:
			line += " ×%d" % g.n
		var bonus := int(g.power - base_power)            # skills de vizinhos + Wu Xing
		if bonus != 0:
			line += " " + _signed(bonus)
		data.lines.append(line)
		var text := "%s · %s\n%s" % [" + ".join(Elements.of_card(c).map(func(e): return Elements.display(e))), tr("ui.card.cost") % c.cost,
			Deck.effect_text(c, g.power)]
		var wuxing_total := 0
		for w in g.wuxing:
			wuxing_total += w.delta
		var from_skills := bonus - wuxing_total
		if from_skills > 0:
			var note := tr("ui.item.from_neighbors") % from_skills
			if not givers.is_empty():
				note += ": " + ", ".join(givers)
			text += "\n" + _highlight(note, true)
		for w in g.wuxing:
			var key := "ui.item.wuxing_feeds" if w.delta > 0 else "ui.item.wuxing_overcomes"
			var card_elements := " + ".join(Elements.of_card(c).map(func(e): return Elements.display(e)))
			text += "\n" + _signed(w.delta, tr(key) % [w.delta, w.item.display_name(), card_elements])
		_add_keyword(data, card_name, Elements.color(c.element), text)
		for key in Deck.keywords(c):
			if Status.resolve(key) != "":
				_add_keyword(data, Status.display(key), Status.color(key), Status.description(key))
				continue
			var title := TranslationServer.translate("ui.card." + key)
			if key == "splash":
				title = TranslationServer.translate("ui.card.splash_name")
			elif key == "hits":
				title = TranslationServer.translate("ui.card.hits_name")
			_add_keyword(data, title, Color(0.8, 0.8, 0.9), tr("keyword.%s.desc" % key))

	var st := stats()
	for k in st:
		var v := int(st[k])
		data.lines.append("  %s %s%d" % [tr("stat." + k), "+" if v >= 0 else "", v])
	for skill in skills():
		var skill_name := Registry.display_name("skills", skill.id)
		var line := "  ◆ " + skill_name
		if active and _uses_neighbors(skill):
			if skill.get("per", "") == "adjacent_gold":
				var coins := 0
				for other in bag.neighbors(self):
					if other.is_gold():
						coins += other.count
				line += " " + _highlight("[%s]" % (tr("ui.item.reaches_coins") % coins), Skills.times(skill, self, bag) > 0)
			else:
				var n := _neighbors_reached(skill, bag)
				line += " " + _highlight("[%s]" % (tr("ui.item.reaches") % n), n > 0)
		data.lines.append(line)
		_add_keyword(data, skill_name, Color(0.85, 0.85, 0.95), Skills.describe_text(skill))
	if sockets > 0:
		var names := gems.map(func(g): return g.display_name())
		data.lines.append(tr("ui.item.sockets") % [gems.size(), sockets]
			+ (": " + ", ".join(names) if not names.is_empty() else ""))
	return data


## Uma explicação por palavra-chave (cartas ou skills iguais aparecem uma vez só).
static func _add_keyword(data: Dictionary, title: String, color: Color, text: String) -> void:
	for k in data.keywords:
		if k.title == title and k.text == text:
			return
	data.keywords.append({"title": title, "color": color, "text": text})


## Alguma skill deste item depende dos vizinhos? (o grid desenha um ícone)
func uses_neighbors() -> bool:
	return skills().any(_uses_neighbors)


## A skill depende dos vizinhos? ("power_adjacent", "per": "adjacent" ou "per": "adjacent_gold")
static func _uses_neighbors(skill: Dictionary) -> bool:
	return skill.get("effect") == "power_adjacent" or skill.get("per", "") in ["adjacent", "adjacent_gold"]


## Quantos vizinhos a skill alcança agora.
func _neighbors_reached(skill: Dictionary, bag: Backpack) -> int:
	if skill.get("effect") == "power_adjacent":   # vizinhos que têm cartas para receber o poder
		return bag.neighbors(self).filter(func(o): return not o.cards.is_empty()).size()
	return Skills.times(skill, self, bag)


## Nomes dos vizinhos que dão poder às cartas deste item.
func _power_givers(bag: Backpack) -> Array:
	var names := []
	for other in bag.neighbors(self):
		if other.skills().any(func(s): return s.get("effect") == "power_adjacent"):
			names.append(other.display_name())
	return names


## Bônus com sinal: verde se ajuda, vermelho se atrapalha. Sem `text`, mostra "+N" / "-N".
static func _signed(value: int, text := "") -> String:
	if text == "":
		text = "%+d" % value
	return "[color=#%s]%s[/color]" % ["7ddc7d" if value > 0 else "e57373", text]


static func _highlight(text: String, good: bool) -> String:
	return "[color=#%s]%s[/color]" % ["7ddc7d" if good else "8a8a8a", text]
