extends Node
## Simulação sem tela: joga runs inteiras pelo mapa para conferir regras e balanceamento.
## Rode a cena teste.tscn (F6) e veja a aba Saída.

## Runs por bot. Para medir com mais precisão, rode com: -- --runs=200
## Outras opções (depois de --): --bots=mat,jack (só esses) · --bots-only (pula os testes
## de regra) · --verbose (mostra luta por luta da primeira run) · --compare-builds (cada
## build inicial com a Bia).
const RUNS := 20
## Chance de acertar por tier efetivo da pergunta (QuestionBank.tier): um jogador que
## estuda acerta quase todas as fáceis e erra mais as difíceis.
const ACCURACY_BY_TIER := {1: 0.85, 2: 0.75, 3: 0.65, 4: 0.5, 5: 0.35}
const VERBOSE_RUNS := 1   # quantas runs mostrar luta por luta
## Arquétipos de jogador (sim_bots.gd): Randy, Fernando, Bia, Mat, Jack, Duda e Olga.
const SimBots = preload("res://sim_bots.gd")

var _stats := {}
var _bot                      # o bot da vez (sim_bots.gd)
var _start_build := ""        # build inicial das runs ("" = a do bot)
var _summary := []            # uma linha por bot, para a tabela do fim
var _accuracy := ACCURACY_BY_TIER   # chance de acerto por tier (--accuracy= troca)


func _ready() -> void:
	QuestionStats.persist = false   # respostas simuladas não entram no user://stats.json
	# PLAYTEST: o registro só grava os bots com -- --playtest, numa pasta separada
	Playtest.enabled = "--playtest" in OS.get_cmdline_user_args()   # PLAYTEST
	Playtest.dir = "user://playtest_bots/"         # PLAYTEST
	Profile.persist = false         # nem no perfil (builds desbloqueadas)
	Profile.reset()
	var args := OS.get_cmdline_user_args()
	print("Avisos: ", Registry.warnings)
	if not "--bots-only" in args:
		_check_question_rotation()
		_check_intents()
		_check_maps()

	var runs := RUNS
	var bots: Array = SimBots.BOTS.keys()
	for arg in args:
		if arg.begins_with("--runs="):
			runs = int(arg.get_slice("=", 1))
		elif arg.begins_with("--accuracy="):          # mesma chance em todos os tiers (ex.: 0.95)
			var a := float(arg.get_slice("=", 1))
			_accuracy = {1: a, 2: a, 3: a, 4: a, 5: a}
		elif arg == "--legacy-damage":                 # conta de dano até a 0.5.0 (multiplicava)
			Battle.legacy_multiply = true
		elif arg.begins_with("--bots="):
			bots = Array(arg.get_slice("=", 1).split(",")).filter(func(b): return SimBots.BOTS.has(b))
	print("\nAcerto por tier: %s" % [_accuracy])
	if "--compare-builds" in args:
		# cada build inicial com a Bia (foco nos 2 elementos que se ajudam do deck dela)
		for b in Registry.all("builds"):
			_start_build = b.id
			_simulate_profile("bia", runs)
		_start_build = ""
	else:
		for bot_id in bots:
			_simulate_profile(bot_id, runs)
	_print_summary()


func _simulate_profile(bot_id: String, runs: int) -> void:
	_stats = {"rests": 0, "shops": 0, "bought": 0, "rewards": 0, "lost": 0, "fights": 0,
		"below_half": 0, "below_quarter": 0, "answers": 0, "correct": 0, "status_damage": {},
		"cursed": 0, "items": 0, "zones": 0, "damage": 0, "elites": 0}
	Status.reactions = {}
	var deaths := {}      # "zona X" -> quantas runs morreram ali
	var wins := 0
	_bot = SimBots.create(bot_id, _stats, _accuracy)
	Playtest.bot = bot_id                          # PLAYTEST
	var started := Time.get_ticks_msec()
	for r in runs:
		var result := _simulate_run(r < VERBOSE_RUNS and "--verbose" in OS.get_cmdline_user_args())
		if result == "won":
			wins += 1
		else:
			var zone := result.get_slice(" andar", 0)
			deaths[zone] = deaths.get(zone, 0) + 1
		for item in Game.backpack.items:
			_stats.items += 1
			if item.affixes.any(func(a): return ItemFactory.points_of(a) < 0):
				_stats.cursed += 1
	var p := float(wins) / runs
	# faixa de 95% (intervalo de Wilson): onde a taxa real provavelmente está, com tão poucas
	# runs; funciona também com 0 ou todas as vitórias (3 de 3 dá 44% a 100%)
	var z := 1.96
	var center := (p + z * z / (2.0 * runs)) / (1.0 + z * z / runs)
	var margin := z * sqrt(p * (1.0 - p) / runs + z * z / (4.0 * runs * runs)) / (1.0 + z * z / runs)
	var early := 0
	for k in deaths:
		if k in ["zona 1", "zona 2"]:
			early += deaths[k]
	_summary.append({"name": _bot.display_name() + ((" · " + _start_build.get_slice(":", 1)) if _start_build != "" else ""),
		"win": roundi(p * 100), "low": maxi(0, roundi((center - margin) * 100)), "high": mini(100, roundi((center + margin) * 100)),
		"zones": float(_stats.zones) / runs, "early": roundi(100.0 * early / maxi(runs - wins, 1)),
		"status": 0, "secs": (Time.get_ticks_msec() - started) / 1000.0})
	print("\n== %s%s: %d runs, %d vitórias = %d%% (faixa %d%% a %d%%)" % [_bot.display_name(),
		(" · build " + _start_build.get_slice(":", 1)) if _start_build != "" else "", runs, wins,
		roundi(p * 100), maxi(0, roundi((center - margin) * 100)), mini(100, roundi((center + margin) * 100))])
	print("  acerto real %d%% · lutas %d · vida mínima < 50%% em %d%% das lutas, < 25%% em %d%%" % [
		roundi(100.0 * _stats.correct / maxi(_stats.answers, 1)), _stats.fights,
		roundi(100.0 * _stats.below_half / maxi(_stats.fights, 1)), roundi(100.0 * _stats.below_quarter / maxi(_stats.fights, 1))])
	print("  descansos %d · lojas %d · comprados %d · recompensas %d · não couberam %d · zonas por run %.1f" % [
		_stats.rests, _stats.shops, _stats.bought, _stats.rewards, _stats.lost, float(_stats.zones) / runs])
	var ef := maxi(int(_stats.get("early_fights", 0)), 1)
	print("  zonas 1-2, por luta: dano causado %.0f · dano tomado %.1f · turnos %.1f (%d lutas)" % [
		float(_stats.get("early_dealt", 0)) / ef, float(_stats.get("early_taken", 0)) / ef,
		float(_stats.get("early_turns", 0)) / ef, ef])
	print("  itens amaldiçoados na mochila final: %d de %d · elites enfrentadas por run: %.1f" % [
		_stats.cursed, _stats.items, float(_stats.elites) / runs])
	var keys := deaths.keys()
	keys.sort()
	print("  mortes: %s" % ", ".join(keys.map(func(k): return "%s: %d" % [k, deaths[k]])))
	var from_status := 0
	for id in _stats.status_damage:
		from_status += _stats.status_damage[id]
	print("  dano de status: %d%% do dano nos inimigos (%s)" % [
		roundi(100.0 * from_status / maxi(_stats.damage, 1)), _top(_stats.status_damage, 8)])
	_summary[-1].status = roundi(100.0 * from_status / maxi(_stats.damage, 1))
	if not _bot.focus.is_empty():
		print("  foco da build: %s (última run)" % "+".join(_bot.focus))
	print("  fusões e cancelamentos (stacks): %s" % _top(Status.reactions, 10))


## Tabela final: um bot por linha, para comparar os arquétipos.
func _print_summary() -> void:
	if _summary.size() < 2:
		return
	print("\n== Comparação dos bots (acerto por tier: %s)" % [_accuracy])
	print("  %-30s %8s %12s %6s %12s %7s %7s" % ["bot", "vitória", "faixa", "zonas", "mortes z1-2", "status", "tempo"])
	for row in _summary:
		print("  %-30s %7d%% %5d%%–%3d%% %6.1f %11d%% %6d%% %6.0fs" % [row.name, row.win, row.low, row.high,
			row.zones, row.early, row.status, row.secs])


## "a 30, b 12, ..." com as maiores primeiro, sem o "base:".
func _top(counts: Dictionary, n: int) -> String:
	var keys := counts.keys()
	keys.sort_custom(func(x, y): return counts[x] > counts[y])
	var parts := []
	for k in keys.slice(0, n):
		parts.append("%s %d" % [str(k).replace("base:", ""), counts[k]])
	return ", ".join(parts) if not parts.is_empty() else "nenhum"


## Intenções sem repetição excessiva.
func _check_intents() -> void:
	var slime := Enemy.new(Registry.get_def("enemies", "base:ink_slime"))
	var seq := []
	for i in 200:
		slime.choose_intent()
		seq.append(slime.intent.id)
	var s := "-".join(seq)
	print("Slime abre com spit? ", seq[0] == "spit", " | spit×3? ", s.contains("spit-spit-spit"),
		" | shell×2? ", s.contains("shell-shell"))


## Regras dos mapas: 1 a 3 ligações por nó, só para colunas vizinhas, sem linhas
## cruzando, todo nó alcançável, camadas com 3+ nós. E como são os encontros gerados.
## Rotação de perguntas: sem repetir na run enquanto houver nova, e preferindo
## as menos vistas no histórico (QuestionStats, aqui só na memória).
func _check_question_rotation() -> void:
	var problems := []
	for element in Elements.ALL:
		var pool := QuestionBank.pool_for_element(element)
		if pool.size() < 2:
			continue
		var asked := {}
		for i in pool.size():
			var q := QuestionBank.pick(element, 2, asked)
			if asked.has(q.id):
				problems.append("%s: repetiu %s antes de esgotar (%d de %d)" % [element, q.id, i, pool.size()])
				break
			asked[q.id] = i
		# esgotou: a próxima vem da metade que saiu há mais tempo
		var again := QuestionBank.pick(element, 2, asked)
		if asked.get(again.id, 0) >= ceili(pool.size() / 2.0):
			problems.append("%s: repetiu uma recente (%s)" % [element, again.id])

		# histórico: todas vistas menos uma -> numa run nova, a que falta sai primeiro
		QuestionStats.reset()
		var unseen: Dictionary = pool.pick_random()
		for q in pool:
			if q != unseen:
				QuestionStats.record(q, true)
		var first := QuestionBank.pick(element, QuestionBank.tier(unseen), {})
		if first.id != unseen.id:
			problems.append("%s: não preferiu a pergunta nunca vista" % element)
	QuestionStats.reset()
	print("Rotação de perguntas: ", "ok" if problems.is_empty() else problems)
	_check_tier_shift()
	_check_personal_difficulty()
	_check_max_hp_sync()
	_check_stored_gems()
	_check_expansion_and_gem_removal()
	_check_coin_items()
	_check_floating_rewards()
	_check_wuxing_items()
	_check_requirements()
	_check_card_effects()
	_check_status_engine()
	_check_elemental_statuses()
	_check_element_buffs()
	_check_item_budget()
	_check_tag_affinity()
	_check_enemy_ranks()
	_check_relics()
	_check_exotics_and_shops()
	_check_builds()
	_check_item_images()
	_check_run_save()
	_check_enemy_drops()
	_check_stats()
	_check_zone_themes()
	_check_multi_element()
	_check_shop_robbery()
	_check_pact()
	_check_sound()


## Pacto de Punição (New Game+): valida os 8 modificadores, clean/total_heat,
## Prova Difícil (sem bônus de +15%), Correção Severa, Consequências Duradouras
## (incl. dano negativo intacto e descanso sem redução dupla), Menos Escolha, save e perfil.
func _check_pact() -> void:
	var problems := []
	if Pact.CONDITIONS.size() != 8 or Pact.max_heat() != 25:
		problems.append("condições=%d max_heat=%d" % [Pact.CONDITIONS.size(), Pact.max_heat()])
	var dirty := {"hard_labor": 99, "exam_timer": -1, "bogus": 3, "less_choice": 2}
	var cleaned := Pact.clean(dirty)
	if cleaned != {"hard_labor": 3, "less_choice": 1} or Pact.total_heat(cleaned) != 5:
		problems.append("clean/heat inválido: %s -> %d" % [cleaned, Pact.total_heat(cleaned)])
	if not is_equal_approx(Pact.enemy_damage_mult({"hard_labor": 2}), 1.3):
		problems.append("hard_labor mult inválido")
	if not is_equal_approx(Pact.enemy_hp_mult({"calisthenics": 3}), 1.45):
		problems.append("calisthenics mult inválido")
	if not is_equal_approx(Pact.heal_mult({"lasting_consequences": 3}), 0.25):
		problems.append("lasting_consequences min inválido")
	if not is_equal_approx(Pact.shop_price_mult({"convenience_fee": 2}), 1.7):
		problems.append("convenience_fee mult inválido")
	if Pact.question_time_limit({}) != 0.0 or Pact.question_time_limit({"exam_timer": 1}) != 20.0 or Pact.question_time_limit({"exam_timer": 2}) != 12.0:
		problems.append("exam_timer limites inválidos")
	if Pact.wrong_answer_damage({"strict_grading": 2}) != 6 or Pact.reward_option_penalty({"less_choice": 1}) != 1:
		problems.append("strict_grading/less_choice inválidos")

	# Prova Difícil: sobe o tier pedido sem dar bônus de +15%
	var fake_card := {"id": "base:blade", "element": "metal", "cost": 0, "target": "enemy",
		"hit": {"damage": 10}, "miss": {"damage": 0}, "power": 0.0, "tier": 0,
		"skills": [], "source": null, "wuxing": []}
	var q_t2 := {"id": "q:pact_t2", "difficulty": 2, "question": "?", "options": ["a", "b"], "answer": 0}
	if QuestionBank.card_tier(fake_card, 1) != 2 or QuestionBank.shift(fake_card, q_t2, 1) != 0:
		problems.append("hard_exam shift inválido: tier=%d shift=%d" % [QuestionBank.card_tier(fake_card, 1), QuestionBank.shift(fake_card, q_t2, 1)])
	if QuestionBank.shift(fake_card, q_t2, 0) != 1:
		problems.append("shift base alterado")

	# Run com pacto: inimigos, preços, cura (e dano negativo intacto), descanso sem redução dupla
	var test_pact := {"hard_labor": 2, "calisthenics": 2, "lasting_consequences": 2,
		"convenience_fee": 1, "hard_exam": 1, "strict_grading": 2, "less_choice": 1}
	Game.new_run("", test_pact)
	if Game.heat() != 15:
		problems.append("Game.heat() esperado 15, obteve %d" % Game.heat())
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	var scaled := Game.enemy_scale()
	var base_run := Encounters.scale("fight", int(Game.current_zone().get("level", 1)))
	var z_mult := ZoneThemes.difficulty(Game.current_zone())
	if not is_equal_approx(scaled.hp, base_run.hp * z_mult * 1.3) or not is_equal_approx(scaled.damage, base_run.damage * z_mult * 1.3):
		problems.append("enemy_scale não aplicou pacto: hp=%f dmg=%f" % [scaled.hp, scaled.damage])
	if not is_equal_approx(Game.shop_price_mult(), 1.35):
		problems.append("shop_price_mult inválido: %f" % Game.shop_price_mult())

	Game.player_hp = 20
	Game.heal(20)
	if Game.player_hp != 30:
		problems.append("heal(20) com -50%% deveria curar 10 -> hp=%d" % Game.player_hp)
	Game.heal(-3)
	if Game.player_hp != 27:
		problems.append("heal(-3) não deveria ser reduzido -> hp=%d" % Game.player_hp)
	var rest_node := Game.current_node()
	rest_node["kind"] = "rest"
	rest_node["done"] = false
	var expected_rest := Game.rest_heal_amount()
	var hp_before_rest := Game.player_hp
	Game.rest("heal")
	if Game.player_hp - hp_before_rest != mini(expected_rest, Game.max_hp() - hp_before_rest):
		problems.append("descanso aplicou redução dupla: esperado +%d, real +%d" % [expected_rest, Game.player_hp - hp_before_rest])

	# Correção Severa na batalha
	var b := Battle.new({"enemies": ["base:empty_armor"], "kind": "fight"}, Game.backpack, scaled)
	var e: Enemy = b.enemies[0]
	b.hand.append(fake_card)
	var hp_pre_miss := Game.player_hp
	b.play(fake_card, e, q_t2, false)
	if hp_pre_miss - Game.player_hp != 6:
		problems.append("strict_grading deveria tirar 6 de vida, tirou %d" % (hp_pre_miss - Game.player_hp))

	# Menos Escolha na recompensa (3 -> 2)
	rest_node["kind"] = "fight"
	rest_node["encounter"] = {"enemies": ["base:empty_armor"], "kind": "fight"}
	Game.finish_fight()
	if Game.pending_reward.get("options", []).size() != 2:
		problems.append("less_choice deveria deixar 2 opções, deixou %d" % Game.pending_reward.get("options", []).size())

	# Round-trip de save/load
	var saved := Game.to_save()
	Game.new_run()
	if not Game.from_save(saved) or Game.pact != test_pact or Game.heat() != 15:
		problems.append("RunSave perdeu pacto: %s heat=%d" % [Game.pact, Game.heat()])

	# Perfil record_heat
	Profile.reset()
	Profile.record_heat(0)
	if Profile.stat("best_heat") != 0 or Profile.stat("heat_wins") != 0:
		problems.append("record_heat(0) não deveria gravar")
	Profile.record_heat(7)
	Profile.record_heat(3)
	if Profile.stat("best_heat") != 7 or Profile.stat("heat_wins") != 2:
		problems.append("record_heat errado: best=%d wins=%d" % [Profile.stat("best_heat"), Profile.stat("heat_wins")])

	Game.new_run()
	Profile.reset()
	print("Pacto de Punição (NG+): ", "ok" if problems.is_empty() else problems)


