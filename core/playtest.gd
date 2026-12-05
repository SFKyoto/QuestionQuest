extends Node
## TEMPORÁRIO (playtest para balanceamento). Remover antes do lançamento: apagar este
## arquivo, o autoload "Playtest" do project.godot e as linhas marcadas com "# PLAYTEST"
## (grep -rn "PLAYTEST" .). O resumo dos registros é tools/playtest_resumo.py.
##
## Grava tudo o que acontece numa run em user://playtest/<run>.jsonl, um evento JSON
## por linha, para comparar jogadores e bots (teste.tscn -- --playtest grava os bots em
## user://playtest_bots/). Nada sai do computador: o tester manda a pasta para a gente.
##
## Toda linha tem: ev (tipo), run, t (segundos desde o início da run nesta sessão),
## clock (data e hora), zone, floor, node, hp, max_hp, gold. Eventos:
##   session, run_start, continue, zone, node, fight_start, card, turn_end, fight_end,
##   reward_offered, reward_taken, shop_enter, shop_buy, shop_sell, shop_service, rest,
##   run_end, quit

const FORMAT := 1

var enabled := true
var dir := "user://playtest/"
var bot := ""                    # nome do bot na simulação ("" = pessoa)

var run_id := ""
var _run_started := 0            # ticks da sessão em que a run começou ou continuou
var _battle: Battle = null
var _fight := {}                 # acumulados da luta atual
var _pending_answer := {}        # tempo de resposta e opção, vindos da tela da pergunta
var _session_logged := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and run_id != "":
		log_event("quit", {"screen": Game.screen})


# ---------------------------------------------------------------- base

func log_event(ev: String, data := {}) -> void:
	if not enabled or run_id == "":
		return
	var line := {"ev": ev, "run": run_id, "t": snappedf((Time.get_ticks_msec() - _run_started) / 1000.0, 0.1),
		"clock": Time.get_datetime_string_from_system(), "bot": bot}
	line.merge(_where())
	line.merge(data)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + run_id + ".jsonl"
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(line))
	f.close()


func _where() -> Dictionary:
	var w := {"hp": Game.player_hp, "max_hp": Game.max_hp(), "gold": Game.gold()}
	if Game.world != null and not Game.current_zone().is_empty():
		w.zone = Game.zone_number()
		w.zone_level = int(Game.current_zone().get("level", 0))
	if Game.zone_map != null:
		w.floor = Game.floor_number()
		w.node = Game.current_node().get("kind", "")
	return w


func folder() -> String:
	return ProjectSettings.globalize_path(dir)


# ---------------------------------------------------------------- run

func run_started() -> void:
	if not enabled:
		return
	run_id = "%s_%04d" % [Time.get_datetime_string_from_system().replace(":", "-"), randi() % 10000]
	_run_started = Time.get_ticks_msec()
	_log_session()
	log_event("run_start", {"format": FORMAT, "build": Game.build_id,
		"version": ProjectSettings.get_setting("application/config/version", ""),
		"backpack": backpack_snapshot(), "deck": deck_snapshot(Deck.build(Game.backpack)),
		"allocation": Settings.allocation.duplicate(), "questions_by_tier": questions_by_tier()})


## Run continuada depois de fechar o jogo: mesmo arquivo, t recomeça nesta sessão.
func run_continued(id: String) -> void:
	if not enabled or id == "":
		return
	run_id = id
	_run_started = Time.get_ticks_msec()
	_log_session()
	log_event("continue", {"screen": Game.screen})


## Uma vez por sessão: quem joga (perfil acumulado e histórico de perguntas). O perfil
## vai aqui porque um dos testers apaga os arquivos locais ao desinstalar.
func _log_session() -> void:
	if _session_logged:
		return
	_session_logged = true
	var seen := 0
	var right := 0
	var by_tier := {}
	for q in Registry.all("questions"):
		var n := QuestionStats.seen(q)
		if n == 0:
			continue
		seen += n
		right += QuestionStats.correct(q)
		var t := str(QuestionBank.tier(q))
		var row: Dictionary = by_tier.get_or_add(t, {"seen": 0, "correct": 0, "questions": 0})
		row.seen += n
		row.correct += QuestionStats.correct(q)
		row.questions += 1
	log_event("session", {"os": OS.get_name(), "locale": TranslationServer.get_locale(),
		"mods": Registry.packs.map(func(m): return m.get("id", m.get("name", ""))),
		"profile": Profile.all_stats(),
		"answers_seen": seen, "answers_correct": right, "answers_by_tier": by_tier})


