class_name Profile
extends RefCounted
## Progresso do JOGADOR entre runs, em user://profile.json: contadores que liberam as
## builds iniciais (builds.json, campo "unlock").
##   {"version": 1, "stats": {"runs", "wins", "best_zone", "fights", "elites", "minibosses", "bosses"}}
##
## "unlock" de uma build:
##   {}                                        liberada desde o começo
##   {"stat": contador, "at_least": N}         libera quando o contador chegar a N
##   {"all": [requisito, ...]}                 todos (cada um no formato acima)
##   {"any": [requisito, ...]}                 pelo menos um
## Contadores: os de STATS, os de combate somados pelas runs (COMBAT, também por
## elemento: "damage_dealt:fire") e "kills:<id do inimigo>" (vezes que o derrotou).
## Um requisito pode trazer "text": chave de tradução ou texto pronto (mods).

const PATH := "user://profile.json"
const VERSION := 1
const STATS := ["runs", "runs_started", "wins", "best_zone", "best_heat", "heat_wins", "fights", "elites", "minibosses", "bosses"]
## Contadores de combate (Game.count, passados ao perfil no fim da luta).
const COMBAT := ["cards", "questions", "correct", "damage_dealt", "damage_taken", "block_gained", "block_used", "dot"]
## Os que também existem por elemento ("cards:fire"...); o dot ainda tem "dot:fusion".
const PER_ELEMENT := ["cards", "questions", "correct", "damage_dealt", "dot"]

## teste.gd desliga para as runs simuladas não mexerem no perfil do jogador.
static var persist := true

static var _stats := {}
static var _loaded := false


static func stat(name: String) -> int:
	_load()
	return int(_stats.get(name, 0))


static func add(name: String, amount := 1) -> void:
	_load()
	_stats[name] = stat(name) + amount
	_save()


## Vários contadores de uma vez, gravando uma vez só (estatísticas da luta: Game.flush_stats).
static func add_many(amounts: Dictionary) -> void:
	if amounts.is_empty():
		return
	_load()
	for k in amounts:
		_stats[k] = stat(k) + int(amounts[k])
	_save()


## Todos os contadores (aba Estatísticas).
static func all_stats() -> Dictionary:
	_load()
	return _stats.duplicate()


## Maior zona alcançada (só sobe).
static func reach_zone(zone: int) -> void:
	if zone > stat("best_zone"):
		_stats["best_zone"] = zone
		_save()


## Vitória com Pacto de Punição (New Game+): registra maior caveira vencida e conta vitórias com pacto.
static func record_heat(heat: int) -> void:
	if heat <= 0:
		return
	_load()
	var changed := false
	if heat > int(_stats.get("best_heat", 0)):
		_stats["best_heat"] = heat
		changed = true
	_stats["heat_wins"] = int(_stats.get("heat_wins", 0)) + 1
	changed = true
	if changed:
		_save()


## Fim de run: conta a run e, se venceu, a vitória.
static func end_run(won: bool) -> void:
	add("runs")
	if won:
		add("wins")


static func is_unlocked(build: Dictionary) -> bool:
	return is_met(build.get("unlock", {}))


## O requisito (formato do "unlock") está cumprido?
static func is_met(unlock: Dictionary) -> bool:
	if unlock.is_empty():
		return true
	if unlock.has("all"):
		return unlock.all.all(func(u): return is_met(u))
	if unlock.has("any"):
		return unlock.any.any(func(u): return is_met(u))
	return stat(str(unlock.get("stat", ""))) >= int(unlock.get("at_least", 1))


## Os requisitos simples de uma build, com o progresso, para a tela de escolha:
## [{stat, at_least, have, done, text?}]. "any" vem marcado em cada um (any = true).
static func conditions(build: Dictionary) -> Array:
	var unlock: Dictionary = build.get("unlock", {})
	var list: Array = unlock.get("all", unlock.get("any", [unlock] if not unlock.is_empty() else []))
	var result := []
	for u in list:
		var goal := int(u.get("at_least", 1))
		var have := mini(stat(str(u.get("stat", ""))), goal)
		var c := {"stat": str(u.get("stat", "")), "at_least": goal, "have": have, "done": have >= goal,
			"any": unlock.has("any")}
		if u.has("text"):
			c.text = u.text
		result.append(c)
	return result


## O contador existe? (para validar o "unlock" das builds no Registry)
static func is_known_stat(name: String) -> bool:
	if name in STATS or name in COMBAT:
		return true
	var base := name.get_slice(":", 0)
	var rest := name.substr(base.length() + 1)
	if base == "kills":
		return not Registry.get_def("enemies", rest).is_empty()
	return base in PER_ELEMENT and (rest in Elements.ALL or (base == "dot" and rest == "fusion"))


static func reset() -> void:
	_stats = {}
	_loaded = true
	_save()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_stats = {}
	if not persist or not FileAccess.file_exists(PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary and data.get("stats") is Dictionary:
		for k in data.stats:
			_stats[k] = int(data.stats[k])


## Só grava no jogo de verdade: teste.tscn e scripts (-s) nunca mexem no perfil,
## mesmo se esquecerem de desligar `persist` (foi assim que a simulação já sujou o arquivo).
static func _writes() -> bool:
	if not persist:
		return false
	for arg in OS.get_cmdline_args():
		if arg.ends_with("teste.tscn") or arg in ["-s", "--script"]:
			return false
	return true


static func _save() -> void:
	if not _writes():
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"version": VERSION, "stats": _stats}, "\t"))