## Roubo da loja: Mercador e Guarda da Guilda nunca saem em lutas comuns, Cartaz de Procurado
## nunca cai como relíquia aleatória, encher a mochila não perde item, preços/serviços/emboscada
## escalam com shops_robbed e tudo sobrevive ao salvar/continuar.
func _check_shop_robbery() -> void:
	var problems := []
	if Registry.get_def("enemies", "base:shopkeeper").is_empty() or Registry.get_def("enemies", "base:guild_guard").is_empty():
		problems.append("inimigos base:shopkeeper / base:guild_guard ausentes")
	for i in 100:
		for kind in ["fight", "elite", "boss"]:
			var enc := Encounters.generate(kind, Elements.ALL, 5)
			for eid in enc.get("enemies", []):
				if eid in ["base:shopkeeper", "base:guild_guard"]:
					problems.append("%s apareceu em encontro comum %s" % [eid, kind])
	for i in 100:
		var relic := ItemFactory.random_relic()
		if relic and relic.def.id == Game.WANTED_POSTER:
			problems.append("wanted_poster caiu em random_relic()")

	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	var shop_node := Game.current_node()
	shop_node["kind"] = "shop"
	shop_node["shop_type"] = "mixed"
	shop_node.erase("stock")
	shop_node.erase("shop_area")
	shop_node["encounter"] = {}
	var base_stock: Array = Game.shop_stock().duplicate(true)
	if not Game.start_shop_robbery():
		problems.append("start_shop_robbery falhou na 1a loja")
	if not Game.is_shop_fight() or Game.resume_scene() != "res://ui/battle/battle_screen.tscn":
		problems.append("resume_scene durante roubo: %s" % Game.resume_scene())
	if Game.next_encounter().get("enemies", []) != ["base:shopkeeper"]:
		problems.append("1o roubo deveria trazer apenas shopkeeper: %s" % [Game.next_encounter().get("enemies", [])])

	# Enche a mochila inteira para testar o deslocamento seguro do Cartaz de Procurado
	Game.backpack.items.clear()
	for y in Game.backpack.size.y:
		for x in Game.backpack.size.x:
			var filler := ItemFactory.create("base:topaz", 0)
			Game.backpack.place(filler, Vector2i(x, y))
	var items_before := Game.backpack.items.size()
	var res := Game.finish_fight()
	if not res.get("robbery", false) or Game.shops_robbed != 1:
		problems.append("finish_fight pos-roubo invalido: %s shops_robbed=%d" % [res, Game.shops_robbed])
	if int(res.get("stolen", 0)) <= 0 or int(res.get("gold", 0)) < 40:
		problems.append("saque inesperado: %s" % [res])
	var posters := Game.backpack.items.filter(func(it): return it.def.id == Game.WANTED_POSTER)
	if posters.size() != 1 or not posters[0].is_locked():
		problems.append("wanted_poster nao entrou preso na mochila")
	if Game.backpack.items.size() != items_before:
		problems.append("mochila perdeu/duplicou contagem: %d -> %d" % [items_before, Game.backpack.items.size()])
	if not Game.floor_area.items.any(func(it): return it.def.id == "base:topaz"):
		problems.append("item deslocado nao caiu no chao")
	if Game.sell_item(posters[0]):
		problems.append("permitiu vender wanted_poster")

	# 2a loja: servicos bloqueados, preco maior, guarda junto no 2o roubo e banimento depois
	shop_node.erase("stock")
	shop_node.erase("shop_area")
	shop_node["robbed"] = false
	shop_node["encounter"] = {}
	Game.player_hp = 10
	Game.add_gold(500)
	if not Game.shop_services_blocked() or Game.buy_heal() or Game.buy_expansion():
		problems.append("servicos nao foram bloqueados apos 1o roubo")
	var inflated_stock := Game.shop_stock()
	if inflated_stock.is_empty():
		problems.append("2a loja veio sem estoque")
	else:
		var expected_price := roundi(Shop.price_of(inflated_stock[0].item) * Game.ROBBED_PRICE_MULT)
		if inflated_stock[0].price != expected_price:
			problems.append("preco inflado %d (esperado %d)" % [inflated_stock[0].price, expected_price])
	Game.start_shop_robbery()
	if Game.next_encounter().get("enemies", []) != ["base:shopkeeper", "base:guild_guard"]:
		problems.append("2o roubo deveria trazer shopkeeper + guild_guard: %s" % [Game.next_encounter().get("enemies", [])])
	var res2 := Game.finish_fight()
	if Game.shops_robbed != 2 or not Game.is_shop_banned() or not res2.get("banned", false):
		problems.append("2o roubo nao baniu lojas: shops_robbed=%d banned=%s" % [Game.shops_robbed, Game.is_shop_banned()])

	# RunSave preserva shops_robbed e wanted_poster preso
	var saved := Game.to_save()
	Game.new_run()
	if not Game.from_save(saved) or Game.shops_robbed != 2 or not Game.is_shop_banned():
		problems.append("RunSave nao preservou shops_robbed=%d" % Game.shops_robbed)
	if not Game.backpack.items.any(func(it): return it.def.id == Game.WANTED_POSTER and it.is_locked()):
		problems.append("RunSave nao preservou wanted_poster preso")
	Game.new_run()
	print("Roubo da loja: ", "ok" if problems.is_empty() else problems)


## Sons: todo evento e trilha do audio.json abre um arquivo; os eventos usados pelas telas existem.
func _check_sound() -> void:
	var problems := []
	var used := ["ui_click", "pause_open", "pause_close", "map_choose", "card_pick", "question_open",
		"answer_correct", "answer_wrong", "hit_enemy", "player_hurt", "block_gain", "block_absorb",
		"enemy_defeated", "battle_won", "battle_lost", "run_won", "error", "item_pick", "item_drop",
		"item_rotate", "buy", "sell", "reward_confirm", "rest"]
	for e in used:
		if not e in Sound.events():
			problems.append("evento sem som: %s" % e)
	for e in Sound.events():
		if Sound._stream(Sound.path_of(e)) == null:
			problems.append("som não abre: %s" % e)
	for t in ["menu", "battle", "boss", "victory"]:
		if not t in Sound.tracks():
			problems.append("trilha que falta: %s" % t)
	for t in Sound.tracks():
		for path in Sound._music[t]:
			if Sound._stream(path) == null:
				problems.append("música não abre: %s" % path.get_file())
	print("Sons: ", "ok" if problems.is_empty() else problems)
	print("  %d eventos, %d trilhas" % [Sound.events().size(), Sound.tracks().size()])


## Cartas multielementais: dano separado por elemento (cada um com o Wu Xing dele),
## pergunta de qualquer um dos dois, ciclo de geração e Wu Xing de itens com os dois,
## estatística dividida e presença no loot.
func _check_multi_element() -> void:
	var problems := []
	var flame := Registry.get_def("cards", "base:flame_cut")
	if Elements.of_card(flame) != ["metal", "fire"]:
		problems.append("Corte Flamejante: %s" % [Elements.of_card(flame)])
	Game.new_run()
	var battle := Battle.new({"enemies": ["base:thorn_wolf"], "kind": "fight"}, Game.backpack)
	var wolf: Enemy = battle.enemies[0]                      # Madeira: Metal ×2, Fogo ×1,25
	var src: Item = Game.backpack.items[0]
	var card := {"id": "base:flame_cut", "element": "metal", "element2": "fire", "cost": 0, "target": "enemy",
		"hit": {"damage": 5, "damage2": 4}, "miss": {"damage": 5, "damage2": 4}, "power": 0.0, "tier": 0,
		"skills": [], "source": src, "wuxing": []}
	battle.hand.append(card)
	wolf.block = 0
	var hp := wolf.hp
	battle.play(card, wolf, {}, false)
	var expected := roundi(5 * 2.0 + 4 * Elements.damage_multiplier("fire", "wood"))
	var calc_multi: Dictionary = battle.damage_calc(card, wolf, card.hit, true, 0, true)
	var parts_multi: Array = calc_multi.get("part_hits", [])
	if parts_multi.size() != 2 or int(parts_multi[0]) + int(parts_multi[1]) != expected:
		problems.append("part_hits multielemental: %s (esperado soma %d)" % [parts_multi, expected])
	if hp - wolf.hp != expected:
		problems.append("dano %d (esperado %d: Metal ×2 + Fogo ×%.2f)" % [hp - wolf.hp, expected, Elements.damage_multiplier("fire", "wood")])
	if Game.run_stats.get("damage_dealt:metal", 0) != 10 or Game.run_stats.get("damage_dealt:fire", 0) != expected - 10:
		problems.append("dano por elemento: metal %s, fogo %s" % [Game.run_stats.get("damage_dealt:metal"), Game.run_stats.get("damage_dealt:fire")])
	if Game.run_stats.get("cards", 0) != 1 or Game.run_stats.get("cards:metal", 0) != 1 or Game.run_stats.get("cards:fire", 0) != 1:
		problems.append("cartas: %s" % Game.run_stats)
	# ciclo: depois de um acerto com Água, Madeira é gerada; depois da multielemental, os dois contam
	battle.last_elements = ["earth"]                         # Terra gera Metal
	if not battle.generates(card):
		problems.append("Terra não gerou o Metal da carta")
	battle.last_elements = ["wood"]                          # Madeira gera Fogo (o element2)
	if not battle.generates(card):
		problems.append("Madeira não gerou o Fogo da carta")
	battle.hand.append(card)
	battle.play(card, wolf, {}, true)
	if battle.last_elements != ["metal", "fire"]:
		problems.append("último acerto: %s" % [battle.last_elements])
	# pergunta: sai dos dois elementos
	var seen := {}
	for i in 60:
		battle.pick_question(card)
		seen[battle.question_element] = true
	if seen.keys().size() != 2:
		problems.append("perguntas só de %s" % [seen.keys()])
	# itens: elementos e Wu Xing com os dois
	var item := ItemFactory.plain("base:dagger")
	item.cards = ["base:flame_cut"]
	if not ("metal" in item.elements() and "fire" in item.elements()):
		problems.append("item com a carta não tem os dois elementos: %s" % [item.elements()])
	if Deck.wuxing_delta("fire", ["wood"]) + Deck.wuxing_delta("metal", ["wood"]) != 1:
		problems.append("Wu Xing do vizinho de Madeira")
	if not Deck.effect_text(Registry.get_def("cards", "base:flame_cut")).contains(Elements.display("fire")):
		problems.append("texto sem o segundo elemento: %s" % Deck.effect_text(Registry.get_def("cards", "base:flame_cut")))
	# loot: aparecem, mas não dominam
	var multi := 0
	var with_cards := 0
	for i in 1500:
		var loot := ItemFactory.random_loot()
		if loot and not loot.cards.is_empty():
			with_cards += 1
			if loot.cards.any(func(c): return Elements.of_card(Registry.get_def("cards", c)).size() > 1):
				multi += 1
	Game.new_run()
	print("Cartas multielementais: ", "ok" if problems.is_empty() else problems)
	print("  itens com carta multielemental no loot: %d%% (%d de %d)" % [roundi(100.0 * multi / maxi(1, with_cards)), multi, with_cards])