func run_ended(won: bool) -> void:
	log_event("run_end", {"won": won, "fights_won": Game.fights_won, "stats": Game.run_stats.duplicate(),
		"backpack": backpack_snapshot()})
	run_id = ""


# ---------------------------------------------------------------- mapa, loja, descanso

func zone_chosen(zone: Dictionary, options: Array) -> void:
	log_event("zone", {"chosen": _zone_info(zone), "options": options.map(_zone_info)})


func _zone_info(z: Dictionary) -> Dictionary:
	return {"level": int(z.get("level", 0)), "elements": z.get("elements", []),
		"theme": str(z.get("theme", "")), "subtheme": str(z.get("subtheme", "")),
		"difficulty": ZoneThemes.difficulty(z)}


func node_chosen(node: Dictionary, options: Array) -> void:
	log_event("node", {"kind": node.get("kind", ""), "options": options.map(func(n): return n.get("kind", ""))})


func reward_offered(options: Array, picks: int, healed: int, gold_won: int) -> void:
	log_event("reward_offered", {"options": options.map(item_info), "picks": picks,
		"healed": healed, "gold_won": gold_won})


func reward_taken(taken: Array, offered: Array) -> void:
	log_event("reward_taken", {"taken": taken.map(item_info), "skipped": offered.size() - taken.size(),
		"backpack": backpack_snapshot()})


func shop_entered(kind: String, stock: Array) -> void:
	log_event("shop_enter", {"shop": kind, "stock": stock.map(func(e): return item_info(e.item).merged({"price": e.price}))})


func shop_action(ev: String, data: Dictionary) -> void:
	log_event(ev, data)


func rest_chosen(option: String) -> void:
	log_event("rest", {"option": option})


# ---------------------------------------------------------------- luta

func fight_started(battle: Battle) -> void:
	_battle = battle
	_fight = {"turns": 0, "cards": 0, "correct": 0, "dealt": 0, "taken": 0, "blocked": 0,
		"hp_start": Game.player_hp, "min_hp": Game.player_hp, "energy_unused": 0, "ended": false}
	log_event("fight_start", {"kind": Game.current_node().get("kind", "") if Game.zone_map else "",
		"enemies": battle.enemies.map(func(e): return {"id": e.def.id, "hp": e.max_hp,
			"rank": e.rank_def.get("id", "")}),
		"deck": deck_snapshot(battle.draw_pile + battle.hand),
		"energy": Game.max_energy(), "combo_max": Game.max_combo(), "armor": Game.armor()})


## A tela mede quanto tempo a pessoa levou para responder (bots não passam por aqui).
func note_answer(ms: int) -> void:
	_pending_answer = {"answer_ms": ms}


## Antes de jogar a carta: o que a pergunta valia ANTES da resposta entrar no histórico.
func before_card(battle: Battle, card: Dictionary, question: Dictionary) -> Dictionary:
	return {"enemy_hp": battle.enemies.map(func(e): return e.hp), "hp": Game.player_hp,
		"block": battle.block, "energy": battle.energy, "combo": battle.combo,
		"q_tier": QuestionBank.tier(question) if not question.is_empty() else 0,
		"q_shift": QuestionBank.shift(card, question),
		"q_expected": snappedf(QuestionBank.expected_accuracy(question), 0.01) if not question.is_empty() else 0.0,
		"q_seen": QuestionStats.seen(question) if not question.is_empty() else 0}


