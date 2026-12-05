extends Node

const BASE_PACK := "res://content/base/"
const MODS_DIR := "user://mods/"
const KINDS := ["themes", "subthemes", "questions", "rarities", "ranks", "statuses", "skills", "cards",
	"affixes", "items", "enemies", "encounters", "builds", "zone_themes"]

var content := {}                 # kind -> { id -> Dictionary }
var warnings: Array[String] = []
var packs: Array = []            # manifestos carregados (base + mods), em ordem
## Todos os mods da pasta, carregados ou não (menu de mods): manifesto + "path",
## "enabled", "off_by" ("" | "player" | "mod"), "_counts" {kind: n} e "_image".
var installed: Array = []
const SETTINGS_PATH := "user://settings.json"   # "disabled_mods" (o Registry carrega antes do Settings)
var _messages := {}              # locale -> { chave -> texto }  (traduções vindas de mods)
var _textures := {}              # caminho completo -> Texture2D (ou null, se não abriu)

func _ready() -> void:
	for kind in KINDS:
		content[kind] = {}
	_load_pack(BASE_PACK, _read_manifest(BASE_PACK, "base"))
	for mod in _find_mods():
		_load_pack(mod.path, mod.manifest)
	_apply_translations()
	_validate()
	for w in warnings:
		push_warning(w)

# ---------------------------------------------------------------- API Area

func get_def(kind: String, id: String) -> Dictionary:
	return content[kind].get(id, {})

func all(kind: String) -> Array:
	return content[kind].values()

func key(kind: String, id: String, suffix := "") -> String:
	return "%s.%s%s" % [kind, id, suffix]

func display_name(kind: String, id: String) -> String:
	return text(kind, id, "", get_def(kind, id).get("name", id))

## Ordem de busca: traduções de mods (o último mod carregado vence)
## -> traduções do projeto (CSVs importados no editor) -> fallback do JSON.
func text(kind: String, id: String, suffix: String, fallback: String) -> String:
	var k := key(kind, id, suffix)
	var from_mods := _mod_message(k)
	if from_mods != "":
		return from_mods
	var t := TranslationServer.translate(k)
	return t if t != k else fallback

func rarity_of(entry: Dictionary) -> Dictionary:
	var r := get_def("rarities", entry.get("rarity", ""))
	if not r.is_empty():
		return r
	var lowest := {}
	for candidate in all("rarities"):
		if lowest.is_empty() or candidate.tier < lowest.tier:
			lowest = candidate
	return lowest

## Rank de um inimigo (ranks.json): o do campo "rank" ou o de menor tier.
func rank_of(enemy: Dictionary) -> Dictionary:
	var r := get_def("ranks", enemy.get("rank", ""))
	if not r.is_empty():
		return r
	var lowest := {}
	for candidate in all("ranks"):
		if lowest.is_empty() or candidate.tier < lowest.tier:
			lowest = candidate
	return lowest

## Imagem de uma entrada ("image" no JSON, relativo à pasta do pack que a definiu):
##   base: res://content/base/<image>      mod: user://mods/<mod>/<image>
## Carregada uma vez só. Devolve null se a entrada não tiver imagem.
func texture_of(entry: Dictionary) -> Texture2D:
	var path: String = entry.get("_image", "")
	if path == "":
		return null
	if not _textures.has(path):
		_textures[path] = _load_texture(path)
	return _textures[path]

## res:// passa pelo importador do Godot (funciona no jogo exportado);
## mods (user://) são PNGs soltos, lidos direto do arquivo.
static func _load_texture(path: String) -> Texture2D:
	if path.begins_with("res://"):
		return load(path) as Texture2D if ResourceLoader.exists(path) else null
	var image := Image.load_from_file(path)
	return ImageTexture.create_from_image(image) if image != null and not image.is_empty() else null

static func _image_exists(path: String) -> bool:
	return ResourceLoader.exists(path) if path.begins_with("res://") else FileAccess.file_exists(path)

func tier_of(entry: Dictionary) -> int:
	return int(rarity_of(entry).get("tier", 0))

## Mods em user://mods/<pasta>/, ordenados por "priority" (maior carrega depois) e nome.
## Ficam de fora os com "enabled": false no mod.json e os que o jogador desativou no
## menu de mods ("disabled_mods" em settings.json; vale depois de reiniciar).
func _find_mods() -> Array:
	DirAccess.make_dir_recursive_absolute(MODS_DIR)
	var found := []
	var off_by_player := _disabled_by_player()
	installed.clear()
	for folder in DirAccess.get_directories_at(MODS_DIR):
		var path: String = MODS_DIR + folder + "/"
		var manifest := _read_manifest(path, folder)
		var info: Dictionary = manifest.duplicate()
		info.path = path
		info.off_by = "mod" if not manifest.get("enabled", true) else ("player" if manifest.id in off_by_player else "")
		info.enabled = info.off_by == ""
		info._counts = _count_pack(path)
		if manifest.get("image") is String and manifest.image != "":
			info._image = path + manifest.image
		installed.append(info)
		if info.enabled:
			found.append({"path": path, "manifest": manifest})
	installed.sort_custom(func(a, b): return str(a.get("name", a.id)).naturalnocasecmp_to(str(b.get("name", b.id))) < 0)
	found.sort_custom(func(a, b):
		var pa := int(a.manifest.get("priority", 0))
		var pb := int(b.manifest.get("priority", 0))
		return pa < pb if pa != pb else a.manifest.id < b.manifest.id)
	return found