## Temas de zona: frequência, elementos por tema, subtema com tags e chefe fixo,
## dificuldade, status nos ataques e recompensa proporcional.
func _check_zone_themes() -> void:
	var problems := []
	var counts := {}
	var zones := []
	for run in 60:
		var world := WorldMap.new(Game.ZONES_PER_RUN, Game.BOSS_EVERY, Game.WORLD_COLUMNS)
		for layer in world.layers:
			for z in layer:
				zones.append(z)
				counts[z.theme] = int(counts.get(z.theme, 0)) + 1
	var total := zones.size()
	var normal: float = 100.0 * counts.get("base:normal", 0) / total
	if normal < 22 or normal > 38:
		problems.append("zona Normal em %d%% (esperado ~30%%)" % normal)
	for z in zones:
		match z.theme:
			"base:poison":
				if z.subtheme == "" and not (z.elements == ["wood"] or z.elements == ["wood", "water"]):
					problems.append("Veneno com %s" % [z.elements])
			"base:chaos":
				if z.subtheme == "" and z.elements.size() != 5:
					problems.append("Caos com %s" % [z.elements])
			"base:fury":
				if z.level < 2:
					problems.append("Fúria no nível 1")
				if z.subtheme == "" and z.elements.size() != 1:
					problems.append("Fúria com %s" % [z.elements])
			"base:normal":
				if z.subtheme == "" and z.elements.size() != 2:
					problems.append("Normal com %s" % [z.elements])
		if z.subtheme == "base:golems" and (z.elements != ["earth"] or not z.theme in ["base:normal", "base:fury"]):
			problems.append("Golens com %s no tema %s" % [z.elements, z.theme])
		if z.subtheme == "blackout:ben10_zone" and z.end != "boss":
			problems.append("Ben 10 numa zona que não é de chefe")
	# subtema: só inimigos com a tag, chefe fixo
	for sub in [{"id": "base:golems", "tag": "golem", "boss": "base:stone_colossus"},
			{"id": "blackout:ben10_zone", "tag": "blackout:ben10", "boss": "blackout:vilgax"}]:
		if Registry.get_def("zone_themes", sub.id).is_empty():
			continue
		var found := zones.filter(func(z): return z.subtheme == sub.id and z.end == "boss")
		if found.is_empty():
			problems.append("subtema %s nunca saiu numa zona de chefe em 60 runs" % sub.id)
			continue
		var zone: Dictionary = found[0]
		if zone.get("boss_enemy", "") != sub.boss:
			problems.append("%s sem o chefe fixo: %s" % [sub.id, zone.get("boss_enemy")])
		var zmap := ZoneMap.new(zone, Game.ZONE_FLOORS, Game.ZONE_COLUMNS)
		var last: Dictionary = zmap.layers.back()[0]
		if not sub.boss in last.encounter.get("enemies", []):
			problems.append("%s: chefe do mapa %s" % [sub.id, last.encounter.get("enemies")])
		var untagged := 0
		for zl in zmap.layers:
			for n in zl:
				if n.kind == "fight":
					for id in n.encounter.enemies:
						if not sub.tag in Registry.get_def("enemies", id).get("tags", []):
							untagged += 1
		if untagged > 0:
			problems.append("%s: %d inimigos sem a tag nas lutas" % [sub.id, untagged])
	# dificuldade, status no ataque e recompensa
	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	Game.current_zone().theme = "base:normal"
	Game.current_zone().subtheme = ""
	var base_scale := Game.enemy_scale()
	Game.current_zone().theme = "base:fury"
	Game.current_zone().subtheme = ""
	var fury := Game.enemy_scale()
	if not is_equal_approx(fury.hp, base_scale.hp * 1.3):
		problems.append("Fúria: vida ×%f" % (fury.hp / base_scale.hp))
	var reward := ZoneThemes.reward(Game.current_zone())
	if not is_equal_approx(reward.gold, 1.3) or reward.tier_bonus != 1:
		problems.append("recompensa da Fúria: %s" % reward)
	Game.current_zone().theme = "base:poison"
	var battle := Battle.new({"enemies": ["base:empty_armor"], "kind": "fight"}, Game.backpack, Game.enemy_scale())
	var a: Enemy = battle.enemies[0]
	a.intent = {"id": "hit", "attack": 3}
	battle.player_status = {}
	battle._enemy_act(a)
	if Status.amount(battle.player_status, "poison") < 1:
		problems.append("ataque na zona de Veneno não envenenou: %s" % battle.player_status)
	if ItemFactory.theme_mult(["poison"]) < 2.0:
		problems.append("loot da zona de Veneno não puxa veneno: %f" % ItemFactory.theme_mult(["poison"]))
	# validação
	var before := Registry.warnings.size()
	if Registry._zone_elements_ok({"mode": "main", "main": ["luz"]}) or Registry._zone_elements_ok({"mode": "x"}) \
			or not Registry._zone_elements_ok({"mode": "main", "main": ["fire"], "partner": {"any": 1}}):
		problems.append("validação de elements")
	Registry.warnings.resize(before)
	Game.new_run()
	var shown := []
	for t in counts:
		shown.append("%s %d%%" % [t.get_slice(":", 1), roundi(100.0 * counts[t] / total)])
	print("Temas de zona: ", "ok" if problems.is_empty() else problems)
	print("  em 60 runs: ", ", ".join(shown))


## Estatísticas: a luta conta cartas, perguntas, dano (por elemento), dano por turno,
## dano tomado e bloqueio; o fim da luta passa para o perfil uma vez só; o save guarda.
func _check_stats() -> void:
	var problems := []
	Profile.reset()
	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	var battle := Battle.new({"enemies": ["base:empty_armor"], "kind": "fight"}, Game.backpack)
	var a: Enemy = battle.enemies[0]
	var src: Item = Game.backpack.items[0]
	var card := {"id": "base:blade", "element": "metal", "cost": 0, "target": "enemy",
		"hit": {"damage": 10, "block": 4}, "miss": {"damage": 10, "block": 4}, "power": 0.0, "tier": 0,
		"skills": [], "source": src, "wuxing": []}
	battle.hand.append(card)
	var hp_before := a.hp
	battle.play(card, a, {"id": "q:teste", "question": "?", "options": ["a", "b"], "answer": 0}, true)
	var dealt := hp_before - a.hp
	var rs := Game.run_stats
	if rs.get("cards", 0) != 1 or rs.get("cards:metal", 0) != 1:
		problems.append("cartas: %s" % rs)
	if rs.get("questions:metal", 0) != 1 or rs.get("correct:metal", 0) != 1:
		problems.append("perguntas por elemento: %s" % rs)
	if dealt <= 0 or rs.get("damage_dealt:metal", 0) != dealt or rs.get("damage_dealt", 0) != dealt:
		problems.append("dano da carta %d, contado %s" % [dealt, rs.get("damage_dealt:metal")])
	if rs.get("block_gained", 0) != battle.block:
		problems.append("bloqueio ganho %s, tem %d" % [rs.get("block_gained"), battle.block])
	# golpe do inimigo: parte no bloqueio, parte na vida
	var block_now := battle.block
	var hp_now := Game.player_hp
	a.intent = {"id": "hit", "attack": block_now + 7}
	battle._enemy_act(a)
	var taken := hp_now - Game.player_hp
	if rs.get("block_used", 0) != block_now or rs.get("damage_taken", 0) != taken or taken <= 0:
		problems.append("golpe: usado %s (bloqueio %d), tomado %s (vida -%d)" % [rs.get("block_used"), block_now, rs.get("damage_taken"), taken])
	# dano por turno: Queimadura conta como Fogo, fusão como "fusion"
	a.status = {"base:burn": 3}
	var hp_dot := a.hp
	battle._enemy_status_moment(a, "turn_start")
	battle._enemy_status_moment(a, "turn_end")
	var burn := hp_dot - a.hp
	if burn <= 0 or rs.get("dot:fire", 0) != burn or rs.get("dot", 0) != burn:
		problems.append("Queimadura tirou %d, contado %s" % [burn, rs.get("dot:fire")])
	if rs.get("damage_dealt", 0) != dealt + burn:
		problems.append("dano total %s (esperado %d)" % [rs.get("damage_dealt"), dealt + burn])
	if Battle._status_element("base:ember") != "fusion":
		problems.append("fusão sem o grupo fusion")
	# fim da luta: vai para o perfil, uma vez só
	var snapshot: Dictionary = rs.duplicate()
	Game.finish_fight()
	Game.finish_fight()
	var p := Profile.all_stats()
	for k in snapshot:
		if p.get(k, 0) != snapshot[k]:
			problems.append("perfil %s = %s (run %s)" % [k, p.get(k), snapshot[k]])
	# save: os contadores da run voltam
	var in_fight: Array = Game.next_encounter().get("enemies", [])
	for k in Game.run_stats:
		if k.begins_with("kills:") and not k.substr(6) in in_fight:
			problems.append("contou %s, que não estava no encontro %s" % [k, in_fight])
	var data := Game.to_save()
	var before_save: Dictionary = Game.run_stats.duplicate()
	Game.new_run()
	Game.from_save(data)
	if Game.run_stats != before_save:
		problems.append("save não guardou as estatísticas")
	Game.confirm_rewards()
	Profile.reset()
	Game.new_run()
	print("Estatísticas: ", "ok" if problems.is_empty() else problems)


## "drops_from": o item só cai do inimigo dele, sempre, e uma vez só (se já tem, não cai).
## Usa um item de teste ligado a um chefe do jogo base, para não depender de mods.
func _check_enemy_drops() -> void:
	var problems := []
	var boss := "base:magma_titan"
	var def := {"id": "t:boss_drop", "shape": [[0, 0]], "rarity": "base:exotic", "drops_from": [boss], "_pack": "t"}
	Registry.content.items[def.id] = def
	Game.new_run()
	for i in 600:                                 # nunca no sorteio comum nem na loja
		var loot := ItemFactory.random_loot()
		if loot and loot.def.id == def.id:
			problems.append("caiu no sorteio comum")
			break
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	Game.current_node()["kind"] = "boss"
	Game.current_node()["encounter"] = {"id": "t:enc", "enemies": [boss]}
	Game.finish_fight()
	var on_floor := Game.floor_area.items.filter(func(i): return i.def.id == def.id)
	if on_floor.size() != 1:
		problems.append("vencer o chefe deu %d cópias" % on_floor.size())
	Game.confirm_rewards()
	if not on_floor.is_empty():
		Game.floor_area.remove(on_floor[0])
		Game.backpack.auto_place(on_floor[0])
	Game.finish_fight()                           # de novo, já tendo o item
	if Game.floor_area.items.any(func(i): return i.def.id == def.id):
		problems.append("caiu de novo já tendo o item")
	Game.current_node()["encounter"] = {"id": "t:enc2", "enemies": ["base:ancient_treant"]}
	Game.backpack.remove(on_floor[0] if not on_floor.is_empty() else null)
	Game.clear_floor()
	Game.finish_fight()                           # outro chefe: não cai
	if Game.floor_area.items.any(func(i): return i.def.id == def.id):
		problems.append("caiu de outro inimigo")
	var omni := Registry.get_def("items", "blackout:omnitrix")
	if not omni.is_empty() and omni.get("drops_from", []) != ["blackout:vilgax"]:
		problems.append("Omnitrix sem drops_from do Vilgax: %s" % [omni.get("drops_from")])
	var bad := {"id": "t:bad_drop", "drops_from": ["t:ninguem"]}
	var before := Registry.warnings.size()
	Registry._check_drops_from(bad)
	if bad.has("drops_from") or Registry.warnings.size() != before + 1:
		problems.append("inimigo inexistente em drops_from sem aviso")
	Registry.warnings.resize(before)
	Registry.content.items.erase(def.id)
	Game.confirm_rewards()
	Game.new_run()
	print("Itens de inimigo (drops_from): ", "ok" if problems.is_empty() else problems)