func card_played(battle: Battle, card: Dictionary, target, question: Dictionary, correct: bool, before: Dictionary) -> void:
	if not enabled:
		return
	var dealt := 0
	for i in battle.enemies.size():
		dealt += maxi(0, before.enemy_hp[i] - maxi(battle.enemies[i].hp, 0))
	_fight.cards += 1
	_fight.correct += int(correct)
	_fight.dealt += dealt
	var data := {"turn": battle.turn, "card": card.id, "element": card.element, "element2": card.get("element2", ""),
		"card_tier": QuestionBank.card_tier(card), "cost": card.cost, "power": card.power,
		"target": target.def.id if target is Enemy else "self",
		"question": question.get("id", ""), "q_difficulty": int(question.get("difficulty", 0)),
		"q_tier": before.q_tier, "q_shift": before.q_shift, "q_expected": before.q_expected,
		"q_seen_before": before.q_seen, "correct": correct, "dealt": dealt,
		"mult": snappedf(float(battle.last_calc.get("mult", 1.0)), 0.01),
		"block_gained": maxi(0, battle.block - before.block), "healed": maxi(0, Game.player_hp - before.hp),
		"energy_before": before.energy, "energy_after": battle.energy,
		"combo_before": before.combo, "combo_after": battle.combo}
	data.merge(_pending_answer)
	_pending_answer = {}
	log_event("card", data)
	_check_end(battle)


func before_turn_end(battle: Battle) -> Dictionary:
	return {"hp": Game.player_hp, "block": battle.block, "energy": battle.energy, "hand": battle.hand.size(),
		"intents": battle.alive_enemies().map(func(e): return {"id": e.def.id, "move": e.intent.get("id", ""),
			"damage": battle.enemy_hit_damage(e, e.intent) if e.intent.has("attack") else 0,
			"hits": int(e.intent.get("hits", 1))})}


func turn_ended(battle: Battle, before: Dictionary) -> void:
	if not enabled:
		return
	var lost := maxi(0, before.hp - maxi(Game.player_hp, 0))
	_fight.turns += 1
	_fight.taken += lost
	_fight.energy_unused += before.energy
	_fight.min_hp = mini(_fight.min_hp, Game.player_hp)
	log_event("turn_end", {"turn": battle.turn - (0 if battle.state() != "ongoing" else 1),
		"energy_unused": before.energy, "cards_left": before.hand, "block_before": before.block,
		"intents": before.intents, "hp_lost": lost})
	_check_end(battle)


func _check_end(battle: Battle) -> void:
	if _fight.get("ended", true) or battle != _battle or battle.state() == "ongoing":
		return
	_fight.ended = true
	_fight.min_hp = mini(_fight.min_hp, Game.player_hp)
	log_event("fight_end", {"result": battle.state(), "turns": battle.turn, "cards": _fight.cards,
		"correct": _fight.correct, "dealt": _fight.dealt, "taken": _fight.taken,
		"hp_start": _fight.hp_start, "min_hp": maxi(_fight.min_hp, 0), "energy_unused": _fight.energy_unused,
		"status_damage": battle.status_damage.duplicate()})


# ---------------------------------------------------------------- retratos

func item_info(item: Item) -> Dictionary:
	if item == null:
		return {}
	var d := {"id": item.def.id, "rarity": item.rarity.get("id", ""), "kind": item.def.get("kind", "item"),
		"cards": item.cards.duplicate()}
	if not item.affixes.is_empty():
		d.affixes = item.affixes.map(func(a): return a.get("id", ""))
	if not item.gems.is_empty():
		d.gems = item.gems.map(func(g): return g.def.id)
	if item.sockets > 0:
		d.sockets = item.sockets
	if item.count > 1:
		d.count = item.count
	return d


func backpack_snapshot() -> Dictionary:
	return {"size": [Game.backpack.size.x, Game.backpack.size.y],
		"items": Game.backpack.items.map(func(i): return item_info(i).merged({"pos": [i.pos.x, i.pos.y]})),
		"floor": Game.floor_area.items.map(item_info)}


func deck_snapshot(cards: Array) -> Array:
	return cards.map(func(c): return {"id": c.id, "element": c.element, "tier": QuestionBank.card_tier(c),
		"cost": c.cost, "power": c.power, "damage": int(c.hit.get("damage", 0)),
		"block": int(c.hit.get("block", 0)), "source": c.source.def.id if c.source else ""})


## Quantas perguntas existem por tier em cada elemento, pelo tópico escolhido.
func questions_by_tier() -> Dictionary:
	var out := {}
	for element in Elements.ALL:
		var counts := [0, 0, 0, 0, 0]
		for q in QuestionBank.pool_for_element(element):
			counts[QuestionBank.tier(q) - 1] += 1
		out[element] = counts
	return out