# ---------------------------------------------------------------- Load Area

static func _disabled_by_player() -> Array:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	var list = data.get("disabled_mods", []) if data is Dictionary else []
	return list if list is Array else []


## Quantas entradas o pack tem de cada tipo (só conta; não valida): {kind: n}.
static func _count_pack(path: String) -> Dictionary:
	var counts := {}
	for kind in KINDS:
		var file: String = path + kind + ".json"
		if FileAccess.file_exists(file):
			var data = JSON.parse_string(FileAccess.get_file_as_string(file))
			if data is Array and not data.is_empty():
				counts[kind] = data.size()
	return counts


func _read_json(path: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		warnings.append("%s: invalid JSON in line %d (%s)" % [
			path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


func _load_pack(path: String, manifest: Dictionary) -> void:
	manifest["path"] = path
	packs.append(manifest)
	var pack_id: String = manifest.id
	for kind in KINDS:
		var file: String = path + kind + ".json"
		if not FileAccess.file_exists(file):
			continue
		var data = _read_json(file)
		if data == null:
			continue
		if not data is Array:
			warnings.append("%s: o arquivo deve ser uma lista [ ... ]" % file)
			continue
		for entry in data:
			if not (entry is Dictionary and entry.get("id") is String):
				warnings.append("%s: entrada sem \"id\" ignorada" % file)
				continue
			var overriding: bool = content[kind].has(entry.id)
			if not overriding and not entry.id.begins_with(pack_id + ":"):
				warnings.append("%s: \"%s\" deveria começar com \"%s:\"" % [file, entry.id, pack_id])
			entry["_pack"] = pack_id
			if entry.get("image") is String and entry.image != "":
				entry["_image"] = path + entry.image          # relativo à pasta do pack
			content[kind][entry.id] = entry        # mesmo id = sobrescreve
	# traduções do pack (mods): <pack>/localization/*.csv
	var loc_dir := path + "localization/"
	if DirAccess.dir_exists_absolute(loc_dir):
		for f in DirAccess.get_files_at(loc_dir):
			if f.ends_with(".csv"):
				_load_translations(loc_dir + f)

func _load_translations(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var header := file.get_csv_line()          # ["keys", "pt_BR", "en"]
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or row[0] == "":
			continue
		for i in range(1, mini(row.size(), header.size())):
			if row[i] != "":
				_messages.get_or_add(header[i], {})[row[0]] = row[i]

## mod.json é opcional; sem ele, o id do pack é o nome da pasta.
func _read_manifest(path: String, default_id: String) -> Dictionary:
	var manifest := {"id": default_id, "name": default_id}
	if FileAccess.file_exists(path + "mod.json"):
		var data = _read_json(path + "mod.json")
		if data is Dictionary:
			manifest.merge(data, true)
	return manifest

# ---------------------------------------------------------------- validation area

func _validate() -> void:
	_validate_rarities()
	_validate_ranks()
	_validate_statuses()     # antes de cartas e inimigos: as chaves de status delas dependem disto
	_validate_skills()
	_validate_cards()
	_validate_affixes()
	_validate_items()
	_validate_enemies()
	_validate_encounters()   # depois de enemies: descarta referências a inimigos inválidos
	_validate_builds()       # depois de items
	_validate_zone_themes()  # depois de enemies (chefe fixo, tags)
	for id in content.subthemes.keys():
		var s: Dictionary = content.subthemes[id]
		if get_def("themes", s.get("theme", "")).is_empty():
			warnings.append("%s: tema \"%s\" não existe" % [id, s.get("theme", "")])
			content.subthemes.erase(id)

	for id in content.questions.keys():
		var q: Dictionary = content.questions[id]
		var options = q.get("options", [])
		if not (options is Array and options.size() >= 2):
			warnings.append("%s: precisa de pelo menos 2 opções" % id)
			content.questions.erase(id)
			continue
		if not int(q.get("answer", -1)) in range(options.size()):
			warnings.append("%s: \"answer\" fora do intervalo" % id)
			content.questions.erase(id)
			continue

		var themes := []
		if not get_def("themes", q.get("theme", "")).is_empty():
			themes.append(q.theme)
		for sid in q.get("subthemes", []):
			var t: String = get_def("subthemes", sid).get("theme", "")
			if t != "" and not t in themes:
				themes.append(t)
		if themes.is_empty():
			warnings.append("%s: nenhum tema/subtema válido" % id)
			content.questions.erase(id)
			continue
		q["_themes"] = themes

func _validate_skills() -> void:
	for id in content.skills.keys():
		var s: Dictionary = content.skills[id]
		if not s.get("trigger") in Skills.TRIGGERS:
			_drop("skills", id, "gatilho desconhecido \"%s\"" % s.get("trigger"))
		elif not s.get("effect") in Skills.EFFECTS:
			_drop("skills", id, "efeito desconhecido \"%s\"" % s.get("effect"))
		elif s.effect == "add_stat" and not s.get("stat") in Skills.STATS:
			_drop("skills", id, "atributo desconhecido \"%s\"" % s.get("stat"))
		elif s.effect in ["gain_status", "enemy_status"] and s.has("status") and Status.resolve(str(s.status)) == "":
			_drop("skills", id, "status desconhecido \"%s\"" % s.status)
		else:
			_check_rarity_ref(s)
			_check_requires(s)
			_check_tags(s)

func _validate_cards() -> void:
	for id in content.cards.keys():
		var c: Dictionary = content.cards[id]
		if not Elements.is_valid(c.get("element", "")):
			_drop("cards", id, "elemento inválido \"%s\"" % c.get("element"))
			continue
		if c.has("element2") and (not Elements.is_valid(str(c.element2)) or c.element2 == c.element):
			warnings.append("%s: \"element2\" inválido \"%s\" (carta de um elemento só)" % [id, c.element2])
			c.erase("element2")
		if not c.get("target", "enemy") in ["enemy", "self"]:
			_drop("cards", id, "\"target\" deve ser \"enemy\" ou \"self\"")
			continue
		c["target"] = c.get("target", "enemy")
		c["cost"] = int(c.get("cost", 1))
		c["hit"] = _clean_card_effect(c, "hit")
		c["miss"] = _clean_card_effect(c, "miss")
		_clean_skill_refs(c)
		_check_rarity_ref(c)
		_check_tags(c)
		c["_tags"] = _card_tags(c)

## "tags" (do item: o que ele é) e "item_tags" (de carta, afixo e skill: em que itens
## pode entrar) são listas de textos; inválido sai com aviso.
func _check_tags(entry: Dictionary) -> void:
	for field in ["tags", "item_tags"]:
		if entry.has(field) and not (entry[field] is Array and entry[field].all(func(t): return t is String)):
			warnings.append("%s: \"%s\" deve ser uma lista de textos (ignorado)" % [entry.id, field])
			entry.erase(field)

## Tags da carta: as do JSON + o elemento + o que ela faz no acerto: "attack" (dano),
## "defense" (bloqueio), "heal", "draw", "energy", "area" (all_enemies), "pierce",
## "multi_hit" (hits > 1), "splash" e, por status, o nome (sem pacote) e o tipo
## ("poison", "dot"; "strength", "buff"...). Usadas em "random_cards" e "requires".
func _card_tags(c: Dictionary) -> Array:
	var tags: Array = c.get("tags", []).duplicate()
	var add := func(t):
		if not t in tags:
			tags.append(t)
	for e in Elements.of_card(c):
		add.call(e)
	var derived := {"damage": "attack", "block": "defense", "heal": "heal", "draw": "draw",
		"energy": "energy", "all_enemies": "area", "pierce": "pierce", "splash": "splash"}
	for k in c.hit:
		if derived.has(k):
			add.call(derived[k])
	if int(c.hit.get("hits", 1)) > 1:
		add.call("multi_hit")
	for id in Status.in_effect(c.hit):
		add.call(id.get_slice(":", 1))
		add.call(get_def("statuses", id).kind)
	return tags

## Ver o comentário do topo de Status. Campo inválido: avisa e usa o padrão.
func _validate_statuses() -> void:
	for id in content.statuses.keys():
		var s: Dictionary = content.statuses[id]
		if not s.get("kind") in Status.KINDS:
			_drop("statuses", id, "\"kind\" deve ser um de %s" % [Status.KINDS])
			continue
		if s.has("element") and not Elements.is_valid(s.element):
			warnings.append("%s: elemento inválido \"%s\" (ignorado)" % [id, s.element])
			s.erase("element")
		if s.has("tick") and not s.tick in Status.MOMENTS:
			warnings.append("%s: \"tick\" deve ser um de %s (sem dano)" % [id, Status.MOMENTS])
			s.erase("tick")
		if s.has("damage_per_stack") and not (s.damage_per_stack is float or s.damage_per_stack is int):
			warnings.append("%s: \"damage_per_stack\" deve ser número (usando 1)" % id)
			s.erase("damage_per_stack")
		if s.has("applies_to") and s.applies_to != "everyone":
			warnings.append("%s: \"applies_to\" só aceita \"everyone\" (ignorado)" % id)
			s.erase("applies_to")
		_check_status_rules(id, s)
	for id in content.statuses:                 # depois: poderes, fusões e spread citam outros
		var s: Dictionary = content.statuses[id]
		_check_overrides(id, s)
		if s.has("fusion"):
			var parts = s.fusion.get("of", []) if s.fusion is Dictionary else []
			var ids: Array = parts.map(func(p): return Status.resolve(str(p))) if parts is Array else []
			if ids.size() != 2 or "" in ids:
				warnings.append("%s: \"fusion.of\" precisa de 2 status existentes (ignorado)" % id)
				s.erase("fusion")
			else:
				s.fusion = {"of": ids}
		for k in ["grants", "tick_bonus"]:          # {"status": id, "per_stack": N}
			if s.has(k) and not (s[k] is Dictionary and Status.resolve(str(s[k].get("status", ""))) != ""):
				warnings.append("%s: \"%s\" precisa de um \"status\" existente (ignorado)" % [id, k])
				s.erase(k)
			elif s.has(k):
				s[k].status = Status.resolve(str(s[k].status))
		for k in ["grants", "grows"]:
			if s.has(k) and not s[k].get("when", "") in Status.MOMENTS:
				warnings.append("%s: \"%s.when\" deve ser um de %s (ignorado)" % [id, k, Status.MOMENTS])
				s.erase(k)
		if s.has("spread") and s.spread.has("status") and Status.resolve(str(s.spread.status)) == "":
			warnings.append("%s: spread.status \"%s\" não existe (ignorado)" % [id, s.spread.status])
			s.erase("spread")

static func _decay_ok(decay) -> bool:
	return decay is Dictionary and decay.get("when", "never") in Status.MOMENTS + ["never"] \
		and decay.get("mode", "one") in Status.DECAY_MODES

## decay e modifiers de um status (ou da troca que um poder faz nele).
func _check_status_rules(id: String, s: Dictionary) -> void:
	if s.has("decay"):
		var rules: Array = s.decay if s.decay is Array else [s.decay]
		if not rules.all(_decay_ok):
			warnings.append("%s: \"decay\" inválido (o status não decai)" % id)
			s.erase("decay")
	for k in ["splash", "lifesteal"]:
		if s.has(k) and not (s[k] is float or s[k] is int):
			warnings.append("%s: \"%s\" deve ser número (ignorado)" % [id, k])
			s.erase(k)
	for k in ["heal_removes", "block_breaker", "blockable"]:
		if s.has(k) and not s[k] is bool:
			warnings.append("%s: \"%s\" deve ser true/false (ignorado)" % [id, k])
			s.erase(k)
	if s.has("spread"):
		var sp = s.spread
		if not (sp is Dictionary and sp.get("to", "one_other") in Status.SPREAD_TO
				and (sp.get("fraction", 0.5) is float or sp.get("fraction", 0.5) is int)):
			warnings.append("%s: \"spread\" inválido (ignorado)" % id)
			s.erase("spread")
	if s.has("modifiers"):
		var modifiers = s.modifiers
		if not modifiers is Dictionary:
			warnings.append("%s: \"modifiers\" deve ser um objeto (ignorado)" % id)
			s.erase("modifiers")
		else:
			for k in modifiers.keys():
				if not (k in Status.MODIFIERS and (modifiers[k] is float or modifiers[k] is int)):
					warnings.append("%s: modificador \"%s\" ignorado" % [id, k])
					modifiers.erase(k)

## "overrides" de um poder: chaves viram ids completos; o que não vale sai com aviso.
func _check_overrides(id: String, s: Dictionary) -> void:
	if not s.has("overrides"):
		return
	var clean := {}
	if not s.overrides is Dictionary:
		warnings.append("%s: \"overrides\" deve ser um objeto (ignorado)" % id)
	else:
		for key in s.overrides:
			var change = s.overrides[key]
			var target := Status.BLOCK if key == Status.BLOCK else Status.resolve(str(key))
			if target == "" or not change is Dictionary:
				warnings.append("%s: override de \"%s\" ignorado" % [id, key])
				continue
			var allowed: Array = ["keep"] if target == Status.BLOCK else Status.OVERRIDABLE
			for field in change.keys():
				if not field in allowed:
					warnings.append("%s: override %s.%s ignorado" % [id, key, field])
					change.erase(field)
			_check_status_rules("%s (override de %s)" % [id, key], change)
			clean[target] = change
	s["overrides"] = clean

func _validate_rarities() -> void:
	for id in content.rarities.keys():
		var r: Dictionary = content.rarities[id]
		if not r.get("tier") is float:
			_drop("rarities", id, "precisa de um \"tier\" numérico")
			continue
		if r.has("fixed") and not r.fixed is bool:
			warnings.append("%s: \"fixed\" deve ser true/false (ignorado)" % id)
			r.erase("fixed")
		for k in ["points", "budget", "slack", "debt"]:          # orçamento (ver ItemFactory)
			if r.has(k) and not r[k] is float:
				warnings.append("%s: \"%s\" deve ser número (ignorado)" % [id, k])
				r.erase(k)
	if content.rarities.is_empty():
		warnings.append("nenhuma raridade carregada")

## "requires" de skill/afixo (ver ItemFactory): {"cards": bool, "elements": [elemento ou "{param}"]}.
## Inválido: avisa e tira só o requires (a entrada continua valendo, sem requisito).
func _check_requires(entry: Dictionary) -> void:
	if not entry.has("requires"):
		return
	var r = entry.requires
	var problem := ""
	if not r is Dictionary:
		problem = "deve ser um objeto"
	else:
		for key in r:
			if not key in ["cards", "elements", "tags"]:
				problem = "chave desconhecida \"%s\"" % key
		var tags = r.get("tags", [])
		if not (tags is Array and tags.all(func(t): return t is String)):
			problem = "\"tags\" deve ser uma lista de textos"
		var elements = r.get("elements", [])
		if not elements is Array:
			problem = "\"elements\" deve ser uma lista"
		else:
			for e in elements:
				if not (e is String and (Elements.is_valid(e) or e.begins_with("{"))):
					problem = "elemento inválido \"%s\"" % e
	if problem != "":
		warnings.append("%s: \"requires\" ignorado (%s)" % [entry.get("id", "?"), problem])
		entry.erase("requires")


func _validate_affixes() -> void:
	for id in content.affixes.keys():
		var a: Dictionary = content.affixes[id]
		if not a.get("slot") in ["prefix", "suffix"]:
			_drop("affixes", id, "\"slot\" deve ser \"prefix\" ou \"suffix\"")
			continue
		_check_rarity_ref(a)
		_check_requires(a)
		_clean_skill_refs(a)
		_clean_card_refs(a)
		_clean_stats(a)
		_check_tags(a)

func _validate_items() -> void:
	for id in content.items.keys():
		var i: Dictionary = content.items[id]
		var shape = i.get("shape", [])
		var shape_ok: bool = shape is Array and not shape.is_empty()
		for c in (shape if shape is Array else []):
			if not (c is Array and c.size() == 2):
				shape_ok = false
		if not shape_ok:
			_drop("items", id, "\"shape\" deve ser uma lista de [x, y]")
			continue
		if not i.get("kind", "item") in ["item", "gem", "gold", "relic"]:
			_drop("items", id, "\"kind\" deve ser \"item\", \"gem\", \"gold\" ou \"relic\"")
			continue
		_check_rarity_ref(i)
		_check_image("items", i)
		_check_drops_from(i)
		if i.has("min_rarity") and get_def("rarities", str(i.min_rarity)).is_empty():
			warnings.append("%s: \"min_rarity\" \"%s\" não existe (sem piso)" % [id, i.min_rarity])
			i.erase("min_rarity")
		_clean_skill_refs(i)
		_clean_card_refs(i)
		_clean_stats(i)
		_clean_random_cards(i)
		_check_tags(i)
		if i.has("tag_weights") and not (i.tag_weights is Dictionary and i.tag_weights.values().all(func(v): return v is float)):
			warnings.append("%s: \"tag_weights\" deve ser {tag: número} (ignorado)" % id)
			i.erase("tag_weights")
		for cid in i.get("cards", []):         # carta fixa num item que ela não aceita
			if not ItemFactory.card_fits_item(get_def("cards", cid), i):
				warnings.append("%s: a carta %s pede item com %s" % [id, cid, get_def("cards", cid).item_tags])

## "drops_from": [ids de inimigo]. Inimigo que não existe sai da lista com aviso; lista
## vazia some (o item volta ao sorteio comum).
func _check_drops_from(entry: Dictionary) -> void:
	if not entry.has("drops_from"):
		return
	var ids = entry.drops_from
	if not (ids is Array and ids.all(func(e): return e is String)):
		warnings.append("%s: \"drops_from\" deve ser uma lista de ids de inimigo (ignorado)" % entry.id)
		entry.erase("drops_from")
		return
	var known: Array = ids.filter(func(e): return content.enemies.has(e))
	for e in ids:
		if not e in known:
			warnings.append("%s: \"drops_from\" cita o inimigo %s, que não existe" % [entry.id, e])
	if known.is_empty():
		entry.erase("drops_from")
	else:
		entry.drops_from = known

## "image": caminho RELATIVO à pasta do pack (ex.: "art/items/espada.png"). Sem "res://",
## "user://" nem "..", para o mesmo JSON funcionar no jogo e num mod.
func _check_image(kind: String, entry: Dictionary) -> void:
	if not entry.has("image"):
		return
	var image = entry.image
	if not (image is String and image.get_extension().to_lower() in ["png", "webp", "jpg", "jpeg", "svg"]) \
			or "://" in image or ".." in image or image.begins_with("/"):
		warnings.append("%s: \"image\" deve ser um caminho relativo ao pack, como \"art/%s/x.png\" (ignorado)" % [entry.id, kind])
		entry.erase("_image")
	elif not _image_exists(entry._image):
		warnings.append("%s: imagem não encontrada: %s (desenhado sem imagem)" % [entry.id, entry._image])
		entry.erase("_image")

## "random_cards": [{"tags": [...], "any": [...]}]. O formato antigo
## ("random_card_slots": N, "card_elements": [...]) vira N entradas {"any": elementos}.
func _clean_random_cards(i: Dictionary) -> void:
	var slots := []
	for slot in i.get("random_cards", []):
		if slot is Dictionary and slot.get("tags", []) is Array and slot.get("any", []) is Array:
			slots.append({"tags": slot.get("tags", []), "any": slot.get("any", [])})
		else:
			warnings.append("%s: entrada de \"random_cards\" inválida (ignorada)" % i.id)
	for n in int(i.get("random_card_slots", 0)):
		slots.append({"tags": [], "any": i.get("card_elements", [])})
	i["random_cards"] = slots

## Ranks de inimigo: "tier" numérico; multiplicadores e pesos numéricos (ver Encounters).
func _validate_ranks() -> void:
	for id in content.ranks.keys():
		var r: Dictionary = content.ranks[id]
		if not r.get("tier") is float:
			_drop("ranks", id, "precisa de um \"tier\" numérico")
			continue
		for k in ["hp_mult", "damage_mult", "weight", "weight_per_level", "min_level"]:
			if r.has(k) and not r[k] is float:
				warnings.append("%s: \"%s\" deve ser número (ignorado)" % [id, k])
				r.erase(k)

## Variante: {"id", "variant_of": base, "rank", ...}. Herda tudo da base; o que a variante
## escreve substitui, e "extra_moves" soma moves aos da base. Variante de variante vale.
func _resolve_variants() -> void:
	var pending: Array = content.enemies.keys().filter(func(id): return content.enemies[id].has("variant_of"))
	for guard in 10:
		var left := []
		for id in pending:
			var v: Dictionary = content.enemies[id]
			var base: Dictionary = get_def("enemies", str(v.variant_of))
			if base.is_empty():
				_drop("enemies", id, "variant_of \"%s\" não existe" % v.variant_of)
				continue
			if base.has("variant_of"):
				left.append(id)                        # resolve a base primeiro
				continue
			var merged: Dictionary = base.duplicate(true)
			for k in v:
				if k != "extra_moves":
					merged[k] = v[k]
			var moves: Array = merged.get("moves", []).duplicate(true)
			moves.append_array(v.get("extra_moves", []))
			merged["moves"] = moves
			merged.erase("variant_of")
			merged["_variant_of"] = v.variant_of
			content.enemies[id] = merged
		if left.is_empty():
			return
		pending = left
	for id in pending:
		_drop("enemies", id, "variant_of em ciclo")

func _validate_enemies() -> void:
	_resolve_variants()
	for id in content.enemies.keys():
		var e: Dictionary = content.enemies[id]
		_check_tags(e)
		if not Elements.is_valid(e.get("element", "")):
			_drop("enemies", id, "elemento inválido \"%s\"" % e.get("element"))
			continue
		if not e.get("hp") is float:
			_drop("enemies", id, "precisa de \"hp\" numérico")
			continue
		var moves := []
		for m in e.get("moves", []):
			if m is Dictionary and m.get("id") is String:
				moves.append(m)
			else:
				warnings.append("%s: move sem \"id\" ignorado" % id)
		if moves.is_empty():
			_drop("enemies", id, "precisa de pelo menos um move")
			continue
		e["moves"] = moves
		if e.has("opener") and not moves.any(func(m): return m.id == e.opener):
			warnings.append("%s: opener \"%s\" não é um dos moves (ignorado)" % [id, e.opener])
			e.erase("opener")
		if not e.get("role", "normal") in Encounters.ROLES:
			warnings.append("%s: \"role\" deve ser um de %s (usando \"normal\")" % [id, Encounters.ROLES])
			e.erase("role")
		if e.has("rank") and get_def("ranks", str(e.rank)).is_empty():
			warnings.append("%s: rank \"%s\" não existe (usando o menor)" % [id, e.rank])
			e.erase("rank")
		# "ameaça": quanto o inimigo pesa no orçamento de uma luta gerada
		var max_attack := 0.0
		for m in moves:
			max_attack = maxf(max_attack, float(m.get("attack", 0)))
		var rank := rank_of(e)
		e["_threat"] = float(e.hp) * float(rank.get("hp_mult", 1.0)) \
			+ 4.0 * max_attack * float(rank.get("damage_mult", 1.0))

func _validate_encounters() -> void:
	for id in content.encounters.keys():
		var enc: Dictionary = content.encounters[id]
		var valid := []
		for eid in enc.get("enemies", []):
			if get_def("enemies", eid).is_empty():
				warnings.append("%s: inimigo \"%s\" não existe (ignorado)" % [id, eid])
			else:
				valid.append(eid)
		if valid.is_empty():
			_drop("encounters", id, "nenhum inimigo válido")
			continue
		if not enc.get("kind", "fight") in Encounters.KINDS:
			_drop("encounters", id, "\"kind\" deve ser um de %s" % [Encounters.KINDS])
			continue
		enc["enemies"] = valid
		enc["kind"] = enc.get("kind", "fight")
		enc["tier"] = int(enc.get("tier", 1))
		var elements := []                     # usado para casar o encontro com a zona
		for eid in valid:
			var element: String = get_def("enemies", eid).element
			if not element in elements:
				elements.append(element)
		enc["_elements"] = elements

## Build inicial: "items" (ids), "relic", "tag_weights", "gold" e "unlock" (ver Profile).
func _validate_builds() -> void:
	for id in content.builds.keys():
		var b: Dictionary = content.builds[id]
		var items := []
		for iid in b.get("items", []):
			if get_def("items", str(iid)).is_empty():
				warnings.append("%s: item \"%s\" não existe (ignorado)" % [id, iid])
			else:
				items.append(iid)
		b["items"] = items
		if b.has("relic") and get_def("items", str(b.relic)).get("kind", "") != "relic":
			warnings.append("%s: \"relic\" \"%s\" não é uma relíquia (ignorado)" % [id, b.relic])
			b.erase("relic")
		var unlock = b.get("unlock", {})
		if not (unlock is Dictionary and _unlock_ok(unlock)):
			warnings.append("%s: \"unlock\" inválido ou com contador/inimigo que não existe (liberada desde o começo)" % id)
			b["unlock"] = {}
		if items.is_empty():
			_drop("builds", id, "nenhum item válido")

## Temas de zona (ver ZoneThemes). Campo inválido: aviso e o campo sai (a zona fica normal nele).
func _validate_zone_themes() -> void:
	var themes: Array = content.zone_themes.keys().filter(func(t): return not content.zone_themes[t].get("subtheme", false))
	for id in content.zone_themes.keys():
		var t: Dictionary = content.zone_themes[id]
		_check_tags(t)
		_check_image("zone_themes", t)
		if t.has("elements") and not _zone_elements_ok(t.elements):
			warnings.append("%s: \"elements\" inválido (usando o par de sempre)" % id)
			t.erase("elements")
		for key in ["boss", "miniboss"]:
			if t.has(key) and get_def("enemies", str(t[key])).is_empty():
				warnings.append("%s: %s \"%s\" não existe (ignorado)" % [id, key, t[key]])
				t.erase(key)
		var statuses: Dictionary = t.get("enemy_on_attack", {}) if t.get("enemy_on_attack") is Dictionary else {}
		for s in statuses.keys():
			if Status.resolve(str(s)) == "":
				warnings.append("%s: status \"%s\" não existe (ignorado)" % [id, s])
				statuses.erase(s)
		if t.has("tag_weights") and not (t.tag_weights is Dictionary and t.tag_weights.values().all(func(v): return v is float)):
			warnings.append("%s: \"tag_weights\" deve ser {tag: número} (ignorado)" % id)
			t.erase("tag_weights")
		if not t.get("subtheme", false):
			continue
		for th in t.get("themes", []):
			if not th in themes:
				warnings.append("%s: tema de zona \"%s\" não existe" % [id, th])
		var tags: Array = t.get("enemy_tags", [])
		if not tags.is_empty() and not content.enemies.values().any(func(e): return e.get("tags", []).any(func(x): return x in tags)):
			warnings.append("%s: nenhum inimigo tem as tags %s" % [id, tags])
	if not content.zone_themes.is_empty() and themes.is_empty():
		warnings.append("zone_themes: há subtemas mas nenhum tema")

static func _zone_elements_ok(rule) -> bool:
	if not rule is Dictionary or not rule.get("mode", "pair") in ["pair", "all", "main"]:
		return false
	if rule.get("mode", "pair") != "main":
		return true
	var main = rule.get("main", Elements.ALL)
	var partner = rule.get("partner", {"none": 1})
	return main is Array and not main.is_empty() and main.all(func(e): return e in Elements.ALL) \
		and partner is Dictionary and partner.keys().all(func(k): return k in ["generates", "any", "none"])

## {"stat", "at_least"}, ou {"all"/"any": [esses]}; o contador tem de existir (Profile.is_known_stat).
func _unlock_ok(unlock: Dictionary) -> bool:
	if unlock.is_empty():
		return true
	for key in ["all", "any"]:
		if unlock.has(key):
			var list = unlock[key]
			return list is Array and not list.is_empty() \
				and list.all(func(u): return u is Dictionary and not u.has("all") and not u.has("any") and _unlock_ok(u))
	return unlock.get("stat") is String and Profile.is_known_stat(unlock.stat)

func _check_rarity_ref(entry: Dictionary) -> void:
	if entry.has("rarity") and get_def("rarities", entry.rarity).is_empty():
		warnings.append("%s: raridade \"%s\" não existe (usando a menor)" % [entry.id, entry.rarity])
		entry.erase("rarity")

# ---------------------------------------------------------------- utils area

func _drop(kind: String, id: String, reason: String) -> void:
	warnings.append("%s: %s" % [id, reason])
	content[kind].erase(id)

func _clean_skill_refs(entry: Dictionary) -> void:
	var valid := []
	for ref in entry.get("skills", []):
		var sid = ref if ref is String else (ref.get("skill", "") if ref is Dictionary else "")
		if get_def("skills", sid).is_empty():
			warnings.append("%s: skill \"%s\" não existe (ignorada)" % [entry.id, sid])
		elif ref is Dictionary and ref.has("element") and not Elements.is_valid(ref.element):
			warnings.append("%s: elemento inválido em %s (ignorada)" % [entry.id, sid])
		else:
			valid.append(ref)
	entry["skills"] = valid

func _clean_card_refs(entry: Dictionary) -> void:
	var valid := []
	for cid in entry.get("cards", []):
		if get_def("cards", cid).is_empty():
			warnings.append("%s: carta \"%s\" não existe (ignorada)" % [entry.id, cid])
		else:
			valid.append(cid)
	entry["cards"] = valid

func _clean_stats(entry: Dictionary) -> void:
	var stats: Dictionary = entry.get("stats", {})
	for k in stats.keys():
		if not k in Skills.STATS:
			warnings.append("%s: atributo \"%s\" não existe (ignorado)" % [entry.id, k])
			stats.erase(k)

## Chaves aceitas em "hit"/"miss" de carta (ver o comentário do topo de Battle).
## Status (statuses.json) também valem, pelo id ou, no base, só pelo nome ("poison").
const CARD_INT_EFFECTS := ["damage", "damage2", "block", "heal", "hits", "draw", "energy"]   # damage2: dano do element2
const CARD_FLAG_EFFECTS := ["pierce", "all_enemies"]

func _clean_card_effect(card: Dictionary, part: String) -> Dictionary:
	var effect = card.get(part, {})
	var clean := {}
	if not effect is Dictionary:
		warnings.append("%s: \"%s\" deve ser um objeto { }" % [card.id, part])
		return clean
	for k in effect:
		var v = effect[k]
		if (k in CARD_INT_EFFECTS or Status.resolve(k) != "") and (v is float or v is int):
			clean[k] = int(v)
		elif k in CARD_FLAG_EFFECTS and v is bool:
			clean[k] = v
		elif k == "splash" and (v is float or v is int) and v > 0:
			clean[k] = float(v)
		elif k == "self" and v is Dictionary:      # status em quem jogou (cartas de dois gumes)
			var own := {}
			for sk in v:
				if Status.resolve(sk) != "" and (v[sk] is float or v[sk] is int):
					own[sk] = int(v[sk])
				else:
					warnings.append("%s: \"%s.self.%s\" ignorado" % [card.id, part, sk])
			clean[k] = own
		else:
			warnings.append("%s: \"%s.%s\" ignorado" % [card.id, part, k])
	return clean

# ---------------------------------------------------------------- localizatoin area

## Registra as traduções dos mods no TranslationServer, para que tr() também as veja.
## Quando duas traduções do mesmo idioma têm a mesma chave, o Godot usa a que foi
## adicionada PRIMEIRO. As do projeto já estão carregadas, então elas saem, as dos
## mods entram, e as do projeto voltam depois. Assim os mods vencem.
func _apply_translations() -> void:
	if _messages.is_empty():
		return
	var project := []
	for path in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
		var t = load(path)
		if t is Translation:
			TranslationServer.remove_translation(t)
			project.append(t)
	for locale in _messages:
		var t := Translation.new()
		t.locale = locale
		for k in _messages[locale]:
			t.add_message(k, _messages[locale][k])
		TranslationServer.add_translation(t)
	for t in project:
		TranslationServer.add_translation(t)

func _mod_message(k: String) -> String:
	var locale := TranslationServer.get_locale()                    # ex.: "pt_BR"
	var fallback: String = ProjectSettings.get_setting("internationalization/locale/fallback", "en")
	for loc in [locale, locale.get_slice("_", 0), fallback]:        # pt_BR -> pt -> fallback
		if _messages.has(loc) and _messages[loc].has(k):
			return _messages[loc][k]
	return ""