## Salvar e continuar: a run passa por to_save -> bytes (como no arquivo) -> from_save
## e volta igual, com os mesmos itens no mesmo lugar e as referências inteiras.
func _check_run_save() -> void:
	var problems := []
	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	var fight: Dictionary = Game.zone_map.available().filter(func(n): return n.kind == "fight")[0]
	Game.choose_node(fight)
	Game.player_hp = 17
	Game.bonus_max_hp = 4
	Game.sync_max_hp()
	for it in Game.backpack.items:              # giro que não tira o item do lugar (quadrado)
		if it.def.id == "base:rune_stone":
			it.rotate()
	Game.backpack.size += Vector2i(1, 0)
	Game.backpack_expansions = 1
	var holder: Item = null                    # um item com socket, com uma gema encaixada
	for it in Game.backpack.items:
		if it.sockets > 0:
			holder = it
	if holder == null:
		holder = Game.backpack.items[0]
		holder.sockets = 1
	var gem := ItemFactory.plain("base:ruby")
	holder.gems.append(gem)
	Game.mark_asked("q1")
	Game.finish_fight()                         # recompensa em aberto, moedas no chão
	var options: Array = Game.pending_reward.options
	Game.take_option(options[0])
	var placed := false                         # a opção escolhida vai para a mochila
	for y in Game.backpack.size.y:
		for x in Game.backpack.size.x:
			if not placed and Game.backpack.place(options[0], Vector2i(x, y)):
				placed = true
	Game.offer_area.remove(options[0])
	Game.sync_max_hp()
	var before := Game.to_save()
	var bytes := var_to_bytes(before)
	var hp := Game.player_hp
	var max_hp := Game.max_hp()
	var bag_ids := Game.backpack.items.map(func(i): return [i.def.id, i.pos, i.shape, i.turns, i.rarity.get("id"), i.cards])
	var floor_ids := Game.floor_area.items.map(func(i): return [i.def.id, i.count, i.floor_pos])
	var world_path := Game.world.path.map(func(n): return [n.layer, n.col])
	var zone_cur := [Game.current_node().layer, Game.current_node().col]
	var shop_node := {}                          # loja com estoque: o estoque volta como itens
	for layer in Game.zone_map.layers:
		for n in layer:
			if n.kind == "shop" and shop_node.is_empty():
				shop_node = n
	if not shop_node.is_empty():
		shop_node["stock"] = Shop.make_stock("mixed")
	before = Game.to_save()
	bytes = var_to_bytes(before)
	Game.new_run("base:knight")                 # outra run no meio, para ter certeza de que volta tudo
	if not Game.from_save(bytes_to_var(bytes)):
		problems.append("from_save recusou o save")
	if Game.player_hp != hp or Game.max_hp() != max_hp:
		problems.append("vida %d/%d (antes %d/%d)" % [Game.player_hp, Game.max_hp(), hp, max_hp])
	if Game.backpack.items.map(func(i): return [i.def.id, i.pos, i.shape, i.turns, i.rarity.get("id"), i.cards]) != bag_ids:
		problems.append("mochila diferente: %s
  vs %s" % [Game.backpack.items.map(func(i): return [i.def.id, i.pos, i.shape, i.turns, i.rarity.get("id"), i.cards]), bag_ids])
	if Game.floor_area.items.map(func(i): return [i.def.id, i.count, i.floor_pos]) != floor_ids:
		problems.append("chão diferente: %s vs %s" % [Game.floor_area.items.map(func(i): return [i.def.id, i.count, i.floor_pos]), floor_ids])
	if Game.world.path.map(func(n): return [n.layer, n.col]) != world_path or not Game.world.current in Game.world.layers[Game.world.current.layer]:
		problems.append("mapa global diferente ou nó atual solto")
	if [Game.current_node().layer, Game.current_node().col] != zone_cur or Game.zone_map.zone != Game.world.current:
		problems.append("mapa da zona diferente")
	if Game.screen != "reward" or Game.resume_scene() != "res://ui/reward/reward_screen.tscn":
		problems.append("ponto de retomada: %s" % Game.screen)
	var taken: Array = Game.pending_reward.get("taken", [])
	if taken.size() != 1 or not taken[0] in Game.backpack.items or not taken[0] in Game.pending_reward.options:
		problems.append("opção escolhida não é o mesmo item da mochila")
	if Game.picks_left() != 0:
		problems.append("picks_left %d depois de escolher" % Game.picks_left())
	var gems_found := Game.backpack.items.filter(func(i): return i.gems.any(func(g): return g.def.id == "base:ruby"))
	if gems_found.size() != 1:
		problems.append("gema encaixada não voltou")
	if Game.backpack.size != Game.GRID_SIZE + Vector2i(1, 0) or Game.backpack_expansions != 1:
		problems.append("mochila aumentada não voltou: %s" % Game.backpack.size)
	if not Game.asked_questions.has("q1") or Game.build_id != before.build_id:
		problems.append("perguntas feitas ou build não voltaram")
	if not shop_node.is_empty():
		var restored: Dictionary = Game.zone_map.node_at(shop_node.layer, shop_node.col)
		if not restored.get("stock", []).all(func(e): return e.item is Item):
			problems.append("estoque da loja não voltou como itens")
	# save que não serve: versão errada e item de mod removido
	var old: Dictionary = bytes_to_var(bytes)
	old.version = 999
	if Game.from_save(old):
		problems.append("aceitou save de outra versão")
	var modless: Dictionary = bytes_to_var(bytes)
	modless.items[0].id = "mod_que_saiu:espada"
	if not Game.from_save(modless) or Game.backpack.items.any(func(i): return i.def.id == "mod_que_saiu:espada"):
		problems.append("item de mod removido quebrou o save")
	Game.confirm_rewards()
	Game.new_run()
	print("Salvar e continuar: ", "ok" if problems.is_empty() else problems)


## Campo "image": caminho relativo ao pack, PNG solto (mods) lido do arquivo, giro junto.
func _check_item_images() -> void:
	var problems := []
	var dir := "user://_teste_pack/"
	DirAccess.make_dir_recursive_absolute(dir + "art/items")
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	img.save_png(dir + "art/items/x.png")
	var good := {"id": "t:img", "image": "art/items/x.png", "_image": dir + "art/items/x.png"}
	var before := Registry.warnings.size()
	Registry._check_image("items", good)
	var tex := Registry.texture_of(good)
	if tex == null or tex.get_size() != Vector2(64, 128):
		problems.append("imagem do pack não abriu: %s" % [tex])
	if Registry.texture_of(good) != tex:
		problems.append("textura não ficou em cache")
	for bad in ["res://x.png", "../x.png", "art/items/x.txt"]:
		var e := {"id": "t:bad", "image": bad, "_image": dir + bad}
		Registry._check_image("items", e)
		if e.has("_image"):
			problems.append("aceitou image \"%s\"" % bad)
	var missing := {"id": "t:miss", "image": "art/nada.png", "_image": dir + "art/nada.png"}
	Registry._check_image("items", missing)
	if missing.has("_image") or Registry.warnings.size() != before + 4:
		problems.append("imagem faltando sem aviso")
	Registry.warnings.resize(before)
	var item := Item.new({"id": "t:img", "shape": [[0, 0], [0, 1]], "_image": good._image})
	var saved := item.orientation()
	item.rotate()
	if item.turns != 1 or item.base_size() != Vector2i(1, 2) or item.shape.size() != 2:
		problems.append("giro: turns %d, base %s" % [item.turns, item.base_size()])
	item.set_orientation(saved)
	if item.turns != 0 or item.shape != saved.shape:
		problems.append("desfazer o giro não voltou")
	for _i in 4:
		item.rotate()
	if item.turns != 0:
		problems.append("4 giros não voltaram a 0")
	if Registry.all("items").any(func(i): return i.has("image") and not i.has("_image")):
		problems.append("item do conteúdo com imagem que não abre")
	DirAccess.remove_absolute(dir + "art/items/x.png")
	DirAccess.remove_absolute(dir + "art/items")
	DirAccess.remove_absolute(dir + "art")
	DirAccess.remove_absolute(dir)
	print("Imagens de item: ", "ok" if problems.is_empty() else problems)


## Builds iniciais: itens e relíquia de cada uma, tema da run e desbloqueio pelo perfil.
func _check_builds() -> void:
	var problems := []
	Profile.reset()
	var builds := Registry.all("builds")
	if builds.size() < 5:
		problems.append("só %d builds" % builds.size())
	var unlocked := builds.filter(func(b): return Profile.is_unlocked(b)).map(func(b): return b.id)
	if unlocked != ["base:wanderer"]:
		problems.append("com perfil zerado, liberadas: %s" % [unlocked])
	Game.new_run()
	if Game.build_id != "base:wanderer" or Game.backpack.items.size() != 5:
		problems.append("run padrão: %s com %d itens" % [Game.build_id, Game.backpack.items.size()])
	var decks := []
	for b in builds:
		Game.new_run(b.id)
		var ids := Game.backpack.items.map(func(it): return it.def.id)
		for id in b.get("items", []) + ([b.relic] if b.has("relic") else []):
			if not id in ids:
				problems.append("%s sem o item %s na mochila" % [b.id, id])
		if Game.backpack.items.any(func(it): return not it.affixes.is_empty() or not it.extra_skills.is_empty()):
			problems.append("%s começou com item sorteado (afixo/skill)" % b.id)
		var deck_size := Deck.build(Game.backpack).size()
		decks.append("%s %d" % [b.id.get_slice(":", 1), deck_size])
		if deck_size < 6:
			problems.append("%s com deck de %d cartas" % [b.id, deck_size])
	Game.new_run("base:knight")
	if not is_equal_approx(ItemFactory.theme_mult(["sword"]), 2.0):
		problems.append("Cavaleiro sem tema de espada: %f" % ItemFactory.theme_mult(["sword"]))
	# perfil: o Caçador pede 2 elites E 800 de dano; só as elites não bastam
	var hunter := Registry.get_def("builds", "base:hunter")
	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	Game.current_node()["kind"] = "elite"
	Game.current_node()["encounter"] = {"id": "t:enc", "enemies": ["base:ancient_treant"]}
	Game.finish_fight()
	Game.finish_fight()
	if Profile.stat("elites") != 2 or Profile.is_unlocked(hunter):
		problems.append("Caçador com 2 elites e sem dano: %s" % Profile.is_unlocked(hunter))
	Game.count("damage_dealt", 800)
	Game.flush_stats()
	if not Profile.is_unlocked(hunter):
		problems.append("2 elites + 800 de dano não liberaram o Caçador: %s" % [Profile.conditions(hunter)])
	# inimigo derrotado conta em "kills:<id>"; o Druida pede o Treant e 150 de veneno
	var druid := Registry.get_def("builds", "base:druid")
	var conds := Profile.conditions(druid)
	if Profile.stat("kills:base:ancient_treant") != 2 or not conds[0].done or conds[1].done:
		problems.append("kills do Treant %d, requisitos do Druida %s" % [Profile.stat("kills:base:ancient_treant"), conds])
	# "any": basta um; textos de todos os requisitos montam sem erro
	if not Profile.is_met({"any": [{"stat": "wins", "at_least": 9}, {"stat": "elites", "at_least": 1}]}):
		problems.append("any com um requisito cumprido não liberou")
	for b in Registry.all("builds"):
		for c in Profile.conditions(b):
			var text: String = load("res://ui/main_menu/build_select.gd").unlock_text(c)
			if text.contains("ui.unlock") or text.contains("%"):
				problems.append("texto de requisito quebrado: %s" % text)
	# validação: contador ou inimigo que não existe
	for bad in [{"stat": "nao_existe"}, {"stat": "kills:t:ninguem"}, {"stat": "dot:luz"}, {"all": []},
			{"all": [{"any": [{"stat": "wins"}]}]}]:
		if Registry._unlock_ok(bad):
			problems.append("unlock inválido aceito: %s" % [bad])
	for good in [{"stat": "dot:fusion"}, {"stat": "correct:water", "at_least": 3}, {"stat": "kills:base:magma_titan"}]:
		if not Registry._unlock_ok(good):
			problems.append("unlock válido recusado: %s" % [good])
	var plumber := Registry.get_def("builds", "blackout:plumber")
	if not plumber.is_empty() and plumber.get("unlock", {}).get("stat") != "kills:blackout:vilgax":
		problems.append("classe do mod Blackout sem o requisito do Vilgax: %s" % [plumber.get("unlock")])
	if Profile.stat("best_zone") < 1:
		problems.append("best_zone não registrou a zona")
	Game.current_node()["kind"] = "miniboss"
	Game.finish_fight()
	Game.current_node()["kind"] = "boss"
	Game.finish_fight()
	if Profile.stat("minibosses") != 1 or Profile.stat("bosses") != 1:
		problems.append("contadores de miniboss/chefe: %d/%d" % [Profile.stat("minibosses"), Profile.stat("bosses")])
	if Profile._writes():
		problems.append("o perfil gravaria durante o teste")
	Profile.reset()
	Game.new_run()
	print("Builds iniciais: ", "ok" if problems.is_empty() else problems)
	print("  cartas no deck inicial: %s" % ", ".join(decks))


## Exótico: raridade fixa, nunca sorteada, item único por run. Lojas por tipo.
func _check_exotics_and_shops() -> void:
	var problems := []
	Game.new_run()
	var exotics := Registry.all("items").filter(func(d): return ItemFactory.is_fixed(d))
	if exotics.size() < 7:
		problems.append("só %d exóticos" % exotics.size())
	var blade := ItemFactory.create("base:nameless_blade")
	if blade.rarity.id != "base:exotic" or not blade.affixes.is_empty() or blade.cards.size() != 3 or blade.sockets != 0:
		problems.append("Lâmina Sem Nome não ficou fixa: %s %s %s" % [blade.rarity.get("id"), blade.affixes, blade.cards])
	Game.backpack.auto_place(blade)
	var seen_exotic := 0
	for i in 600:
		var it := ItemFactory.random_loot(2)
		if it == null:
			continue
		if it.def.id == "base:nameless_blade":
			problems.append("exótico que você já tem caiu de novo")
			break
		if it.rarity.get("fixed", false):
			seen_exotic += 1
			if not ItemFactory.is_fixed(it.def):
				problems.append("%s sorteou raridade fixa" % it.def.id)
	# lojas por tipo
	var gems := Shop.make_stock("gems")
	if gems.is_empty() or not gems.all(func(e): return e.item.is_gem()):
		problems.append("loja de gemas: %s" % [gems.map(func(e): return e.item.def.id)])
	var equipment := Shop.make_stock("equipment")
	if equipment.any(func(e): return e.item.is_gem() or e.item.is_relic()):
		problems.append("loja de equipamentos com gema ou relíquia")
	var relics := Shop.make_stock("relics")
	var ids := relics.map(func(e): return e.item.def.id)
	if relics.size() != 3 or not relics.all(func(e): return e.item.is_relic()) or ids.size() != {}.merged(ids.reduce(func(acc, id): acc[id] = 1; return acc, {})).size():
		problems.append("loja de relíquias: %s" % [ids])
	# loja visual: comprar paga e tira da prateleira; vender dá o ouro
	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	Game.current_node()["kind"] = "shop"
	for stack in ItemFactory.coins(500):
		Game.backpack.auto_place(stack)
	var shelf := Game.shop_area()
	var ware: Item = shelf.items[0]
	var cost := Game.shop_price(ware)
	var gold_before := Game.gold()
	if not Game.buy_item(ware) or Game.gold() != gold_before - cost or ware in shelf.items or Game.shop_price(ware) != -1:
		problems.append("buy_item: ouro %d -> %d (preço %d)" % [gold_before, Game.gold(), cost])
	var mine: Item = Game.backpack.items.filter(func(i): return not i.is_gold())[0]
	gold_before = Game.gold()
	if not Game.sell_item(mine) or Game.gold() != gold_before + Shop.sell_price(mine) or mine in Game.backpack.items:
		problems.append("sell_item: ouro %d -> %d" % [gold_before, Game.gold()])
	if Game.sell_item(Game.backpack.items.filter(func(i): return i.is_gold())[0]):
		problems.append("vendeu moedas")
	if Shop.gem_remove_price("gems") >= Shop.gem_remove_price("mixed"):
		problems.append("tirar gema não é mais barato na loja de gemas")
	var types := {}
	for i in 10:
		var zm := ZoneMap.new(Game.world.layers[0][0], Game.ZONE_FLOORS, Game.ZONE_COLUMNS)
		for layer in zm.layers:
			for node in layer:
				if node.kind == "shop":
					if not node.get("shop_type", "") in Shop.TYPES:
						problems.append("loja sem tipo no mapa")
					types[node.get("shop_type", "?")] = types.get(node.get("shop_type", "?"), 0) + 1
	Game.new_run()
	print("Exóticos e lojas: ", "ok" if problems.is_empty() else problems)
	print("  exóticos em 600 sorteios raros+: %d · lojas por tipo em 10 zonas: %s" % [seen_exotic, types])


## Relíquias: fora do loot comum, fixas, com efeitos no início da luta/turno, tema
## da run e trocas; caem do miniboss/chefe e aparecem na loja.
func _check_relics() -> void:
	var problems := []
	for i in 300:
		var it := ItemFactory.random_loot(-1)
		if it != null and it.is_relic():
			problems.append("relíquia no loot comum: %s" % it.def.id)
			break
	var relics := Registry.all("items").filter(func(d): return d.get("kind", "item") == "relic")
	if relics.size() < 10:
		problems.append("só %d relíquias carregadas" % relics.size())
	var crest := ItemFactory.create("base:knight_crest")
	if not crest.is_relic() or not crest.cards.is_empty() or crest.rarity.id != "base:rare" or not crest.affixes.is_empty():
		problems.append("relíquia não ficou fixa: %s %s" % [crest.rarity.get("id"), crest.affixes])

	Game.new_run()
	var before := ItemFactory.theme_mult(["sword"])
	Game.backpack.items.clear()
	Game.backpack.auto_place(crest)
	if not is_equal_approx(ItemFactory.theme_mult(["sword"]), before * 2.0):
		problems.append("Brasão não dobrou o tema sword: %f -> %f" % [before, ItemFactory.theme_mult(["sword"])])
	for id in ["base:seed_of_ages", "base:plague_vial", "base:hungry_flame", "base:blood_pact"]:
		Game.backpack.auto_place(ItemFactory.create(id))
	Game.sync_max_hp()
	var battle := Battle.new({"enemies": ["base:empty_armor", "base:tin_soldier"], "kind": "fight"}, Game.backpack)
	if Status.amount(battle.player_status, "growth") != 2:
		problems.append("Semente das Eras: %s" % battle.player_status)
	for e in battle.enemies:
		# Veneno 4 (Frasco da Praga) + Queimadura 2 (Chama Faminta) fundem: Veneno 2 + Brasa 2
		if Status.amount(e.status, "poison") != 2 or Status.amount(e.status, "ember") != 2:
			problems.append("Frasco da Praga + Chama Faminta nos inimigos: %s" % e.status)
	if Status.amount(battle.player_status, "burn") != 1:
		problems.append("Chama Faminta não queimou você: %s" % battle.player_status)
	var hp := Game.player_hp
	var src: Item = Game.backpack.items[0]
	var noop := {"id": "base:drop", "element": "water", "cost": 0, "target": "self", "hit": {}, "miss": {},
		"power": 0.0, "tier": 0, "skills": [], "source": src, "wuxing": []}
	battle.hand.append(noop)
	battle.play(noop, null, {}, false)
	if hp - Game.player_hp != 3:
		problems.append("Pacto de Sangue: errar tirou %d (esperado 3)" % (hp - Game.player_hp))

	# miniboss deixa uma relíquia no chão; a loja vende uma, mais cara
	Game.new_run()
	Game.choose_zone(Game.world.available()[0])
	Game.choose_node(Game.zone_map.available()[0])
	for kind in ["elite", "miniboss"]:
		Game.floor_area.items.clear()
		Game.current_node()["kind"] = kind
		Game.finish_fight()
		if not Game.floor_area.items.any(func(it): return it.is_relic()):
			problems.append("%s não deixou relíquia no chão" % kind)
	var stock := Shop.make_stock().filter(func(e): return e.item.is_relic())
	if stock.size() != Shop.RELIC_SLOTS or stock[0].price <= Shop.PRICES[stock[0].item.rarity_tier()]:
		problems.append("relíquia na loja: %s" % [stock.map(func(e): return [e.item.def.id, e.price])])
	Game.new_run()
	print("Relíquias: ", "ok" if problems.is_empty() else problems)


## Ranks de inimigo: variantes herdam a base, o rank multiplica vida e dano, e o
## sorteio só põe veteranos/ancestrais a partir do nível mínimo deles.
func _check_enemy_ranks() -> void:
	var problems := []
	var vet := Registry.get_def("enemies", "base:vine_creeper_vet")
	var base := Registry.get_def("enemies", "base:vine_creeper")
	if vet.is_empty() or vet.element != base.element or vet.hp != base.hp 			or vet.moves.size() != base.moves.size() + 1 or Registry.rank_of(vet).id != "base:veteran":
		problems.append("variante não herdou a base: %s" % vet)
	var e := Enemy.new(vet)
	var expected_hp := roundi(base.hp * float(Registry.rank_of(vet).get("hp_mult", 1.0)))
	if e.max_hp != expected_hp or expected_hp <= base.hp:
		problems.append("vida do veterano %d (esperado %d, base %d)" % [e.max_hp, expected_hp, base.hp])
	if Encounters.rank_weight(vet, 1) != 0.0 or Encounters.rank_weight(vet, 4) <= 0.0:
		problems.append("peso do veterano: nível 1 = %.0f, nível 4 = %.0f" % [Encounters.rank_weight(vet, 1), Encounters.rank_weight(vet, 4)])
	var by_level := {}
	for level in [1, 3, 5, 9]:
		var counts := {0: 0, 1: 0, 2: 0}
		for i in 150:
			var enc := Encounters.generate("fight", Elements.ALL.slice(0, 2) if i % 2 == 0 else Elements.ALL.slice(2, 4), level)
			for id in enc.get("enemies", []):
				var t := int(Registry.rank_of(Registry.get_def("enemies", id)).tier)
				counts[t] = counts.get(t, 0) + 1
		by_level[level] = counts
		if level < 4 and (counts[1] > 0 or counts[2] > 0):
			problems.append("rank alto no nível %d: %s" % [level, counts])
	if by_level[9][1] + by_level[9][2] == 0:
		problems.append("nenhum veterano/ancestral no nível 9")
	print("Ranks de inimigo: ", "ok" if problems.is_empty() else problems)
	print("  inimigos por rank (comum/veterano/ancestral): %s" % ", ".join(by_level.keys().map(
		func(l): return "nível %d %d/%d/%d" % [l, by_level[l][0], by_level[l][1], by_level[l][2]])))


## Tags de item: carta/afixo com "item_tags" só entra em item com uma delas
## ("Corte" só em espada) e o tema da run (Game.tag_weights) aumenta a chance de cair.
func _check_tag_affinity() -> void:
	var problems := []
	var sword_only := func(cid) -> bool:
		return "sword" in Registry.get_def("cards", cid).get("item_tags", [])
	# um "cajado" de teste que sorteia uma carta de lâmina: nunca as que pedem espada
	Registry.content.items["test:staff"] = {"id": "test:staff", "tags": ["staff"], "shape": [[0, 0]],
		"cards": [], "random_cards": [{"tags": ["blade"], "any": []}], "drop": false}
	Registry.content.affixes["test:of_duel"] = {"id": "test:of_duel", "slot": "suffix", "weight": 5000,
		"points": 1, "cards": ["base:double_strike"]}
	var duel_on_staff := 0
	for i in 150:
		var staff := ItemFactory.create("test:staff", 4)
		if staff.cards.any(sword_only):
			problems.append("cajado recebeu carta que pede espada: %s" % [staff.cards])
			break
		if staff.affixes.any(func(af): return af.id == "test:of_duel"):
			duel_on_staff += 1
	if duel_on_staff > 0:
		problems.append("afixo com carta de espada caiu no cajado %d vezes" % duel_on_staff)
	var duel_on_rapier := 0
	for i in 150:
		var rapier := ItemFactory.create("base:rapier", 4)
		if rapier.affixes.any(func(af): return af.id == "test:of_duel"):
			duel_on_rapier += 1
	if duel_on_rapier == 0:
		problems.append("afixo com carta de espada nunca caiu na rapieira")
	Registry.content.items.erase("test:staff")
	Registry.content.affixes.erase("test:of_duel")
	# tema da run: espadas ×5 fazem cair mais espada
	var sword_share := func() -> float:
		var n := 0
		for i in 400:
			var it := ItemFactory.random_loot(-1)
			if it != null and "sword" in it.def.get("tags", []):
				n += 1
		return n / 400.0
	var before: float = sword_share.call()
	Game.tag_weights = {"sword": 5.0}
	var themed: float = sword_share.call()
	Game.tag_weights = {}
	if themed <= before:
		problems.append("tema sword x5 não aumentou espadas: %.0f%% -> %.0f%%" % [before * 100, themed * 100])
	# conteúdo: nada sorteado fora do tipo de item que pede
	for i in 300:
		var it := ItemFactory.random_loot(-1)
		if it == null or it.is_gem() or it.is_gold():
			continue
		var own: Array = it.def.get("tags", [])
		var fixed: Array = it.def.get("cards", [])
		for cid in it.cards:
			if not cid in fixed and not ItemFactory.card_fits_item(Registry.get_def("cards", cid), it.def):
				problems.append("%s recebeu %s" % [it.def.id, cid])
		for sid in it.extra_skills:
			if not ItemFactory._tags_match(Registry.get_def("skills", sid).get("item_tags", []), own):
				problems.append("%s recebeu a skill %s" % [it.def.id, sid])
		for af in it.affixes:
			for ref in af.get("skills", []):
				if not ItemFactory._tags_match(Skills.resolve(ref).get("item_tags", []), own):
					problems.append("%s recebeu o afixo %s (skill fora do tipo)" % [it.def.id, af.id])
	print("Tags de item: ", "ok" if problems.is_empty() else problems)
	print("  espadas no loot: %.0f%% -> %.0f%% com tema sword x5" % [before * 100, themed * 100])


## Raridade e tags das cartas, cartas sorteadas por tag e orçamento de pontos dos itens.
func _check_item_budget() -> void:
	var problems := []
	var venom := Registry.get_def("cards", "base:venom_thorns")
	for t in ["wood", "plant", "attack", "poison", "dot"]:
		if not t in venom.get("_tags", []):
			problems.append("venom_thorns sem a tag %s: %s" % [t, venom.get("_tags")])
	var axe := ItemFactory.create("base:katana", 0)
	var exec_card: Dictionary = Deck.make_card("base:execution", axe)
	if exec_card.tier != Registry.tier_of(Registry.get_def("cards", "base:execution")) or exec_card.tier != 3:
		problems.append("tier da pergunta não veio da raridade da carta: %d" % exec_card.tier)
	if not ItemFactory.meets_requirements({"requires": {"tags": ["poison"]}}, ["base:venom_thorns"]) \
			or ItemFactory.meets_requirements({"requires": {"tags": ["poison"]}}, ["base:blade"]):
		problems.append("requires.tags")
	for i in 30:
		var rapier := ItemFactory.create("base:rapier")
		if rapier.cards.size() < 2 or not "blade" in Registry.get_def("cards", rapier.cards[1]).get("_tags", []):
			problems.append("rapieira sem carta \"blade\" sorteada: %s" % [rapier.cards])
			break

	# orçamento: sobra, espaços e maldições por raridade
	var report := []
	for r in Registry.all("rarities"):
		var within := 0
		var cursed := 0
		var total_left := 0
		var n := 0
		for i in 200:
			var item := ItemFactory.random_loot(int(r.tier))
			if item.is_gem() or item.is_gold():
				item = ItemFactory.create("base:iron_sword", int(r.tier))
			if item.rarity_tier() != int(r.tier):
				continue
			n += 1
			total_left += item.budget_left
			if item.budget_left >= 0 and item.budget_left <= int(r.get("slack", 1)) + 2:
				within += 1
			if item.affixes.any(func(a): return ItemFactory.points_of(a) < 0):
				cursed += 1
			if item.affixes.size() > ItemFactory._range_max(r.get("affixes", [0, 0])) + 1:
				problems.append("%s com afixos demais: %d" % [r.id, item.affixes.size()])
		n = maxi(n, 1)
		report.append("%s: %d%% na meta, %d%% com maldição, sobra média %.1f" % [
			Registry.display_name("rarities", r.id), within * 100 / n, cursed * 100 / n, float(total_left) / n])
	# piso: automático (orçamento paga o fixo) ou "min_rarity" escolhido na mão
	var heavy := []
	for d in Registry.all("items"):
		if d.get("kind", "item") != "item":
			continue
		var floor_tier := ItemFactory.min_tier(d)
		if d.has("min_rarity"):
			heavy.append("%s (%s)" % [d.id, d.min_rarity])
		for i in 5:
			if ItemFactory.create(d.id).rarity_tier() < floor_tier:
				problems.append("%s saiu abaixo do piso %d" % [d.id, floor_tier])
				break
	if ItemFactory.min_tier(Registry.get_def("items", "base:katana")) < 2:
		problems.append("Katana sem piso automático (rara)")
	var cursed_def: Dictionary = Registry.get_def("items", "base:katana").duplicate(true)
	cursed_def.id = "test:cursed_katana"
	cursed_def["min_rarity"] = "base:common"
	Registry.content.items[cursed_def.id] = cursed_def
	var cursed_katana := ItemFactory.create(cursed_def.id, 0)
	if cursed_katana.rarity_tier() != 0:
		problems.append("min_rarity comum não deixou a Katana sair comum")
	Registry.content.items.erase(cursed_def.id)
	print("Orçamento de itens: ", "ok" if problems.is_empty() else problems)
	for line in report:
		print("  ", line)
	print("  itens com min_rarity escolhido na mão: %s" % [heavy])


## Buffs e debuffs únicos de cada elemento. Cartas de Metal contra inimigos de Metal
## e ramo de erro (Wu Xing ×1, sem combo e sem skills), para as contas serem exatas.
func _check_element_buffs() -> void:
	var problems := []
	Game.new_run()
	var battle := Battle.new({"enemies": ["base:empty_armor", "base:tin_soldier"], "kind": "fight"}, Game.backpack)
	var a: Enemy = battle.enemies[0]
	var src: Item = Game.backpack.items[0]
	var card := func(miss: Dictionary) -> Dictionary:
		var c := {"id": "base:blade", "element": "metal", "cost": 0, "target": "enemy", "hit": miss,
			"miss": miss, "power": 0.0, "tier": 0, "skills": [], "source": src, "wuxing": []}
		battle.hand.append(c)
		return c
	var reset := func():
		for e in battle.enemies:
			e.hp = e.max_hp
			e.block = 0
			e.status = {}
		battle.player_status = {}
		battle.block = 0
		battle._hits_taken = {}
		Game.player_hp = Game.max_hp()
	var lost := func() -> int:
		return a.max_hp - a.hp

	# Ímpeto: menos energia no próximo turno, depois zera
	reset.call()
	battle.player_status = {"base:momentum": 2}
	battle.hand.clear()
	battle.start_turn()
	if battle.energy != maxi(0, Game.max_energy() - 2) or battle.player_status.has("base:momentum"):
		problems.append("Ímpeto: energia %d (máx %d), %s" % [battle.energy, Game.max_energy(), battle.player_status])
	# Derretido: metade do bloqueio
	reset.call()
	a.status = {"base:melted": 1}
	a.intent = {"id": "wall", "block": 10}
	battle._enemy_act(a)
	if a.block != 5:
		problems.append("Derretido: bloqueio %d (esperado 5)" % a.block)
	# Crescimento: Força = metade dos stacks no começo do turno; não some
	reset.call()
	battle.player_status = {"base:growth": 5}
	battle.hand.clear()
	battle.start_turn()
	if Status.amount(battle.player_status, "strength") != 2 or Status.amount(battle.player_status, "growth") != 5:
		problems.append("Crescimento: %s" % battle.player_status)
	# Enredado: tira dano de cada golpe e gasta 1 por golpe
	reset.call()
	a.status = {"base:entangled": 2}
	var move := {"id": "hit", "attack": 10}
	var plain := maxi(0, 10 - Game.armor())
	if battle.enemy_hit_damage(a, move) != maxi(0, 8 - Game.armor()):
		problems.append("Enredado: golpe %d (sem ele %d)" % [battle.enemy_hit_damage(a, move), plain])
	a.intent = move
	battle._enemy_act(a)
	if Status.amount(a.status, "entangled") != 1:
		problems.append("Enredado não gastou 1 no golpe: %s" % a.status)
	# Soterrado: +1 por stack no Esmagamento do dono
	reset.call()
	a.status = {"base:crush": 3, "base:buried": 2}
	battle._enemy_status_moment(a, "turn_end")
	if lost.call() != 5:
		problems.append("Soterrado 2 + Esmagamento 3 deveria dar 5: -%d" % lost.call())
	# Precisão: próxima carta de ataque dá o dobro e gasta 1
	reset.call()
	battle.player_status = {"base:precision": 1}
	battle.play(card.call({"damage": 10}), a, {}, false)
	if lost.call() != 20 or battle.player_status.has("base:precision"):
		problems.append("Precisão: -%d (esperado 20), %s" % [lost.call(), battle.player_status])
	# Marcado: +3 por stack no próximo golpe, depois some
	reset.call()
	a.status = {"base:marked": 2}
	battle.play(card.call({"damage": 4, "hits": 2}), a, {}, false)
	if lost.call() != 4 + 6 + 4 or a.status.has("base:marked"):
		problems.append("Marcado: -%d (esperado 14), %s" % [lost.call(), a.status])
	# Erosão: 1º golpe +2, 2º +4, 3º +6 com 2 stacks
	reset.call()
	a.status = {"base:erosion": 2}
	battle.play(card.call({"damage": 1, "hits": 3}), a, {}, false)
	if lost.call() != 3 + 5 + 7:
		problems.append("Erosão: -%d (esperado 15)" % lost.call())
	# Fluxo: +5% por stack, cresce a cada acerto, erro tira metade
	reset.call()
	battle.player_status = {"base:flow": 2}
	if not is_equal_approx(Status.damage_mult(battle.player_status, {}), 1.1):
		problems.append("Fluxo 2 deveria dar ×1.1: %f" % Status.damage_mult(battle.player_status, {}))
	battle.play(card.call({}), null, {}, true)
	if Status.amount(battle.player_status, "flow") != 3:
		problems.append("Fluxo não cresceu no acerto: %s" % battle.player_status)
	battle.play(card.call({}), null, {}, false)
	if Status.amount(battle.player_status, "flow") != 1:
		problems.append("Fluxo não caiu pela metade no erro: %s" % battle.player_status)
	# buffs de elementos que se controlam NÃO se cancelam (só DoTs)
	reset.call()
	Status.add(battle.player_status, "flow", 2)
	Status.add(battle.player_status, "momentum", 2)
	if battle.player_status.size() != 2:
		problems.append("buffs se cancelaram: %s" % battle.player_status)
	# dois gumes: "self" põe o status em quem joga (Queimar Reservas)
	reset.call()
	var reserves := Deck.make_card("base:burn_reserves", src)
	battle.hand.append(reserves)
	var energy_before := battle.energy
	battle.play(reserves, null, {}, true)
	if Status.amount(battle.player_status, "burn") != 4 or battle.energy != energy_before + 3:
		problems.append("Queimar Reservas: %s, energia %d -> %d" % [battle.player_status, energy_before, battle.energy])
	if not Deck.effect_text(reserves).contains(tr("ui.card.self") % ""):
		problems.append("texto da carta não mostra o status em você: %s" % Deck.effect_text(reserves))
	Game.new_run()
	print("Buffs e debuffs dos elementos: ", "ok" if problems.is_empty() else problems)


## Efeitos principais de cada elemento, fusões (geração) e cancelamentos (controle).
func _check_elemental_statuses() -> void:
	var problems := []
	Game.new_run()
	var battle := Battle.new({"enemies": ["base:empty_armor", "base:tin_soldier"], "kind": "fight"}, Game.backpack)
	var a: Enemy = battle.enemies[0]
	var b: Enemy = battle.enemies[1]
	var reset := func():
		for e in [a, b]:
			e.hp = e.max_hp
			e.block = 0
			e.status = {}
		battle.player_status = {}
		battle.block = 0
		Game.player_hp = Game.max_hp()
	var lost := func(e: Enemy) -> int:
		return e.max_hp - e.hp

	reset.call()
	Status.add(a.status, "burn", 3)
	battle._enemy_status_moment(a, "turn_end")
	if lost.call(a) != 3 or a.status.has("base:burn"):
		problems.append("Queimadura: -%d, %s" % [lost.call(a), a.status])
	reset.call()
	Status.add(a.status, "bleed", 5)
	battle._enemy_status_moment(a, "on_act")
	if lost.call(a) != 5 or Status.amount(a.status, "bleed") != 2:
		problems.append("Sangramento: -%d, %s" % [lost.call(a), a.status])
	reset.call()
	var src: Item = Game.backpack.items[0]
	var crush_card := {"id": "base:pebble", "element": "earth", "cost": 0, "target": "enemy", "hit": {"crush": 2},
		"miss": {"crush": 2}, "power": 0.0, "tier": 0, "skills": [], "source": src, "wuxing": []}
	battle.hand.append(crush_card)
	battle.play(crush_card, a, {}, false)
	for st in [battle.player_status, a.status, b.status]:
		if Status.amount(st, "crush") != 2:
			problems.append("Esmagamento não foi para todos: %s" % st)
	battle._enemy_status_moment(a, "turn_end")
	if lost.call(a) != 2 or Status.amount(a.status, "crush") != 2:
		problems.append("Esmagamento deveria dar 2 e não sumir: -%d, %s" % [lost.call(a), a.status])
	reset.call()
	Status.add(a.status, "current", 4)
	battle._enemy_status_moment(a, "turn_end")
	if lost.call(a) != 4 or Status.amount(a.status, "current") != 2 or Status.amount(b.status, "current") != 2:
		problems.append("Correnteza: -%d, a %s, b %s" % [lost.call(a), a.status, b.status])

	# fusão (Madeira gera Fogo) e cancelamento (Água controla Fogo)
	reset.call()
	Status.add(a.status, "poison", 3)
	Status.add(a.status, "burn", 2)
	if a.status != {Status.POISON: 1, "base:ember": 2}:
		problems.append("Veneno 3 + Queimadura 2 deveria dar Veneno 1 + Brasa 2: %s" % a.status)
	reset.call()
	Status.add(a.status, "burn", 3)
	Status.add(a.status, "current", 2)
	if a.status != {"base:burn": 1}:
		problems.append("Correnteza 2 deveria apagar 2 de Queimadura 3: %s" % a.status)
	reset.call()
	Game.player_hp = Game.max_hp() - 10
	Status.add(battle.player_status, "ember", 3)
	battle._heal_player(2)
	if Status.amount(battle.player_status, "ember") != 1:
		problems.append("cura deveria apagar 2 de Brasa: %s" % battle.player_status)
	# Magma: explode e espalha metade como Queimadura; onde há Esmagamento, vira Magma de novo
	reset.call()
	a.status = {"base:magma": 4}
	b.status = {"base:crush": 1}
	battle._enemy_status_moment(a, "turn_end")
	if lost.call(a) != 4 or a.status.has("base:magma"):
		problems.append("Magma não explodiu: -%d, %s" % [lost.call(a), a.status])
	if b.status != {"base:magma": 1, "base:burn": 1} or Status.amount(battle.player_status, "burn") != 2:
		problems.append("Magma não espalhou: b %s, jogador %s" % [b.status, battle.player_status])
	# Estilhaço: come bloqueio e vira dano
	reset.call()
	a.status = {"base:shatter": 3}
	a.intent = {"id": "wall", "block": 5}
	battle._enemy_act(a)
	if a.block != 2 or lost.call(a) != 3 or a.status.has("base:shatter"):
		problems.append("Estilhaço: bloqueio %d, -%d, %s" % [a.block, lost.call(a), a.status])
	# Hemorragia: dói ao agir, aliados levam metade
	reset.call()
	a.status = {"base:hemorrhage": 4}
	battle._enemy_status_moment(a, "on_act")
	if lost.call(a) != 4 or lost.call(b) != 2 or Status.amount(a.status, "hemorrhage") != 3:
		problems.append("Hemorragia: a -%d, b -%d, %s" % [lost.call(a), lost.call(b), a.status])
	# Orvalho: dói a cada acerto e cura o jogador; erro tira metade
	reset.call()
	Game.player_hp = Game.max_hp() - 10
	a.status = {"base:dew": 4}
	var noop := {"id": "base:drop", "element": "water", "cost": 0, "target": "self", "hit": {}, "miss": {},
		"power": 0.0, "tier": 0, "skills": [], "source": src, "wuxing": []}
	battle.hand.append(noop)
	var hp_before := Game.player_hp
	battle.play(noop, null, {}, true)
	if lost.call(a) != 4 or Game.player_hp - hp_before != 2 or Status.amount(a.status, "dew") != 3:
		problems.append("Orvalho no acerto: a -%d, cura %d, %s" % [lost.call(a), Game.player_hp - hp_before, a.status])
	var noop2: Dictionary = noop.duplicate()
	battle.hand.append(noop2)
	battle.play(noop2, null, {}, false)
	if Status.amount(a.status, "dew") != 1:
		problems.append("Orvalho no erro deveria cair pela metade: %s" % a.status)
	Game.new_run()
	print("Status dos elementos: ", "ok" if problems.is_empty() else problems)


## Motor de status (statuses.json): decaimento, tick com bloqueio, Força que zera,
## buff de inimigo que dura até a próxima ação e status de mod pelo id completo.
func _check_status_engine() -> void:
	var problems := []
	for id in [Status.POISON, Status.WEAK, Status.VULNERABLE, Status.STRENGTH]:
		if Registry.get_def("statuses", id).is_empty():
			problems.append("%s não carregou" % id)
	if Status.resolve("poison") != Status.POISON or Status.resolve("nada") != "":
		problems.append("resolve: %s / %s" % [Status.resolve("poison"), Status.resolve("nada")])
	# status de teste, como um mod definiria (removido no fim)
	Registry.content.statuses["test:burn"] = {"id": "test:burn", "kind": "dot", "tick": "turn_end",
		"damage_per_stack": 2, "blockable": true, "decay": {"when": "turn_end", "mode": "all"}}
	Registry.content.statuses["test:bleed"] = {"id": "test:bleed", "kind": "dot", "tick": "on_act",
		"decay": {"when": "on_act", "mode": "half"}}
	var st := {}
	Status.add(st, "test:bleed", 5)
	var ticks := Status.trigger(st, "on_act")
	if ticks.size() != 1 or ticks[0].damage != 5 or Status.amount(st, "test:bleed") != 2:
		problems.append("half: %s, sobrou %d (esperado 5 e 2)" % [ticks, Status.amount(st, "test:bleed")])
	Status.trigger(st, "on_act")
	Status.trigger(st, "on_act")
	if st.has("test:bleed"):
		problems.append("half não terminou com 1 stack: %s" % st)
	if Status.in_effect({"damage": 3, "test:burn": 2, "poison": 1}) != {"test:burn": 2, Status.POISON: 1}:
		problems.append("in_effect: %s" % Status.in_effect({"damage": 3, "test:burn": 2, "poison": 1}))

	Game.new_run()
	var battle := Battle.new({"enemies": ["base:empty_armor"], "kind": "fight"}, Game.backpack)
	var e: Enemy = battle.enemies[0]
	# queimadura no jogador: bloqueável, no fim do turno dele, zera
	battle.player_status = {"test:burn": 3, Status.STRENGTH: 4}
	battle.block = 4
	var hp := Game.player_hp
	battle._player_status_moment("turn_end")
	if hp - Game.player_hp != 2 or battle.block != 0 or battle.player_status.has("test:burn"):
		problems.append("queimadura bloqueável: -%d de vida, bloqueio %d, %s" % [hp - Game.player_hp, battle.block, battle.player_status])
	if battle.player_status.has(Status.STRENGTH):
		problems.append("Força do jogador não zerou no fim do turno")
	# buff do inimigo entra depois do fim do turno dele e vale no próximo ataque
	e.status = {}
	e.intent = {"id": "test", "strength": 3, "block": 0}
	battle._enemy_act(e)
	if Status.amount(e.status, Status.STRENGTH) != 3:
		problems.append("Força do inimigo não ficou para a próxima ação: %s" % e.status)
	var move := {"id": "hit", "attack": 5}
	if battle.enemy_hit_damage(e, move) != maxi(0, 8 - Game.armor()):
		problems.append("Força do inimigo não somou no ataque: %d" % battle.enemy_hit_damage(e, move))
	e.intent = move
	battle._enemy_act(e)
	if e.status.has(Status.STRENGTH):
		problems.append("Força do inimigo não zerou depois do ataque")
	# sangramento (on_act) no inimigo: dói quando ele age
	e.hp = e.max_hp
	e.block = 0
	e.status = {"test:bleed": 4}
	e.intent = {"id": "wait", "block": 0}
	battle._enemy_act(e)
	if e.max_hp - e.hp != 4 or Status.amount(e.status, "test:bleed") != 2:
		problems.append("sangramento ao agir: -%d, sobrou %d" % [e.max_hp - e.hp, Status.amount(e.status, "test:bleed")])
	# poderes: Fúria troca o decay da Força; Fortificado guarda metade do bloqueio
	var fury: Dictionary = Registry.get_def("statuses", "base:fury")
	if not fury.get("overrides", {}).has(Status.STRENGTH):
		problems.append("Fúria sem override da Força: %s" % fury.get("overrides"))
	battle.player_status = {Status.STRENGTH: 3, "base:fury": 1}
	battle._player_status_moment("turn_end")
	if Status.amount(battle.player_status, Status.STRENGTH) != 2 or not battle.player_status.has("base:fury"):
		problems.append("com Fúria a Força deveria cair só 1: %s" % battle.player_status)
	battle.player_status = {"base:fortified": 1}
	battle.block = 9
	battle.hand.clear()
	battle.start_turn()
	if battle.block < 4 or battle.player_status.has("base:fortified"):
		problems.append("Fortificado: bloqueio %d (esperado 4+ de 9), %s" % [battle.block, battle.player_status])
	e.status = {"base:fortified": 1}
	e.block = 10
	e.intent = {"id": "wait", "block": 2}
	battle._enemy_act(e)
	if e.block != 7 or e.status.has("base:fortified"):
		problems.append("Fortificado no inimigo: bloqueio %d (esperado 5 + 2), %s" % [e.block, e.status])
	Registry.content.statuses["test:power"] = {"id": "test:power", "kind": "buff",
		"overrides": {"poison": {"blockable": true, "bogus": 1}, "nada": {}}}
	Registry._check_overrides("test:power", Registry.content.statuses["test:power"])
	if Registry.content.statuses["test:power"].overrides.keys() != [Status.POISON] \
			or Registry.content.statuses["test:power"].overrides[Status.POISON].has("bogus"):
		problems.append("validação de overrides: %s" % Registry.content.statuses["test:power"].overrides)
	if not Status.effective({"test:power": 1}, "poison").get("blockable", false):
		problems.append("effective não aplicou o poder no veneno")
	Registry.content.statuses.erase("test:power")
	Registry.content.statuses.erase("test:burn")
	Registry.content.statuses.erase("test:bleed")
	Game.new_run()
	print("Motor de status: ", "ok" if problems.is_empty() else problems)


## Efeitos novos de carta e status. Usa o ramo de ERRO (sem combo, dificuldade e skills)
## e carta do mesmo elemento dos inimigos (Wu Xing ×1), para as contas serem exatas.
func _check_card_effects() -> void:
	var problems := []
	Game.new_run()
	var battle := Battle.new({"enemies": ["base:empty_armor", "base:tin_soldier"], "kind": "fight"}, Game.backpack)
	var a: Enemy = battle.enemies[0]
	var b: Enemy = battle.enemies[1]
	var src: Item = Game.backpack.items[0]
	var fake := func(miss: Dictionary, target := "enemy") -> Dictionary:
		return {"id": "base:blade", "element": "metal", "cost": 0, "target": target, "hit": miss,
			"miss": miss, "power": 0.0, "tier": 0, "skills": [], "source": src, "wuxing": []}
	var reset := func():
		for e in [a, b]:
			e.hp = e.max_hp
			e.block = 0
			e.status = {}
		battle.player_status = {}

	reset.call()
	var dealt := battle._deal_damage(fake.call({}), a, {}, {"damage": 5, "hits": 3}, false)
	if dealt != 15:
		problems.append("hits 3 × 5 deu %d" % dealt)
	reset.call()
	a.block = 100
	if battle._deal_damage(fake.call({}), a, {}, {"damage": 6, "pierce": true}, false) != 6:
		problems.append("pierce não ignorou o bloqueio")
	reset.call()
	battle._deal_damage(fake.call({}), a, {}, {"damage": 10, "splash": 0.5}, false)
	if b.max_hp - b.hp != 5:
		problems.append("splash 0.5 de 10 deu %d no outro" % (b.max_hp - b.hp))
	reset.call()
	a.status = {Status.VULNERABLE: 1}
	if battle._deal_damage(fake.call({}), a, {}, {"damage": 10}, false) != 15:
		problems.append("Vulnerável não deu ×1.5")
	reset.call()
	battle.player_status = {Status.WEAK: 1, Status.STRENGTH: 2}
	if battle._deal_damage(fake.call({}), a, {}, {"damage": 10}, false) != 9:
		problems.append("Força 2 + Fraco deveriam dar (10+2)×0.75 = 9")

	# play(): alvos, status, Força, compra e energia
	reset.call()
	var card: Dictionary = fake.call({"damage": 4, "all_enemies": true, "poison": 3, "weak": 2})
	battle.hand.append(card)
	battle.play(card, a, {}, false)
	if a.hp == a.max_hp or b.hp == b.max_hp:
		problems.append("all_enemies não acertou os dois")
	if Status.amount(b.status, "poison") != 3 or Status.amount(b.status, "weak") != 2:
		problems.append("status não foi aplicado em todos: %s" % b.status)
	var self_card: Dictionary = fake.call({"strength": 2, "draw": 2, "energy": 2}, "self")
	battle.hand.append(self_card)
	var hand_before := battle.hand.size() - 1
	var energy_before := battle.energy
	battle.play(self_card, null, {}, false)
	if Status.amount(battle.player_status, "strength") != 2:
		problems.append("Força não foi para o jogador")
	if battle.hand.size() != hand_before + 2 or battle.energy != energy_before + 2:
		problems.append("compra/energia: mão %d (esperado %d), energia %d (esperado %d)" % [
			battle.hand.size(), hand_before + 2, battle.energy, energy_before + 2])

	# turno do inimigo: veneno nele, Fraco reduz o ataque e os moves aplicam status no jogador
	reset.call()
	a.status = {Status.POISON: 3, Status.WEAK: 1}
	var move := {"id": "test", "attack": 10, "weak": 2, "vulnerable": 1, "poison": 2, "strength": 1}
	var expected := maxi(0, int(round(10 * 0.75)) - Game.armor())
	if battle.enemy_hit_damage(a, move) != expected:
		problems.append("ataque do inimigo Fraco: %d (esperado %d)" % [battle.enemy_hit_damage(a, move), expected])
	a.intent = move
	var hp_a := a.hp
	battle.block = 0
	battle._enemy_act(a)
	if hp_a - a.hp != 3 or Status.amount(a.status, "poison") != 2:
		problems.append("veneno no inimigo: -%d de vida, sobrou %d" % [hp_a - a.hp, Status.amount(a.status, "poison")])
	if Status.amount(a.status, "weak") != 0 or Status.amount(a.status, "strength") != 1:
		problems.append("fim do turno do inimigo: %s" % a.status)
	if Status.amount(battle.player_status, "weak") != 2 or Status.amount(battle.player_status, "poison") != 2:
		problems.append("status do move não foram para o jogador: %s" % battle.player_status)
	var hp_p := Game.player_hp
	battle.hand.clear()
	battle.start_turn()
	if hp_p - Game.player_hp != 2:
		problems.append("veneno no jogador tirou %d (esperado 2)" % (hp_p - Game.player_hp))
	battle.end_turn()
	if Status.amount(battle.player_status, "weak") != 1:
		problems.append("Fraco do jogador não caiu 1 no fim do turno dele")

	# conteúdo: toda carta nova está em algum item e passou pela validação sem perder chaves
	var in_items := []
	for d in Registry.all("items"):
		in_items.append_array(d.get("cards", []))
	var slots := []                       # cartas que só chegam por sorteio de tag
	for d in Registry.all("items"):
		slots.append_array(d.get("random_cards", []))
	for c in Registry.all("cards"):
		if slots.any(func(slot): return ItemFactory.card_matches(c, slot)):
			in_items.append(c.id)
	for c in Registry.all("cards"):
		if c.id.begins_with("base:") and not c.id in in_items and not c.get("token", false):
			if c.hit.keys().any(func(k): return not k in ["damage", "block", "heal"]):
				problems.append("carta %s não está em nenhum item" % c.id)
	Game.new_run()
	print("Efeitos de carta e status: ", "ok" if problems.is_empty() else problems)


## Requisitos: afixos e skills sorteados sempre fazem sentido no item (elemento das
## cartas, item com cartas). Também lista itens do conteúdo cujas skills FIXAS não fazem.
func _check_requirements() -> void:
	var problems := []
	# "{element}" vira o elemento da referência (Fúria Elemental com element "wood")
	var wood_fury := Skills.resolve({"skill": "base:elemental_fury", "element": "wood"})
	if ItemFactory.meets_requirements(wood_fury, ["base:blade"]):
		problems.append("Fúria de Madeira aceita num item só com carta de Metal")
	if not ItemFactory.meets_requirements(wood_fury, ["base:blade", "base:sprout"]):
		problems.append("Fúria de Madeira recusada num item com carta de Madeira")
	if ItemFactory.meets_requirements(Skills.resolve("base:sharp"), []):
		problems.append("Afiado (cards: true) aceito num item sem cartas")
	if ItemFactory.meets_requirements({"requires": {"elements": ["fire", "water"]}}, ["base:blade"]):
		problems.append("requires.elements ignorado")
	if not ItemFactory.meets_requirements({"element": "wood"}, ["base:blade"]):
		problems.append("skill sem requires foi recusada (a regra não é mais deduzida)")
	if ItemFactory.affix_fits(Registry.get_def("affixes", "base:verdant"), ["base:blade"]):
		problems.append("afixo Verdejante aceito num item só com carta de Metal")
	# requires mal escrito: o Registry avisa e tira só o requires
	var before := Registry.warnings.size()
	var bad := {"id": "test:bad", "requires": {"elements": ["fogo"], "card": true}}
	Registry._check_requires(bad)
	if bad.has("requires") or Registry.warnings.size() == before:
		problems.append("requires inválido não foi avisado e removido")
	Registry.warnings.resize(before)
	var rolled := 0
	for i in 3000:
		var item := ItemFactory.random_loot(-1)
		if item == null or item.is_gem() or item.is_gold():
			continue
		for a in item.affixes:
			rolled += 1
			if not ItemFactory.affix_fits(a, item.cards):
				problems.append("%s: afixo %s sem requisito" % [item.display_name(), a.id])
		for ref in item.extra_skills:
			rolled += 1
			if not ItemFactory.meets_requirements(Skills.resolve(ref), item.cards):
				problems.append("%s: skill %s sem requisito" % [item.display_name(), ref])
		if problems.size() > 5:
			break
	var fixed := []
	for d in Registry.all("items"):
		if d.get("kind", "item") != "item":
			continue
		for ref in d.get("skills", []):
			if not ItemFactory.meets_requirements(Skills.resolve(ref), d.get("cards", [])):
				fixed.append("%s (%s)" % [d.id, Skills.resolve(ref).get("id", "?")])
	print("Requisitos de afixos e skills: ", "ok" if problems.is_empty() else problems,
		" (%d sorteios conferidos)" % rolled)
	if not fixed.is_empty():
		print("  itens com skill fixa que não bate com as cartas: ", fixed)


## Wu Xing entre itens vizinhos: +1 por vizinho que gera o elemento da carta, -1 por
## vizinho que a controla. Itens de teste de 1 casa, com uma carta de cada elemento.
func _check_wuxing_items() -> void:
	var problems := []
	var cases := [["fire", ["wood"], 1], ["fire", ["water"], -1], ["fire", ["wood", "water"], 0],
		["fire", ["earth"], 0], ["earth", ["fire"], 1], ["earth", ["wood"], -1]]
	for c in cases:
		var got := Deck.wuxing_delta(c[0], c[1])
		if got != c[2]:
			problems.append("%s com vizinho %s: %d (esperado %d)" % [c[0], c[1], got, c[2]])

	Game.new_run()
	Game.backpack.items.clear()
	var fire := _one_cell_item("fire")
	var wood := _one_cell_item("wood")
	var water := _one_cell_item("water")
	var earth := _one_cell_item("earth")
	Game.backpack.place(fire, Vector2i(1, 1))
	var power := func(item): return Deck.build(Game.backpack).filter(func(k): return k.source == item)[0].power
	var alone: float = power.call(fire)
	Game.backpack.place(wood, Vector2i(0, 1))            # Madeira alimenta Fogo
	if power.call(fire) - alone != 1:
		problems.append("Madeira vizinha deu %+d ao Fogo (esperado +1)" % (power.call(fire) - alone))
	Game.backpack.place(water, Vector2i(2, 1))           # Água controla Fogo
	if power.call(fire) - alone != 0:
		problems.append("Madeira + Água vizinhas deram %+d ao Fogo (esperado 0)" % (power.call(fire) - alone))
	Game.backpack.place(earth, Vector2i(5, 4))           # longe: não conta
	var earth_alone: float = power.call(earth)
	Game.backpack.remove(earth)
	Game.backpack.place(earth, Vector2i(1, 2))           # embaixo do Fogo: Fogo gera Terra
	if power.call(earth) - earth_alone != 1:
		problems.append("Fogo vizinho deu %+d à Terra (esperado +1)" % (power.call(earth) - earth_alone))
	var card: Dictionary = Deck.build(Game.backpack).filter(func(k): return k.source == fire)[0]
	if card.wuxing.size() != 2:
		problems.append("a carta de Fogo devia listar 2 vizinhos no wuxing, listou %d" % card.wuxing.size())
	Game.new_run()
	print("Wu Xing entre itens: ", "ok" if problems.is_empty() else problems)


## Item de teste: 1 casa, comum, com a primeira carta do jogo base desse elemento.
func _one_cell_item(element: String) -> Item:
	var card_id: String = Registry.all("cards").filter(func(c): return c.element == element)[0].id
	return Item.new({"id": "test:" + element, "shape": [[0, 0]], "cards": [card_id], "color": "#888888"})


## Chão sem grade e recompensa flutuando: guardar `picks` opções na mochila some com as outras.
func _check_floating_rewards() -> void:
	var problems := []
	Game.new_run()
	# chão: auto_place espalha sem sobrepor enquanto houver espaço; place não deixa sair da área
	var placed := []
	for i in 4:
		var it := ItemFactory.random_loot(-1)
		Game.drop_to_floor(it)
		placed.append(it)
	for a in placed:
		for b in placed:
			if a != b and Game.floor_area._overlaps(a, a.floor_pos) and _same_spot(a, b):
				problems.append("auto_place sobrepôs itens com espaço sobrando")
	Game.floor_area.place(placed[0], Vector2(99, 99))
	var extent := FloorArea._extent(placed[0])
	if placed[0].floor_pos.x + extent.x > Game.floor_area.size.x + 0.01 or placed[0].floor_pos.y + extent.y > Game.floor_area.size.y + 0.01:
		problems.append("place deixou o item sair da área")
	Game.clear_floor()

	# escolha: as opções ficam presas na área de ofertas; pegar conta, devolver volta
	# para o lugar, e nada some até confirmar
	var options := _fake_reward(3, 1)
	var home: Vector2 = options[1].home_pos
	Game.backpack.items.clear()
	if not Game.take_option(options[0]) or Game.picks_left() != 0:
		problems.append("pegar 1 de 1 falhou")
	if Game.take_option(options[1]):
		problems.append("pegou mais que o limite")
	if options[0] in Game.offer_area.items:
		problems.append("opção pega continuou na área de ofertas")
	Game.return_option(options[0])
	if Game.picks_left() != 1 or not options[0] in Game.offer_area.items or options[0].floor_pos != options[0].home_pos:
		problems.append("devolver não pôs a opção de volta no lugar")
	Game.offer_area.remove(options[1])
	Game.backpack.auto_place(options[1])
	Game.claim_rewards()                     # entrou na mochila: conta como pega
	if Game.picks_left() != 0 or options[1].home_pos != home:
		problems.append("claim_rewards não contou a opção que entrou na mochila")
	if not options[2] in Game.offer_area.items:
		problems.append("as outras sumiram antes de confirmar")
	Game.confirm_rewards()
	if not Game.pending_reward.is_empty() or options[0] in Game.offer_area.items or options[2] in Game.offer_area.items:
		problems.append("confirmar não tirou as opções que sobraram")
	if not options[1] in Game.backpack.items:
		problems.append("a escolhida saiu da mochila ao confirmar")

	# chefe: 5 opções, pega 2
	Game.backpack.items.clear()
	options = _fake_reward(5, 2)
	for k in 2:
		Game.offer_area.remove(options[k])
		Game.backpack.auto_place(options[k])
		Game.take_option(options[k])
	if Game.picks_left() != 0 or not options[4] in Game.offer_area.items:
		problems.append("pegar 2 de 2: limite ou ofertas erradas")

	# fechar sem escolher: as opções somem
	options = _fake_reward(3, 1)
	Game.end_reward()
	if options.any(func(o): return o in Game.offer_area.items or o in Game.floor_area.items):
		problems.append("end_reward não tirou as opções")
	Game.new_run()
	print("Chão e recompensa flutuante: ", "ok" if problems.is_empty() else problems)


func _fake_reward(n: int, picks: int) -> Array:
	Game.clear_floor()
	var options := []
	for i in n:
		var it := ItemFactory.random_loot(-1)
		options.append(it)
		Game.offer(Game.offer_area, it)
	Game.pending_reward = {"options": options.duplicate(), "picks": picks, "taken": []}
	return options


func _same_spot(a: Item, b: Item) -> bool:
	for oa in a.shape:
		for ob in b.shape:
			if Rect2(a.floor_pos + Vector2(oa), Vector2.ONE).intersects(Rect2(b.floor_pos + Vector2(ob), Vector2.ONE)):
				return true
	return false


## Itens de moeda: Avareza conta moedas vizinhas; Guarda Dourada conta o ouro total.
func _check_coin_items() -> void:
	var problems := []
	Game.new_run()
	Game.backpack.items.clear()
	var scale := ItemFactory.create("base:money_changer_scale", 0)
	Game.backpack.place(scale, Vector2i(1, 1))           # ocupa (1,1) e (2,1)
	var power := func(): return Deck.build(Game.backpack).filter(func(c): return c.source == scale)[0].power
	var alone: float = power.call()
	var left: Item = ItemFactory.coins(10)[0]
	var below: Item = ItemFactory.coins(10)[0]
	Game.backpack.place(left, Vector2i(0, 1))
	Game.backpack.place(below, Vector2i(2, 2))
	var with_20: float = power.call()
	if with_20 - alone != 1:
		problems.append("Avareza com 20 moedas vizinhas (2 pilhas de 10) deu +%s (esperado +1)" % (with_20 - alone))
	if not scale.uses_neighbors():
		problems.append("a Balança não marcou uses_neighbors")

	left.count = 45                                      # 55 moedas vizinhas -> +2
	var with_55: float = power.call()
	if with_55 - alone != 2:
		problems.append("Avareza com 55 moedas vizinhas deu +%s (esperado +2)" % (with_55 - alone))

	var far_coins: Item = ItemFactory.coins(40)[0]
	Game.backpack.place(far_coins, Vector2i(5, 4))       # longe da Balança: não entra na Avareza
	var with_far: float = power.call()
	if with_far - alone != 2:
		problems.append("Avareza contou moedas longe da Balança: +%s (esperado +2)" % (with_far - alone))

	var guard := ItemFactory.create("base:gilded_shield", 0)
	Game.backpack.place(guard, Vector2i(4, 2))
	var skill: Dictionary = guard.skills().filter(func(k): return k.id == "base:golden_guard")[0]
	var n := Skills.times(skill, guard, Game.backpack)   # 95 moedas na mochila -> 4
	if n != 4:
		problems.append("Guarda Dourada com 95 moedas: %d (esperado 4)" % n)
	if guard.uses_neighbors():
		problems.append("Guarda Dourada não usa vizinhos, mas marcou uses_neighbors")
	Game.new_run()
	print("Itens de moeda: ", "ok" if problems.is_empty() else problems)


## Mochila maior (alterna coluna e linha, ninguém sai do lugar) e tirar gema pagando.
func _check_expansion_and_gem_removal() -> void:
	var problems := []
	Game.new_run()
	var positions := {}
	for item in Game.backpack.items:
		positions[item] = item.pos
	var sizes := []
	for i in Shop.EXPAND_PRICES.size() + 1:
		Game.add_gold(500)
		var gold_before := Game.gold()
		var price := Game.expansion_price()
		var ok := Game.buy_expansion()
		if ok and Game.gold() != gold_before - price:
			problems.append("expansão %d cobrou %d (esperado %d)" % [i, gold_before - Game.gold(), price])
		sizes.append(Game.backpack.size)
	var expected := [Vector2i(7, 5), Vector2i(7, 6), Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 7)]
	if sizes != expected:
		problems.append("tamanhos %s (esperado %s)" % [sizes, expected])
	if Game.expansion_price() != -1:
		problems.append("ainda vende expansão no tamanho máximo")
	for item in positions:
		if item.pos != positions[item]:
			problems.append("%s mudou de lugar" % item.display_name())

	# tirar gema na loja: cobra, destrói a gema e a vida acompanha
	var host: Item = ItemFactory.random_loot(-1)
	while host.free_sockets() == 0:
		host = ItemFactory.random_loot(-1)
	var gem: Item = null
	for d in Registry.all("items"):
		if d.get("kind", "item") == "gem":
			gem = ItemFactory.create(d.id, 0)
	host.gems.append(gem)
	Game.backpack.auto_place(host)
	Game.sync_max_hp()
	if Game.socketed_gems().filter(func(p): return p.gem == gem).is_empty():
		problems.append("socketed_gems não achou a gema")
	var gold_before := Game.gold()
	if not Game.shop_remove_gem(host, gem) or gem in host.gems:
		problems.append("não tirou a gema")
	if Game.gold() != gold_before - Shop.GEM_REMOVE_PRICE:
		problems.append("tirar gema cobrou %d" % (gold_before - Game.gold()))
	if gem in Game.backpack.items or gem in Game.floor_area.items:
		problems.append("a gema não foi destruída")
	Game.new_run()
	print("Expansão e remoção de gema: ", "ok" if problems.is_empty() else problems)


## Gema solta na mochila: cabe, mas não dá atributo, skill, carta nem conta como vizinho.
func _check_stored_gems() -> void:
	var problems := []
	Game.new_run()
	var gem: Item = null
	for d in Registry.all("items"):
		if d.get("kind", "item") == "gem":
			var g := ItemFactory.create(d.id, 0)
			if g and (not g.stats().is_empty() or not g.skills().is_empty()):
				gem = g
				break
	if gem == null:
		print("Gemas guardadas: nenhuma gema com efeito para testar")
		return
	var stats_before := {}
	for k in Skills.STATS:
		stats_before[k] = Game.stat_total(k)
	var deck_before := Deck.build(Game.backpack).size()
	var neighbors_before := {}
	for item in Game.backpack.items:
		neighbors_before[item] = Game.backpack.neighbors(item).size()
	if not Game.backpack.auto_place(gem):
		problems.append("a gema não coube na mochila")
	for k in Skills.STATS:
		if Game.stat_total(k) != stats_before[k]:
			problems.append("gema solta mudou %s" % k)
	if Deck.build(Game.backpack).size() != deck_before:
		problems.append("gema solta mudou o deck")
	for item in neighbors_before:
		if Game.backpack.neighbors(item).size() != neighbors_before[item]:
			problems.append("gema solta contou como vizinha de %s" % item.display_name())
	# encaixada num socket ela volta a valer
	var host: Item = null
	for item in Game.backpack.active_items():
		if item.free_sockets() > 0:
			host = item
	if host == null:
		host = ItemFactory.random_loot(-1)
		while host.free_sockets() == 0:
			host = ItemFactory.random_loot(-1)
		Game.backpack.items.clear()
		Game.backpack.auto_place(host)
	var host_stats := host.stats().duplicate()
	Game.backpack.remove(gem)
	host.gems.append(gem)
	if host.stats() == host_stats and not gem.stats().is_empty():
		problems.append("gema encaixada não somou atributos")
	Game.new_run()
	print("Gemas guardadas: ", "ok" if problems.is_empty() else problems)


## Vida máxima: a vida atual acompanha só a diferença, nunca enche, nunca mata.
func _check_max_hp_sync() -> void:
	var problems := []
	Game.new_run()
	var item: Item = null
	for d in Registry.all("items"):
		var candidate := ItemFactory.create(d.id, 0)
		if candidate and candidate.stats().get("max_hp", 0.0) >= 2 and not candidate.is_gem():
			item = candidate
			break
	if item == null:
		print("Vida máxima: nenhum item com vida para testar")
		return
	Game.backpack.items.clear()              # mochila vazia: o item sempre cabe
	Game.sync_max_hp()
	var base_max := Game.max_hp()
	Game.player_hp = 20
	Game.backpack.auto_place(item)
	Game.sync_max_hp()
	var delta := Game.max_hp() - base_max
	if Game.player_hp != 20 + delta:
		problems.append("colocar +%d de máxima deu vida %d (esperado %d)" % [delta, Game.player_hp, 20 + delta])
	Game.backpack.remove(item)
	Game.sync_max_hp()
	if Game.player_hp != 20:
		problems.append("tirar o item deu vida %d (esperado 20)" % Game.player_hp)
	Game.player_hp = 1
	Game.backpack.auto_place(item)
	Game.sync_max_hp()
	Game.backpack.remove(item)
	Game.sync_max_hp()
	if Game.player_hp != 1:
		problems.append("com 1 de vida, colocar e tirar deu %d (esperado 1)" % Game.player_hp)
	Game.player_hp = Game.max_hp()
	Game.bonus_max_hp += 4
	Game.sync_max_hp()
	if Game.player_hp != Game.max_hp():
		problems.append("treinar com vida cheia deixou %d/%d" % [Game.player_hp, Game.max_hp()])
	Game.new_run()
	print("Vida máxima: ", "ok" if problems.is_empty() else problems)


## Tier da carta: a pergunta vem do tier dela enquanto houver nova; esgotado, vem de um
## tier vizinho (acima ou abaixo), e só essa diferença mexe no dano (±15% por tier).
func _check_tier_shift() -> void:
	var problems := []
	QuestionStats.reset()
	var card := {"tier": 2}                        # rara: pede ★★★
	for element in Elements.ALL:
		var pool := QuestionBank.pool_for_element(element)
		var same := pool.filter(func(q): return QuestionBank.tier(q) == 3)
		if same.is_empty():
			continue
		var asked := {}
		for i in same.size():
			var q := QuestionBank.pick(element, QuestionBank.card_tier(card), asked)
			if QuestionBank.shift(card, q) != 0:
				problems.append("%s: saiu ★%d com ★★★ ainda disponível" % [element, QuestionBank.tier(q)])
				break
			asked[q.id] = i
		var next := QuestionBank.pick(element, QuestionBank.card_tier(card), asked)
		if absi(QuestionBank.shift(card, next)) != 1:
			problems.append("%s: esgotado o ★★★, veio ★%d (esperado ★★ ou ★★★★)" % [element, QuestionBank.tier(next)])
	# a conta: +1 tier dá +15%, −1 dá −15%, 0 não entra
	var battle := Battle.new({"enemies": ["base:empty_armor"], "kind": "fight"}, Game.backpack)
	var attacks := (battle.hand + battle.draw_pile).filter(
		func(c): return c.target == "enemy" and c.hit.get("damage", 0) > 0)
	var attack: Dictionary = attacks[0] if not attacks.is_empty() else {}
	if not attack.is_empty():
		var e: Enemy = battle.enemies[0]
		for shift in [-1, 0, 1]:
			var calc: Dictionary = battle.damage_calc(attack, e, attack.hit, true, shift)
			var question_bonus: Array = calc.bonuses.filter(func(b): return b.name == tr("battle.calc.question") % shift)
			if shift == 0 and not question_bonus.is_empty():
				problems.append("bônus de pergunta no tier da carta")
			if shift != 0 and (question_bonus.is_empty() or not is_equal_approx(question_bonus[0].pct, 0.15 * shift)):
				problems.append("shift %d: bônus %s" % [shift, question_bonus])
		e.block = 0
		if int(attack.hit.get("hits", 1)) == 1 and float(attack.hit.get("damage2", 0)) <= 0.0:
			var expected_loss: int = mini(e.hp, battle.damage_calc(attack, e, attack.hit, true, 0, true).per_hit)
			var got_loss: int = battle.preview_hp_loss(attack, e, true)
			if got_loss != expected_loss:
				problems.append("preview_hp_loss deu %d (esperado %d, shift = 0)" % [got_loss, expected_loss])
	print("Tier da carta: ", "ok" if problems.is_empty() else problems)


## Camada pessoal: confere a fórmula com a tabela do design e os casos extremos.
func _check_personal_difficulty() -> void:
	var problems := []
	var q: Dictionary = {}
	for d in range(1, QuestionBank.MAX_TIER + 1):
		var found := Registry.all("questions").filter(func(x): return int(x.get("difficulty", 1)) == d)
		if found.is_empty():
			continue
		q = found[0]
		QuestionStats.reset()
		if QuestionBank.tier(q) != d:
			problems.append("sem dados, difficulty %d deu tier %d" % [d, QuestionBank.tier(q)])
	# difficulty 1 errada 6 vezes: s = 0,325; m_f = 0,675·0,85 = 0,574 -> ★★★ (sobe 2)
	# difficulty 5 certa 6 vezes: m_f = 0,675·0,25 + 0,325 = 0,494 -> ★★★ (desce 2)
	# difficulty 5 certa 1000 vezes: s -> 0,65; m_f ≈ 0,354·0,25 + 0,646 = 0,735 -> ★★ (o global segura)
	# difficulty 2 certa 3 vezes: s = 0,217; m_f = 0,783·0,70 + 0,217 = 0,765 -> ★★ (ainda)
	var cases := [[1, 6, false, 3], [5, 6, true, 3], [5, 1000, true, 2], [2, 3, true, 2]]
	for c in cases:
		var found := Registry.all("questions").filter(func(x): return int(x.get("difficulty", 1)) == c[0])
		if found.is_empty():
			continue
		q = found[0]
		QuestionStats.reset()
		for i in c[1]:
			QuestionStats.record(q, c[2])
		var got := QuestionBank.tier(q)
		if got != c[3]:
			problems.append("difficulty %d, %d× %s: tier %d (esperado %d, m_f %.3f)" % [
				c[0], c[1], "certa" if c[2] else "errada", got, c[3], QuestionBank.expected_accuracy(q)])
	# pergunta editada: o hash muda e o histórico some
	QuestionStats.reset()
	QuestionStats.record(q, true)
	var edited := q.duplicate()
	edited.question = str(q.question) + " (editada)"
	QuestionStats._hashes.erase(q.id)
	if QuestionStats.seen(edited) != 0:
		problems.append("pergunta editada manteve o histórico")
	QuestionStats._hashes.erase(q.id)
	QuestionStats.reset()
	print("Dificuldade pessoal: ", "ok" if problems.is_empty() else problems)


func _check_maps() -> void:
	var problems := []
	var fights := 0
	var multi := 0
	var mixed := 0
	var pair_fights := 0
	var zone1_fights := 0
	var zone1_multi := 0
	for i in 40:
		var world := WorldMap.new(Game.ZONES_PER_RUN, Game.BOSS_EVERY, Game.WORLD_COLUMNS)
		problems.append_array(_map_problems(world, false))
		for layer in world.layers:
			for zone in layer:
				var zone_map := ZoneMap.new(zone, Game.ZONE_FLOORS, Game.ZONE_COLUMNS)
				problems.append_array(_map_problems(zone_map, true))
				if not zone_map.layers.any(func(zl): return zl.any(func(n): return n.kind == "elite")):
					problems.append("zona sem elite opcional")
				if zone_map.layers.back()[0].kind not in ["miniboss", "boss"]:
					problems.append("zona termina em %s" % zone_map.layers.back()[0].kind)
				for zl in zone_map.layers:
					for node in zl:
						if node.kind in Encounters.KINDS and node.encounter.is_empty():
							problems.append("luta sem encontro")
						elif node.layer == Game.ZONE_FLOORS - 2 and node.kind != "rest":
							problems.append("andar antes do fim sem descanso")
						elif node.kind == "fight":
							fights += 1
							if node.encounter.enemies.size() >= 2:
								multi += 1
							if zone.elements.size() == 2:
								pair_fights += 1
								if node.encounter._elements.size() == 2:
									mixed += 1
							if zone.level == 1:
								zone1_fights += 1
								if node.encounter.enemies.size() >= 2:
									zone1_multi += 1
	print("Mapas: 40 runs geradas, problemas: ", problems.size(), " ", problems.slice(0, 5))
	print("Lutas comuns: %d%% com 2+ inimigos (zona 1: %d%%), %d%% com os dois elementos da zona" % [
		100 * multi / fights, 100 * zone1_multi / zone1_fights, 100 * mixed / maxi(1, pair_fights)])


func _map_problems(map: LayeredMap, single_top: bool) -> Array:
	var found := []
	for layer in map.layers:
		var is_top: bool = layer[0].layer == map.layers.size() - 1
		if layer.size() < 3 and not (single_top and is_top):
			found.append("camada %d com %d nós" % [layer[0].layer, layer.size()])
		for node in layer:
			if not is_top:
				var limit: int = map.layers[node.layer + 1].size() if (single_top and node.layer == map.layers.size() - 2) else 3
				if node.next.size() < 1 or node.next.size() > limit:
					found.append("nó com %d ligações" % node.next.size())
				for to in node.next:
					var to_top: bool = single_top and node.layer + 1 == map.layers.size() - 1
					if absi(to - node.col) > 1 and not to_top:
						found.append("ligação longe: %d -> %d" % [node.col, to])
					for other in layer:
						for other_to in other.next:
							if (node.col < other.col and to > other_to) or (node.col > other.col and to < other_to):
								found.append("linhas cruzando")
			if node.layer > 0:
				var reached: bool = map.layers[node.layer - 1].any(func(p): return node.col in p.next)
				if not reached:
					found.append("nó sem entrada")
	return found


func _simulate_run(verbose: bool) -> String:
	Game.new_run(_bot.start_build(_start_build))   # os itens iniciais já começam na mochila
	_bot.setup()
	Game.choose_zone(_bot.pick_zone(Game.world.available()))
	_stats.zones += 1
	while true:
		Game.choose_node(_bot.pick_node(Game.zone_map.available()))   # anda: o chão some
		match Game.current_node().kind:
			"rest":
				_bot.visit_rest()
				continue
			"shop":
				_bot.visit_shop()
				continue
		var battle := Battle.new(Game.next_encounter(), Game.backpack, Game.enemy_scale())
		var hp_start := Game.player_hp
		var min_hp: int = _bot.play(battle)
		_count_fight(battle, min_hp)
		if Game.zone_number() <= 2:                 # comparar com o profile.json de quem joga
			_stats.early_fights = _stats.get("early_fights", 0) + 1
			_stats.early_taken = _stats.get("early_taken", 0) + maxi(0, hp_start - maxi(Game.player_hp, 0))
			_stats.early_dealt = _stats.get("early_dealt", 0) + battle.enemies.reduce(func(a, e): return a + e.max_hp - maxi(e.hp, 0), 0)
			_stats.early_turns = _stats.get("early_turns", 0) + battle.turn
		if verbose:
			print("Zona %d (%s) andar %d %s: %s -> %s em %d turnos | vida %d/%d | ouro %d" % [
				Game.zone_number(), "+".join(Game.current_zone().elements), Game.floor_number(),
				Game.current_node().kind, Encounters.enemy_names(Game.next_encounter()),
				battle.state(), battle.turn, maxi(Game.player_hp, 0), Game.max_hp(), Game.gold()])
		if battle.state() != "won":
			if "--deaths" in OS.get_cmdline_user_args():
				var deck := Deck.build(Game.backpack)
				var left := battle.enemies.map(func(e): return "%s %d/%d" % [e.display_name(), maxi(e.hp, 0), e.max_hp])
				print("  morte: zona %d (nível %d) andar %d %s · %d turnos · entrou com %d de vida · vida máx %d · deck %d cartas, poder médio %.1f, itens %d · gemas soltas %d · inimigos: %s" % [
					Game.zone_number(), int(Game.current_zone().get("level", 0)), Game.floor_number(), Game.current_node().kind,
					battle.turn, hp_start, Game.max_hp(), deck.size(),
					deck.reduce(func(a, c): return a + float(c.power), 0.0) / maxi(deck.size(), 1),
					Game.backpack.items.size(), Game.backpack.items.filter(func(i): return i.is_gem()).size(), ", ".join(left)])
			return "zona %d andar %d" % [Game.zone_number(), Game.floor_number()]
		var result := Game.finish_fight()
		if result.next == "victory":
			return "won"
		# recompensa: as opções flutuam; o bot guarda o que quer do chão e escolhe as opções
		_stats.rewards += 1
		_bot.store_floor()
		_bot.take_offers()
		Game.end_reward()
		if result.next == "world_map":
			Game.choose_zone(_bot.pick_zone(Game.world.available()))
			_stats.zones += 1
	return "?"


## Contadores de uma luta: vida mínima, dano de status e dano total nos inimigos.
func _count_fight(battle: Battle, min_hp: int) -> void:
	_stats.fights += 1
	if min_hp < Game.max_hp() * 0.5:
		_stats.below_half += 1
	if min_hp < Game.max_hp() * 0.25:
		_stats.below_quarter += 1
	for id in battle.status_damage:
		_stats.status_damage[id] = int(_stats.status_damage.get(id, 0)) + battle.status_damage[id]
	for e in battle.enemies:
		_stats.damage += e.max_hp - maxi(e.hp, 0)
