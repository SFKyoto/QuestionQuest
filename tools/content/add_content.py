"""Acrescenta conteúdo novo aos JSON do pack base e as traduções aos CSVs.

Uso (na raiz do projeto):  python tools/content/add_content.py
Entradas cujo id já existe são puladas, então dá para acrescentar itens às listas e rodar de novo.
"""
import csv, json, os, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

SKILLS = [
    ({"id": "base:inferno", "trigger": "calc_damage", "effect": "mult_damage", "element": "fire", "value": 0.25, "rarity": "base:rare", "requires": {"elements": ["{element}"]}},
     ("Inferno", "Inferno"), ("+{value_pct}% de dano em cartas de {element}", "+{value_pct}% damage on {element} cards")),
    ({"id": "base:tidal_grace", "trigger": "answer_correct", "effect": "heal", "element": "water", "value": 3, "rarity": "base:uncommon", "requires": {"elements": ["{element}"]}},
     ("Graça da Maré", "Tidal Grace"), ("ao acertar uma carta de {element}, cura {value}", "on a correct {element} card, heal {value}")),
    ({"id": "base:bark_skin", "trigger": "turn_start", "effect": "gain_block", "per": "adjacent", "value": 2, "rarity": "base:rare"},
     ("Casca", "Bark Skin"), ("no início do turno, {value} de bloqueio por vizinho", "at turn start, {value} block per neighbor")),
    ({"id": "base:iron_will", "trigger": "passive", "effect": "add_stat", "stat": "armor", "value": 1, "rarity": "base:uncommon"},
     ("Vontade de Ferro", "Iron Will"), ("+{value} de armadura", "+{value} armor")),
    ({"id": "base:inspiration", "trigger": "turn_start", "effect": "gain_energy", "chance": 0.25, "value": 1, "rarity": "base:epic"},
     ("Inspiração", "Inspiration"), ("no início do turno, {chance_pct}% de chance de +{value} de energia", "at turn start, {chance_pct}% chance of +{value} energy")),
    ({"id": "base:second_wind", "trigger": "answer_wrong", "effect": "heal", "value": 2, "rarity": "base:common"},
     ("Fôlego", "Second Wind"), ("ao errar, cura {value}", "on a wrong answer, heal {value}")),
    ({"id": "base:stone_heart", "trigger": "passive", "effect": "add_stat", "stat": "max_hp", "value": 15, "rarity": "base:rare"},
     ("Coração de Pedra", "Stone Heart"), ("+{value} de vida máxima", "+{value} max health")),
    ({"id": "base:evasion", "trigger": "enemy_attack", "effect": "reduce_damage", "chance": 0.3, "value": 5, "rarity": "base:rare"},
     ("Esquiva", "Evasion"), ("{chance_pct}% de chance de reduzir um ataque em {value}", "{chance_pct}% chance to reduce an attack by {value}")),
    ({"id": "base:frenzy", "trigger": "calc_damage", "effect": "add_damage", "min_combo": 4, "value": 8, "rarity": "base:epic"},
     ("Frenesi", "Frenzy"), ("+{value} de dano com combo {min_combo} ou mais", "+{value} damage at combo {min_combo} or higher")),
    ({"id": "base:fortress", "trigger": "turn_start", "effect": "gain_block", "value": 5, "rarity": "base:epic"},
     ("Fortaleza", "Fortress"), ("no início do turno, ganha {value} de bloqueio", "at turn start, gain {value} block")),
    ({"id": "base:bloodthirst", "trigger": "answer_correct", "effect": "heal", "min_combo": 3, "value": 4, "rarity": "base:rare"},
     ("Sede de Sangue", "Bloodthirst"), ("ao acertar com combo {min_combo}+, cura {value}", "on a correct answer at combo {min_combo}+, heal {value}")),
    ({"id": "base:legend", "trigger": "calc_damage", "effect": "mult_damage", "value": 0.35, "rarity": "base:legendary"},
     ("Lenda", "Legend"), ("+{value_pct}% de dano em todas as cartas", "+{value_pct}% damage on all cards")),
    ({"id": "base:phoenix", "trigger": "answer_wrong", "effect": "keep_combo", "rarity": "base:legendary"},
     ("Fênix", "Phoenix"), ("errar nunca zera o combo", "wrong answers never reset the combo")),
    ({"id": "base:colossus", "trigger": "passive", "effect": "add_stat", "stat": "max_hp", "value": 30, "rarity": "base:legendary"},
     ("Colosso", "Colossus"), ("+{value} de vida máxima", "+{value} max health")),
    # moedas: "per": "adjacent_gold" conta a quantidade de moedas vizinhas; "per": "gold" conta o ouro da mochila
    ({"id": "base:avarice", "trigger": "build_deck", "effect": "power_self", "per": "adjacent_gold", "per_amount": 20, "value": 1, "rarity": "base:uncommon", "requires": {"cards": True}},
     ("Avareza", "Avarice"), ("+{value} de poder nas cartas deste item a cada {per_amount} moedas vizinhas", "+{value} power on this item's cards per {per_amount} adjacent coins")),
    ({"id": "base:golden_guard", "trigger": "turn_start", "effect": "gain_block", "per": "gold", "per_amount": 20, "value": 1, "rarity": "base:rare"},
     ("Guarda Dourada", "Golden Guard"), ("no início do turno, {value} de bloqueio a cada {per_amount} moedas na mochila", "at turn start, {value} block per {per_amount} coins in the backpack")),
    # --- 27/11: skills de relíquia (não sorteadas em itens: "random": False)
    ({"id": "base:relic_start_status", "trigger": "battle_start", "effect": "gain_status", "status": "base:strength", "value": 1, "random": False, "rarity": "base:rare"},
     ("Preparo", "Preparation"), ("no início da luta, você ganha {value} de {status_name}", "at battle start, you gain {value} {status_name}")),
    ({"id": "base:relic_start_enemy_status", "trigger": "battle_start", "effect": "enemy_status", "status": "base:poison", "value": 1, "random": False, "rarity": "base:rare"},
     ("Maldição Inicial", "Opening Curse"), ("no início da luta, todos os inimigos ganham {value} de {status_name}", "at battle start, every enemy gains {value} {status_name}")),
    ({"id": "base:relic_turn_status", "trigger": "turn_start", "effect": "gain_status", "status": "base:strength", "value": 1, "random": False, "rarity": "base:rare"},
     ("Ritual", "Ritual"), ("no início do turno, você ganha {value} de {status_name}", "at turn start, you gain {value} {status_name}")),
    ({"id": "base:relic_turn_enemy_status", "trigger": "turn_start", "effect": "enemy_status", "status": "base:burn", "value": 1, "random": False, "rarity": "base:rare"},
     ("Aura", "Aura"), ("no início do turno, todos os inimigos ganham {value} de {status_name}", "at turn start, every enemy gains {value} {status_name}")),
    ({"id": "base:relic_wrong_pain", "trigger": "answer_wrong", "effect": "heal", "value": -3, "random": False, "rarity": "base:rare"},
     ("Preço do Erro", "Price of Failure"), ("ao errar uma pergunta, sua vida muda em {value}", "on a wrong answer, your HP changes by {value}")),
]

CARDS = [
    # --- 27/11: carta da Balança do Cambista (a Lâmina passou a ser só de espada e adaga)
    ({"id": "base:coin_toss", "element": "metal", "cost": 1, "target": "enemy", "tags": ["coin"], "item_tags": ["tool", "trinket"], "hit": {"damage": 6}, "miss": {"damage": 2}}, ("Moeda Arremessada", "Coin Toss")),
    ({"id": "base:thorn_lash", "element": "wood", "cost": 1, "target": "enemy", "hit": {"damage": 6, "block": 2}, "miss": {"damage": 2}}, ("Chicote de Espinhos", "Thorn Lash")),
    ({"id": "base:overgrowth", "element": "wood", "cost": 2, "target": "self", "hit": {"block": 12, "heal": 4}, "miss": {"block": 4}}, ("Matagal", "Overgrowth")),
    ({"id": "base:ember_rain", "element": "fire", "cost": 1, "target": "enemy", "hit": {"damage": 9}, "miss": {"damage": 0}}, ("Chuva de Brasas", "Ember Rain")),
    ({"id": "base:fireball", "element": "fire", "cost": 2, "target": "enemy", "hit": {"damage": 20}, "miss": {"damage": 4}}, ("Bola de Fogo", "Fireball")),
    ({"id": "base:boulder", "element": "earth", "cost": 2, "target": "enemy", "hit": {"damage": 14, "block": 6}, "miss": {"block": 4}}, ("Rochedo", "Boulder")),
    ({"id": "base:tremor", "element": "earth", "cost": 1, "target": "enemy", "hit": {"damage": 6}, "miss": {"damage": 3}}, ("Tremor", "Tremor")),
    ({"id": "base:riposte", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 5, "block": 5}, "miss": {"block": 2}}, ("Contra-ataque", "Riposte")),
    ({"id": "base:execution", "element": "metal", "cost": 3, "target": "enemy", "hit": {"damage": 30}, "miss": {"damage": 0}}, ("Execução", "Execution")),
    ({"id": "base:mist", "element": "water", "cost": 1, "target": "self", "hit": {"block": 6, "heal": 3}, "miss": {"block": 2}}, ("Névoa", "Mist")),
    ({"id": "base:torrent", "element": "water", "cost": 2, "target": "enemy", "hit": {"damage": 17}, "miss": {"damage": 5}}, ("Torrente", "Torrent")),
    # --- leva de 26/11: efeitos novos. Identidade (como no MTG): cada elemento tem os seus
    # efeitos principais; os outros aparecem menos e mais fracos.
    #   Madeira: veneno, cura (+ Força) · Fogo: golpes, área, splash (+ Força)
    #   Terra: bloqueio, Fraco (+ área fraca) · Metal: perfurar, Vulnerável (+ golpes)
    #   Água: compra, energia (+ Fraco, área)
    ({"id": "base:venom_thorns", "element": "wood", "cost": 1, "target": "enemy", "hit": {"damage": 4, "poison": 3}, "miss": {"poison": 1}}, ("Espinhos Venenosos", "Venom Thorns")),
    ({"id": "base:spore_cloud", "element": "wood", "cost": 2, "target": "enemy", "hit": {"poison": 3, "all_enemies": True}, "miss": {"poison": 1, "all_enemies": True}}, ("Nuvem de Esporos", "Spore Cloud")),
    ({"id": "base:regrowth", "element": "wood", "cost": 1, "target": "self", "hit": {"heal": 6, "block": 2}, "miss": {"heal": 2}}, ("Rebrotar", "Regrowth")),
    ({"id": "base:deep_roots", "element": "wood", "cost": 2, "target": "self", "hit": {"strength": 2, "block": 6}, "miss": {"block": 4}}, ("Raízes Profundas", "Deep Roots")),
    ({"id": "base:twin_flames", "element": "fire", "cost": 1, "target": "enemy", "hit": {"damage": 5, "hits": 2}, "miss": {"damage": 2}}, ("Chamas Gêmeas", "Twin Flames")),
    ({"id": "base:firestorm", "element": "fire", "cost": 2, "target": "enemy", "hit": {"damage": 9, "all_enemies": True}, "miss": {"damage": 3, "all_enemies": True}}, ("Tempestade de Fogo", "Firestorm")),
    ({"id": "base:leaping_spark", "element": "fire", "cost": 1, "target": "enemy", "hit": {"damage": 7, "splash": 0.5}, "miss": {"damage": 2}}, ("Centelha Saltitante", "Leaping Spark")),
    ({"id": "base:kindle_rage", "element": "fire", "cost": 1, "target": "self", "hit": {"strength": 2}, "miss": {"strength": 1}}, ("Fúria Ardente", "Kindled Rage")),
    ({"id": "base:sand_blast", "element": "earth", "cost": 1, "target": "enemy", "hit": {"damage": 3, "weak": 2}, "miss": {"weak": 1}}, ("Areia nos Olhos", "Sand Blast")),
    ({"id": "base:earthquake", "element": "earth", "cost": 2, "target": "enemy", "hit": {"damage": 6, "weak": 1, "all_enemies": True}, "miss": {"damage": 2, "all_enemies": True}}, ("Terremoto", "Earthquake")),
    ({"id": "base:living_wall", "element": "earth", "cost": 2, "target": "self", "hit": {"block": 15}, "miss": {"block": 6}}, ("Muralha Viva", "Living Wall")),
    ({"id": "base:bedrock", "element": "earth", "cost": 1, "target": "self", "hit": {"block": 6, "strength": 1}, "miss": {"block": 3}}, ("Rocha-Mãe", "Bedrock")),
    ({"id": "base:lunge", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 7, "pierce": True}, "miss": {"damage": 2, "pierce": True}}, ("Estocada", "Lunge")),
    ({"id": "base:expose", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 4, "vulnerable": 2}, "miss": {"vulnerable": 1}}, ("Expor Brecha", "Expose")),
    ({"id": "base:double_strike", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 4, "hits": 2}, "miss": {"damage": 2}}, ("Golpe Duplo", "Double Strike")),
    ({"id": "base:piercing_edge", "element": "metal", "cost": 2, "target": "enemy", "hit": {"damage": 14, "pierce": True, "vulnerable": 1}, "miss": {"damage": 3, "pierce": True}}, ("Gume Perfurante", "Piercing Edge")),
    ({"id": "base:current", "element": "water", "cost": 1, "target": "self", "hit": {"draw": 2}, "miss": {"draw": 1}}, ("Correnteza", "Current")),
    ({"id": "base:high_tide", "element": "water", "cost": 1, "target": "self", "hit": {"energy": 2}, "miss": {"energy": 1}}, ("Maré Alta", "High Tide")),
    ({"id": "base:fog_bank", "element": "water", "cost": 1, "target": "enemy", "hit": {"damage": 4, "weak": 2, "draw": 1}, "miss": {"weak": 1}}, ("Banco de Névoa", "Fog Bank")),
    ({"id": "base:wave", "element": "water", "cost": 2, "target": "enemy", "hit": {"damage": 7, "draw": 1, "all_enemies": True}, "miss": {"damage": 2, "all_enemies": True}}, ("Onda", "Wave")),
    # --- 27/11: cartas com os status de cada elemento (efeito principal, buff, debuff
    # e uma de dois gumes, rara). Stacks por raridade: comum dá pouco, rara dá mais.
    # Terra: dano alto no acerto e 0 no erro. Água: custo >= 1, vários golpes.
    # Fogo
    ({"id": "base:scorch", "element": "fire", "cost": 1, "target": "enemy", "tags": ["spell"], "item_tags": ["magic", "dagger"], "hit": {"damage": 1, "burn": 6}, "miss": {"burn": 2}}, ("Chamuscar", "Scorch")),
    ({"id": "base:wildfire", "element": "fire", "cost": 2, "target": "enemy", "rarity": "base:uncommon", "tags": ["spell"], "item_tags": ["magic"], "hit": {"burn": 5, "all_enemies": True}, "miss": {"burn": 2, "all_enemies": True}}, ("Fogo Selvagem", "Wildfire")),
    ({"id": "base:overheat", "element": "fire", "cost": 0, "target": "self", "rarity": "base:uncommon", "item_tags": ["magic", "trinket"], "hit": {"energy": 2, "momentum": 2}, "miss": {"energy": 1, "momentum": 1}}, ("Superaquecer", "Overheat")),
    ({"id": "base:meltdown", "element": "fire", "cost": 1, "target": "enemy", "item_tags": ["magic", "dagger", "hammer"], "hit": {"damage": 5, "melted": 2}, "miss": {"melted": 1}}, ("Derreter Armadura", "Meltdown")),
    ({"id": "base:burn_reserves", "element": "fire", "cost": 0, "target": "self", "rarity": "base:rare", "item_tags": ["magic", "trinket"], "hit": {"energy": 3, "self": {"burn": 4}}, "miss": {"energy": 1, "self": {"burn": 4}}}, ("Queimar Reservas", "Burn Reserves")),
    # Madeira
    ({"id": "base:creeping_venom", "element": "wood", "cost": 1, "target": "enemy", "tags": ["plant"], "item_tags": ["staff", "dagger"], "hit": {"poison": 3}, "miss": {"poison": 1}}, ("Veneno Rastejante", "Creeping Venom")),
    ({"id": "base:sprouting", "element": "wood", "cost": 1, "target": "self", "tags": ["plant"], "item_tags": ["staff", "garment"], "hit": {"growth": 1, "block": 4}, "miss": {"block": 2}}, ("Germinar", "Sprouting")),
    ({"id": "base:wild_growth", "element": "wood", "cost": 2, "target": "self", "rarity": "base:rare", "tags": ["plant"], "item_tags": ["staff", "garment"], "hit": {"growth": 4, "heal": 4}, "miss": {"growth": 2}}, ("Crescimento Selvagem", "Wild Growth")),
    ({"id": "base:snare", "element": "wood", "cost": 1, "target": "enemy", "rarity": "base:uncommon", "tags": ["plant"], "item_tags": ["staff", "garment"], "hit": {"damage": 3, "entangled": 3}, "miss": {"entangled": 1}}, ("Laço de Raízes", "Root Snare")),
    ({"id": "base:bloodroot", "element": "wood", "cost": 1, "target": "self", "rarity": "base:rare", "tags": ["plant"], "item_tags": ["staff", "garment", "vessel"], "hit": {"heal": 14, "self": {"poison": 3}}, "miss": {"heal": 5, "self": {"poison": 3}}}, ("Raiz Sangrenta", "Bloodroot")),
    # Terra
    ({"id": "base:quake_stomp", "element": "earth", "cost": 1, "target": "enemy", "tags": ["stone"], "item_tags": ["hammer", "staff"], "hit": {"damage": 9, "crush": 1}, "miss": {}}, ("Pisão Sísmico", "Quake Stomp")),
    ({"id": "base:landslide", "element": "earth", "cost": 2, "target": "enemy", "rarity": "base:uncommon", "tags": ["stone"], "item_tags": ["hammer"], "hit": {"damage": 15, "crush": 2}, "miss": {}}, ("Deslizamento", "Landslide")),
    ({"id": "base:entomb", "element": "earth", "cost": 1, "target": "enemy", "rarity": "base:uncommon", "tags": ["stone"], "item_tags": ["hammer", "shield", "vessel"], "hit": {"damage": 4, "buried": 2}, "miss": {}}, ("Soterrar", "Entomb")),
    ({"id": "base:stone_skin", "element": "earth", "cost": 1, "target": "self", "tags": ["stone"], "item_tags": ["shield", "garment"], "hit": {"block": 8, "fortified": 1}, "miss": {"block": 3}}, ("Pele de Pedra", "Stone Skin")),
    ({"id": "base:mountain_heart", "element": "earth", "cost": 2, "target": "self", "rarity": "base:rare", "tags": ["stone"], "item_tags": ["shield"], "hit": {"block": 14, "fortified": 2}, "miss": {"block": 5}}, ("Coração da Montanha", "Mountain Heart")),
    # Metal
    ({"id": "base:gash", "element": "metal", "cost": 1, "target": "enemy", "tags": ["blade"], "item_tags": ["sword", "dagger", "spear"], "hit": {"damage": 3, "bleed": 4}, "miss": {"bleed": 2}}, ("Talho", "Gash")),
    ({"id": "base:hamstring", "element": "metal", "cost": 1, "target": "enemy", "rarity": "base:uncommon", "tags": ["blade"], "item_tags": ["sword", "dagger"], "hit": {"damage": 4, "bleed": 3, "marked": 1}, "miss": {"bleed": 1}}, ("Cortar Tendão", "Hamstring")),
    ({"id": "base:take_aim", "element": "metal", "cost": 1, "target": "self", "item_tags": ["sword", "spear"], "hit": {"precision": 1, "draw": 1}, "miss": {"precision": 1}}, ("Mirar", "Take Aim")),
    ({"id": "base:mark_target", "element": "metal", "cost": 0, "target": "enemy", "item_tags": ["sword", "spear", "dagger"], "hit": {"marked": 2}, "miss": {"marked": 1}}, ("Marcar Alvo", "Mark Target")),
    ({"id": "base:desperate_cut", "element": "metal", "cost": 1, "target": "enemy", "rarity": "base:rare", "tags": ["blade"], "item_tags": ["sword"], "hit": {"damage": 18, "self": {"bleed": 4}}, "miss": {"damage": 6, "self": {"bleed": 4}}}, ("Corte Desesperado", "Desperate Cut")),
    # Água
    ({"id": "base:ripple", "element": "water", "cost": 1, "target": "enemy", "tags": ["wave"], "item_tags": ["vessel", "spear", "light"], "hit": {"damage": 2, "hits": 3, "erosion": 1}, "miss": {"damage": 1, "hits": 2}}, ("Ondulação", "Ripple")),
    ({"id": "base:undertow", "element": "water", "cost": 1, "target": "enemy", "tags": ["wave"], "item_tags": ["vessel", "light", "book"], "hit": {"damage": 2, "current": 3}, "miss": {"current": 1}}, ("Ressaca", "Undertow")),
    ({"id": "base:steady_stream", "element": "water", "cost": 1, "target": "self", "rarity": "base:uncommon", "tags": ["wave"], "item_tags": ["vessel", "book", "trinket"], "hit": {"flow": 3, "draw": 1}, "miss": {"flow": 1}}, ("Fio d'Água", "Steady Stream")),
    ({"id": "base:hailstorm", "element": "water", "cost": 2, "target": "enemy", "rarity": "base:uncommon", "tags": ["wave"], "item_tags": ["vessel", "light", "book"], "hit": {"damage": 2, "hits": 4, "erosion": 1, "all_enemies": True}, "miss": {"damage": 1, "hits": 2, "all_enemies": True}}, ("Chuva de Granizo", "Hailstorm")),
    ({"id": "base:riptide", "element": "water", "cost": 1, "target": "self", "rarity": "base:rare", "tags": ["wave"], "item_tags": ["vessel", "book"], "hit": {"draw": 4, "self": {"current": 3}}, "miss": {"draw": 2, "self": {"current": 3}}}, ("Maré Traiçoeira", "Riptide")),
]

AFFIXES = [
    # --- maldições (points < 0): só entram quando o sorteio passa do orçamento do item
    ({"id": "base:brittle", "slot": "prefix", "points": -2, "weight": 10, "stats": {"armor": -1}}, ("Quebradiço", "Brittle")),
    ({"id": "base:blunt", "slot": "prefix", "points": -2, "weight": 10, "stats": {"power": -2}}, ("Embotado", "Blunt")),
    ({"id": "base:of_frailty", "slot": "suffix", "points": -2, "weight": 10, "stats": {"max_hp": -6}}, ("da Fragilidade", "of Frailty")),
    ({"id": "base:of_sloth", "slot": "suffix", "points": -5, "weight": 3, "stats": {"energy": -1}}, ("da Preguiça", "of Sloth")),
    ({"id": "base:blazing", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "fire", "value": 3}]}, ("Flamejante", "Blazing")),
    ({"id": "base:verdant", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "wood", "value": 3}]}, ("Verdejante", "Verdant")),
    ({"id": "base:glacial", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "water", "value": 3}]}, ("Glacial", "Glacial")),
    ({"id": "base:earthen", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "earth", "value": 3}]}, ("Terrestre", "Earthen")),
    ({"id": "base:keen", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "metal", "value": 3}]}, ("Cortante", "Keen")),
    ({"id": "base:mighty", "slot": "prefix", "rarity": "base:rare", "stats": {"power": 3}}, ("Imponente", "Mighty")),
    ({"id": "base:colossal", "slot": "prefix", "rarity": "base:epic", "stats": {"max_hp": 20, "armor": 1}}, ("Colossal", "Colossal")),
    ({"id": "base:immortal", "slot": "prefix", "rarity": "base:legendary", "stats": {"power": 2}, "skills": ["base:legend"]}, ("Imortal", "Immortal")),
    ({"id": "base:of_embers", "slot": "suffix", "rarity": "base:uncommon", "cards": ["base:ember_rain"]}, ("das Brasas", "of Embers")),
    ({"id": "base:of_thorns", "slot": "suffix", "rarity": "base:uncommon", "cards": ["base:thorn_lash"]}, ("dos Espinhos", "of Thorns")),
    ({"id": "base:of_fortitude", "slot": "suffix", "rarity": "base:rare", "stats": {"armor": 2}}, ("da Firmeza", "of Fortitude")),
    ({"id": "base:of_the_storm", "slot": "suffix", "rarity": "base:epic", "cards": ["base:torrent"], "skills": ["base:inspiration"]}, ("da Tempestade", "of the Storm")),
    ({"id": "base:of_frenzy", "slot": "suffix", "rarity": "base:epic", "skills": ["base:frenzy"]}, ("do Frenesi", "of Frenzy")),
    ({"id": "base:of_the_phoenix", "slot": "suffix", "rarity": "base:legendary", "skills": ["base:phoenix"]}, ("da Fênix", "of the Phoenix")),
]

ITEMS = [
    ({"id": "base:oak_staff", "weight": 10, "tags": ["weapon", "magic", "staff"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#8d6e3f", "cards": ["base:thorn_lash", "base:sprout"]}, ("Cajado de Carvalho", "Oak Staff")),
    ({"id": "base:moss_cloak", "tags": ["armor", "garment"], "weight": 6, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#5b8f3a", "cards": ["base:overgrowth"], "skills": ["base:bark_skin"]}, ("Manto de Musgo", "Moss Cloak")),
    ({"id": "base:fire_tome", "tags": ["magic", "book"], "weight": 7, "shape": [[0, 0], [1, 0]], "color": "#d84315", "cards": ["base:fireball"], "random_cards": [{"tags": ["spell"]}]}, ("Tomo de Fogo", "Fire Tome")),
    ({"id": "base:ember_charm", "tags": ["trinket"], "weight": 8, "shape": [[0, 0]], "color": "#ff7043", "cards": ["base:spark"], "skills": [{"skill": "base:elemental_fury", "element": "fire", "value": 2}]}, ("Amuleto de Brasa", "Ember Charm")),
    ({"id": "base:stone_hammer", "weight": 8, "tags": ["weapon", "hammer"], "shape": [[0, 0], [1, 0], [0, 1]], "color": "#9e8a64", "cards": ["base:boulder", "base:tremor"]}, ("Martelo de Pedra", "Stone Hammer")),
    ({"id": "base:clay_heart", "tags": ["trinket"], "weight": 5, "shape": [[0, 0]], "color": "#a1665e", "skills": ["base:stone_heart"]}, ("Coração de Argila", "Clay Heart")),
    ({"id": "base:katana", "weight": 6, "tags": ["weapon", "sword"], "sockets": 1, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#cfd8dc", "cards": ["base:execution", "base:blade"]}, ("Katana", "Katana")),
    ({"id": "base:buckler", "tags": ["armor", "shield"], "weight": 9, "shape": [[0, 0], [0, 1]], "color": "#78909c", "cards": ["base:riposte"], "stats": {"armor": 1}}, ("Broquel", "Buckler")),
    ({"id": "base:coral_trident", "weight": 7, "tags": ["weapon", "spear"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#26a69a", "cards": ["base:torrent", "base:drop"]}, ("Tridente de Coral", "Coral Trident")),
    ({"id": "base:rain_flask", "tags": ["vessel"], "weight": 10, "shape": [[0, 0]], "color": "#4fc3f7", "cards": ["base:mist"]}, ("Frasco de Chuva", "Rain Flask")),
    ({"id": "base:hourglass", "tags": ["trinket"], "weight": 4, "shape": [[0, 0], [0, 1]], "color": "#d4b483", "skills": ["base:inspiration"]}, ("Ampulheta", "Hourglass")),
    ({"id": "base:war_banner", "tags": ["trinket"], "weight": 3, "shape": [[0, 0], [1, 0]], "color": "#b71c1c", "skills": ["base:frenzy"]}, ("Estandarte de Guerra", "War Banner")),
    ({"id": "base:phoenix_feather", "tags": ["trinket"], "weight": 5, "shape": [[0, 0]], "color": "#ff8f00", "cards": ["base:blaze"], "skills": ["base:second_wind"]}, ("Pena de Fênix", "Phoenix Feather")),
    ({"id": "base:sage_scroll", "tags": ["magic", "book"], "weight": 6, "shape": [[0, 0], [0, 1]], "color": "#e0d6b8", "random_card_slots": 2, "skills": ["base:tidal_grace"]}, ("Pergaminho do Sábio", "Sage Scroll")),
    ({"id": "base:emerald", "kind": "gem", "rarity": "base:rare", "weight": 4, "shape": [[0, 0]], "color": "#2ecc71", "skills": [{"skill": "base:elemental_fury", "element": "wood", "value": 2}]}, ("Esmeralda", "Emerald")),
    ({"id": "base:topaz", "kind": "gem", "rarity": "base:uncommon", "weight": 4, "shape": [[0, 0]], "color": "#f5b041", "stats": {"power": 1}}, ("Topázio", "Topaz")),
    ({"id": "base:amethyst", "kind": "gem", "rarity": "base:epic", "weight": 2, "shape": [[0, 0]], "color": "#9b59b6", "skills": ["base:fortress"]}, ("Ametista", "Amethyst")),
    ({"id": "base:diamond", "kind": "gem", "rarity": "base:legendary", "weight": 1, "shape": [[0, 0]], "color": "#e8f8ff", "skills": ["base:legend"]}, ("Diamante", "Diamond")),
    # moedas: deixar pilhas de moedas encostadas (Avareza) ou juntar ouro (Guarda Dourada)
    ({"id": "base:money_changer_scale", "tags": ["tool"], "weight": 6, "shape": [[0, 0], [1, 0]], "color": "#d4af37", "cards": ["base:coin_toss", "base:riposte"], "skills": ["base:avarice"]}, ("Balança do Cambista", "Money Changer's Scale")),
    ({"id": "base:gilded_shield", "tags": ["armor", "shield"], "weight": 4, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#c9a227", "cards": ["base:wall"], "skills": ["base:golden_guard"]}, ("Escudo Dourado", "Gilded Shield")),
    # --- leva de 26/11: 2 itens por elemento com as cartas novas
    ({"id": "base:serpent_staff", "weight": 6, "tags": ["weapon", "magic", "staff"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#3f7d3a", "cards": ["base:venom_thorns", "base:spore_cloud"]}, ("Cajado da Serpente", "Serpent Staff")),
    ({"id": "base:living_bark", "tags": ["armor", "garment"], "weight": 6, "shape": [[0, 0], [0, 1]], "color": "#6b8e23", "cards": ["base:regrowth", "base:deep_roots"]}, ("Casca Viva", "Living Bark")),
    ({"id": "base:flame_daggers", "weight": 6, "tags": ["weapon", "dagger"], "shape": [[0, 0], [1, 0]], "color": "#e65100", "cards": ["base:twin_flames", "base:leaping_spark"]}, ("Adagas Flamejantes", "Flame Daggers")),
    ({"id": "base:storm_brazier", "tags": ["magic", "light"], "weight": 5, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#bf360c", "cards": ["base:firestorm", "base:kindle_rage"]}, ("Braseiro da Tempestade", "Storm Brazier")),
    ({"id": "base:sand_pouch", "tags": ["vessel"], "weight": 6, "shape": [[0, 0], [0, 1]], "color": "#c2a35a", "cards": ["base:sand_blast", "base:earthquake"]}, ("Bolsa de Areia", "Sand Pouch")),
    ({"id": "base:bedrock_shield", "tags": ["armor", "shield"], "weight": 5, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#8d7b5a", "cards": ["base:living_wall", "base:bedrock"]}, ("Escudo de Rocha", "Bedrock Shield")),
    ({"id": "base:rapier", "weight": 6, "tags": ["weapon", "sword"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#b0bec5", "cards": ["base:lunge"], "random_cards": [{"tags": ["blade"]}]}, ("Rapieira", "Rapier")),
    ({"id": "base:awl_lance", "weight": 5, "tags": ["weapon", "spear"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#90a4ae", "cards": ["base:expose", "base:piercing_edge"]}, ("Lança Furadora", "Awl Lance")),
    ({"id": "base:tide_shell", "tags": ["vessel"], "weight": 6, "shape": [[0, 0], [1, 0]], "color": "#4fc3f7", "cards": ["base:current", "base:high_tide"]}, ("Concha da Maré", "Tide Shell")),
    ({"id": "base:fog_lantern", "tags": ["magic", "light"], "weight": 6, "shape": [[0, 0], [0, 1]], "color": "#90caf9", "cards": ["base:fog_bank", "base:wave"]}, ("Lanterna de Névoa", "Fog Lantern")),
    # --- 27/11: 2 itens por elemento: uma carta fixa + uma sorteada do elemento
    ({"id": "base:ember_wand", "tags": ["weapon", "magic", "staff"], "weight": 6, "shape": [[0, 0], [0, 1]], "color": "#ff7043", "cards": ["base:scorch"], "random_cards": [{"any": ["fire"]}]}, ("Varinha de Brasa", "Ember Wand")),
    ({"id": "base:forge_lantern", "tags": ["magic", "light"], "weight": 5, "shape": [[0, 0], [0, 1]], "color": "#ffa726", "cards": ["base:overheat"], "random_cards": [{"any": ["fire"]}]}, ("Lanterna da Forja", "Forge Lantern")),
    ({"id": "base:thorn_rod", "tags": ["weapon", "magic", "staff"], "weight": 6, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#558b2f", "cards": ["base:creeping_venom"], "random_cards": [{"any": ["wood"]}]}, ("Bastão de Espinhos", "Thorn Rod")),
    ({"id": "base:vine_mantle", "tags": ["armor", "garment"], "weight": 5, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#7cb342", "cards": ["base:sprouting"], "random_cards": [{"any": ["wood"]}]}, ("Manto de Vinhas", "Vine Mantle")),
    ({"id": "base:quarry_maul", "tags": ["weapon", "hammer"], "weight": 6, "shape": [[0, 0], [1, 0], [0, 1]], "color": "#8d6e63", "cards": ["base:quake_stomp"], "random_cards": [{"any": ["earth"]}]}, ("Marreta da Pedreira", "Quarry Maul")),
    ({"id": "base:granite_shield", "tags": ["armor", "shield"], "weight": 5, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#9e9e9e", "cards": ["base:stone_skin"], "random_cards": [{"any": ["earth"]}]}, ("Escudo de Granito", "Granite Shield")),
    ({"id": "base:serrated_blade", "tags": ["weapon", "sword"], "weight": 6, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#b0bec5", "cards": ["base:gash"], "random_cards": [{"any": ["metal"]}]}, ("Lâmina Serrilhada", "Serrated Blade")),
    ({"id": "base:hunting_spear", "tags": ["weapon", "spear"], "weight": 6, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#78909c", "cards": ["base:mark_target"], "random_cards": [{"any": ["metal"]}]}, ("Lança de Caça", "Hunting Spear")),
    ({"id": "base:tide_bottle", "tags": ["vessel"], "weight": 6, "shape": [[0, 0]], "color": "#29b6f6", "cards": ["base:undertow"], "random_cards": [{"any": ["water"]}]}, ("Garrafa da Maré", "Tide Bottle")),
    ({"id": "base:rain_lamp", "tags": ["magic", "light"], "weight": 5, "shape": [[0, 0], [0, 1]], "color": "#4fc3f7", "cards": ["base:ripple"], "random_cards": [{"any": ["water"]}]}, ("Lamparina da Chuva", "Rain Lamp")),
    # --- 27/11: relíquias (kind "relic"): fixas, sem cartas, ocupam a mochila; vêm de
    # miniboss, chefe e loja. Algumas têm troca (um lado bom e um ruim na mesma relíquia).
    ({"id": "base:knight_crest", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#b0bec5",
      "stats": {"armor": 1}, "tag_weights": {"sword": 2.0, "armor": 2.0}}, ("Brasão do Cavaleiro", "Knight's Crest")),
    ({"id": "base:arcane_compass", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#9575cd",
      "stats": {"max_combo": 1}, "tag_weights": {"magic": 2.0, "trinket": 1.5}}, ("Bússola Arcana", "Arcane Compass")),
    ({"id": "base:heavy_crown", "kind": "relic", "rarity": "base:epic", "drop": False, "shape": [[0, 0], [1, 0]], "color": "#ffd54f",
      "stats": {"energy": 1, "max_hp": -12}}, ("Coroa Pesada", "Heavy Crown")),
    ({"id": "base:fools_charm", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#f06292",
      "stats": {"max_combo": 2, "armor": -1}}, ("Amuleto do Tolo", "Fool's Charm")),
    ({"id": "base:seed_of_ages", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#8bc34a",
      "skills": [{"skill": "base:relic_start_status", "status": "base:growth", "value": 2}]}, ("Semente das Eras", "Seed of Ages")),
    ({"id": "base:hungry_flame", "kind": "relic", "rarity": "base:epic", "drop": False, "shape": [[0, 0]], "color": "#ff5722",
      "skills": [{"skill": "base:relic_turn_enemy_status", "status": "base:burn", "value": 2},
                 {"skill": "base:relic_turn_status", "status": "base:burn", "value": 1}]}, ("Chama Faminta", "Hungry Flame")),
    ({"id": "base:cornerstone", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0], [0, 1]], "color": "#a1887f",
      "skills": [{"skill": "base:relic_start_status", "status": "base:fortified", "value": 2}]}, ("Pedra Angular", "Cornerstone")),
    ({"id": "base:hawk_eye", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#cfd8dc",
      "skills": [{"skill": "base:relic_start_status", "status": "base:precision", "value": 1}]}, ("Olho do Falcão", "Hawk Eye")),
    ({"id": "base:endless_drop", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#4fc3f7",
      "skills": [{"skill": "base:relic_start_status", "status": "base:flow", "value": 3}]}, ("Gota Sem Fim", "Endless Drop")),
    ({"id": "base:plague_vial", "kind": "relic", "rarity": "base:epic", "drop": False, "shape": [[0, 0]], "color": "#7cb342",
      "stats": {"max_hp": -6}, "skills": [{"skill": "base:relic_start_enemy_status", "status": "base:poison", "value": 4}]}, ("Frasco da Praga", "Plague Vial")),
    ({"id": "base:blood_pact", "kind": "relic", "rarity": "base:legendary", "drop": False, "shape": [[0, 0]], "color": "#c62828",
      "stats": {"power": 3}, "skills": ["base:relic_wrong_pain"]}, ("Pacto de Sangue", "Blood Pact")),
    ({"id": "base:ancient_whetstone", "kind": "relic", "rarity": "base:epic", "drop": False, "shape": [[0, 0], [1, 0]], "color": "#78909c",
      "skills": [{"skill": "base:whetstone", "value": 3}]}, ("Pedra de Amolar Ancestral", "Ancient Whetstone")),
    # --- 27/11: Exóticos (rarity "base:exotic", "fixed"): únicos e fixos, nada é sorteado;
    # caem raramente (weight baixo) e só uma vez por run. Um por elemento, uma gema e uma relíquia.
    ({"id": "base:eternal_forest_heart", "rarity": "base:exotic", "weight": 2, "tags": ["armor", "garment"], "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#2e7d32",
      "cards": ["base:wild_growth", "base:regrowth"], "stats": {"max_hp": 10}, "skills": [{"skill": "base:bark_skin", "value": 3}]}, ("Coração da Floresta Eterna", "Heart of the Eternal Forest")),
    ({"id": "base:black_sun_lantern", "rarity": "base:exotic", "weight": 2, "tags": ["magic", "light"], "shape": [[0, 0], [0, 1]], "color": "#bf360c",
      "cards": ["base:fireball", "base:wildfire"], "skills": [{"skill": "base:inferno", "element": "fire", "value": 0.3}]}, ("Lanterna do Sol Negro", "Black Sun Lantern")),
    ({"id": "base:first_mountain_hammer", "rarity": "base:exotic", "weight": 2, "tags": ["weapon", "hammer"], "shape": [[0, 0], [1, 0], [0, 1], [0, 2]], "color": "#6d4c41",
      "cards": ["base:landslide", "base:quake_stomp"], "stats": {"armor": 2}}, ("Martelo do Primeiro Monte", "Hammer of the First Mountain")),
    ({"id": "base:nameless_blade", "rarity": "base:exotic", "weight": 2, "tags": ["weapon", "sword"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#eceff1",
      "cards": ["base:execution", "base:gash", "base:hamstring"], "skills": [{"skill": "base:sharp", "value": 4}]}, ("Lâmina Sem Nome", "Nameless Blade")),
    ({"id": "base:endless_tide_chalice", "rarity": "base:exotic", "weight": 2, "tags": ["vessel"], "shape": [[0, 0], [0, 1]], "color": "#0288d1",
      "cards": ["base:riptide", "base:steady_stream", "base:hailstorm"], "skills": [{"skill": "base:tidal_grace", "element": "water", "value": 4}]}, ("Cálice da Maré Infinita", "Chalice of the Endless Tide")),
    ({"id": "base:dragon_pearl", "kind": "gem", "rarity": "base:exotic", "weight": 2, "shape": [[0, 0]], "color": "#f8bbd0",
      "stats": {"power": 3, "max_hp": 8}}, ("Pérola do Dragão", "Dragon Pearl")),
    ({"id": "base:five_elements_mandala", "kind": "relic", "rarity": "base:exotic", "weight": 2, "drop": False, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#ff4fd8",
      "skills": [{"skill": "base:relic_start_status", "status": "base:growth", "value": 2},
                 {"skill": "base:relic_start_status", "status": "base:fortified", "value": 1},
                 {"skill": "base:relic_start_status", "status": "base:precision", "value": 1},
                 {"skill": "base:relic_start_status", "status": "base:flow", "value": 2},
                 {"skill": "base:relic_start_enemy_status", "status": "base:burn", "value": 2}]}, ("Mandala dos Cinco Elementos", "Five Elements Mandala")),
]

ENEMIES = [
    ({"id": "base:vine_creeper", "element": "wood", "hp": 30, "moves": [
        {"id": "strangle", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "root", "block": 6, "heal": 2, "weight": 1}]},
     ("Trepadeira", "Vine Creeper")),
    ({"id": "base:moss_titan", "role": "elite", "element": "wood", "hp": 70, "opener": "harden", "moves": [
        {"id": "slam", "attack": 12, "weight": 2}, {"id": "harden", "block": 12, "heal": 4, "weight": 1}]},
     ("Titã de Musgo", "Moss Titan")),
    ({"id": "base:flame_imp", "element": "fire", "hp": 26, "moves": [
        {"id": "scorch", "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "cackle", "attack": 3, "block": 3, "weight": 1}]},
     ("Diabrete de Fogo", "Flame Imp")),
    ({"id": "base:salamander", "element": "fire", "hp": 40, "moves": [
        {"id": "bite", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "flame_breath", "attack": 14, "weight": 1}]},
     ("Salamandra", "Salamander")),
    ({"id": "base:phoenix_lord", "role": "boss", "element": "fire", "hp": 100, "opener": "rebirth", "moves": [
        {"id": "talon", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "solar_flare", "attack": 20, "weight": 1},
        {"id": "rebirth", "block": 10, "heal": 10, "weight": 1}]},
     ("Senhor Fênix", "Phoenix Lord")),
    ({"id": "base:mud_golem", "element": "earth", "hp": 36, "moves": [
        {"id": "smother", "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "reform", "block": 7, "heal": 3, "weight": 1}]},
     ("Golem de Lama", "Mud Golem")),
    ({"id": "base:crystal_sentinel", "role": "elite", "element": "earth", "hp": 72, "opener": "prism", "moves": [
        {"id": "shard", "attack": 11, "weight": 2}, {"id": "prism", "block": 14, "weight": 1}]},
     ("Sentinela de Cristal", "Crystal Sentinel")),
    ({"id": "base:mountain_king", "role": "boss", "element": "earth", "hp": 110, "opener": "throne", "moves": [
        {"id": "avalanche", "attack": 18, "weight": 1}, {"id": "stomp", "attack": 11, "weight": 2, "max_repeat": 2},
        {"id": "throne", "block": 16, "weight": 1}]},
     ("Rei da Montanha", "Mountain King")),
    ({"id": "base:rust_hound", "element": "metal", "hp": 30, "moves": [
        {"id": "maul", "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "growl", "attack": 4, "block": 4, "weight": 1}]},
     ("Cão de Ferrugem", "Rust Hound")),
    ({"id": "base:clockwork_knight", "element": "metal", "hp": 46, "moves": [
        {"id": "lance", "attack": 10, "weight": 2}, {"id": "gear_up", "block": 10, "weight": 1}]},
     ("Cavaleiro de Corda", "Clockwork Knight")),
    ({"id": "base:frost_wisp", "element": "water", "hp": 24, "moves": [
        {"id": "chill", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "veil", "block": 5, "weight": 1}]},
     ("Fogo-fátuo Gelado", "Frost Wisp")),
    ({"id": "base:kraken_spawn", "element": "water", "hp": 42, "moves": [
        {"id": "tentacle", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "ink_cloud", "attack": 4, "block": 8, "weight": 1}]},
     ("Cria de Kraken", "Kraken Spawn")),
    ({"id": "base:abyss_queen", "role": "boss", "element": "water", "hp": 100, "opener": "deep_call", "moves": [
        {"id": "whirlpool", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "tsunami", "attack": 21, "weight": 1},
        {"id": "deep_call", "block": 10, "heal": 8, "weight": 1}]},
     ("Rainha do Abismo", "Abyss Queen")),
    # --- 27/11: variantes de rank (ranks.json). Herdam a base ("variant_of") e ganham
    # moves com os status do elemento. Veteranos a partir do nível 4; ancestrais, do 7.
    ({"id": "base:vine_creeper_vet", "variant_of": "base:vine_creeper", "rank": "base:veteran", "extra_moves": [
        {"id": "entangle", "attack": 4, "entangled": 2, "weight": 1}]}, ("Trepadeira Veterana", "Veteran Vine Creeper")),
    ({"id": "base:thorn_wolf_vet", "variant_of": "base:thorn_wolf", "rank": "base:veteran", "extra_moves": [
        {"id": "rend", "attack": 6, "poison": 3, "weight": 1}]}, ("Lobo Espinhoso Alfa", "Alpha Thorn Wolf")),
    ({"id": "base:salamander_vet", "variant_of": "base:salamander", "rank": "base:veteran", "extra_moves": [
        {"id": "melt", "attack": 6, "melted": 2, "weight": 1}]}, ("Salamandra Veterana", "Veteran Salamander")),
    ({"id": "base:flame_imp_vet", "variant_of": "base:flame_imp", "rank": "base:veteran", "extra_moves": [
        {"id": "blaze", "attack": 4, "burn": 4, "weight": 1}]}, ("Diabrete Incandescente", "Searing Imp")),
    ({"id": "base:mud_golem_vet", "variant_of": "base:mud_golem", "rank": "base:veteran", "extra_moves": [
        {"id": "bury", "attack": 5, "buried": 2, "crush": 1, "weight": 1}]}, ("Golem de Lama Veterano", "Veteran Mud Golem")),
    ({"id": "base:chalk_golem_vet", "variant_of": "base:chalk_golem", "rank": "base:veteran", "extra_moves": [
        {"id": "tremor", "attack": 8, "crush": 2, "weight": 1}]}, ("Golem de Giz Veterano", "Veteran Chalk Golem")),
    ({"id": "base:rust_hound_vet", "variant_of": "base:rust_hound", "rank": "base:veteran", "extra_moves": [
        {"id": "gash", "attack": 5, "bleed": 3, "weight": 1}]}, ("Cão Enferrujado Veterano", "Veteran Rust Hound")),
    ({"id": "base:empty_armor_vet", "variant_of": "base:empty_armor", "rank": "base:veteran", "extra_moves": [
        {"id": "mark", "attack": 6, "marked": 1, "weight": 1}]}, ("Armadura Assombrada", "Haunted Armor")),
    ({"id": "base:kraken_spawn_vet", "variant_of": "base:kraken_spawn", "rank": "base:veteran", "extra_moves": [
        {"id": "undertow", "attack": 5, "current": 3, "weight": 1}]}, ("Cria de Kraken Adulta", "Grown Kraken Spawn")),
    ({"id": "base:river_serpent_vet", "variant_of": "base:river_serpent", "rank": "base:veteran", "extra_moves": [
        {"id": "lash", "attack": 3, "hits": 3, "current": 2, "weight": 1}]}, ("Serpente do Rio Veterana", "Veteran River Serpent")),
    ({"id": "base:thorn_wolf_anc", "variant_of": "base:thorn_wolf", "rank": "base:ancestral", "extra_moves": [
        {"id": "wild_growth", "growth": 4, "block": 8, "weight": 1}]}, ("Lobo Ancestral", "Ancestral Wolf")),
    ({"id": "base:ember_spirit_anc", "variant_of": "base:ember_spirit", "rank": "base:ancestral", "extra_moves": [
        {"id": "inferno", "attack": 6, "burn": 6, "weight": 1}]}, ("Espírito Ancestral das Brasas", "Ancestral Ember Spirit")),
    ({"id": "base:chalk_golem_anc", "variant_of": "base:chalk_golem", "rank": "base:ancestral", "extra_moves": [
        {"id": "bastion", "block": 12, "fortified": 2, "crush": 1, "weight": 1}]}, ("Colosso de Giz", "Chalk Colossus")),
    ({"id": "base:tin_soldier_anc", "variant_of": "base:tin_soldier", "rank": "base:ancestral", "extra_moves": [
        {"id": "command", "precision": 1, "strength": 2, "block": 6, "weight": 1}]}, ("General de Lata", "Tin General")),
    ({"id": "base:frost_wisp_anc", "variant_of": "base:frost_wisp", "rank": "base:ancestral", "extra_moves": [
        {"id": "flood", "attack": 4, "hits": 2, "current": 3, "weight": 1}]}, ("Espectro Glacial", "Glacial Wraith")),
]

ENCOUNTERS = [
    {"id": "base:wildfire", "tier": 2, "enemies": ["base:flame_imp", "base:vine_creeper", "base:flame_imp"]},
    {"id": "base:hot_spring", "tier": 2, "enemies": ["base:salamander", "base:frost_wisp"]},
    {"id": "base:mudslide", "tier": 2, "enemies": ["base:mud_golem", "base:frost_wisp"]},
    {"id": "base:scrapyard", "tier": 3, "enemies": ["base:rust_hound", "base:rust_hound", "base:clockwork_knight"]},
    {"id": "base:deep_sea", "tier": 3, "enemies": ["base:kraken_spawn", "base:frost_wisp"]},
    {"id": "base:overgrown_ruins", "tier": 3, "enemies": ["base:vine_creeper", "base:mud_golem", "base:vine_creeper"]},
    {"id": "base:forge_guard", "tier": 4, "enemies": ["base:clockwork_knight", "base:salamander"]},
    {"id": "base:crystal_cave", "kind": "miniboss", "tier": 3, "enemies": ["base:crystal_sentinel"]},
    {"id": "base:ancient_grove", "kind": "miniboss", "tier": 3, "enemies": ["base:moss_titan"]},
]


def append_entries(path, entries):
    """Acrescenta entradas (uma por linha) antes do ']' final, mantendo o arquivo legível."""
    text = open(path, encoding="utf-8").read().rstrip()
    assert text.endswith("]"), path
    existing = {e["id"] for e in json.loads(text)}
    new = [e for e in entries if e["id"] not in existing]
    if not new:
        return 0
    lines = ",\n\n" + ",\n".join("\t" + json.dumps(e, ensure_ascii=False) for e in new) + "\n]\n"
    body = text[:-1].rstrip()
    open(path, "w", encoding="utf-8", newline="\n").write(body + lines)
    json.load(open(path, encoding="utf-8"))  # continua JSON válido
    return len(new)


def append_csv(path, rows):
    existing = {r[0] for r in csv.reader(open(path, encoding="utf-8")) if r}
    new = [r for r in rows if r[0] not in existing]
    text = open(path, encoding="utf-8").read()
    with open(path, "a", encoding="utf-8", newline="") as f:
        if not text.endswith("\n"):
            f.write("\n")
        csv.writer(f, lineterminator="\n").writerows(new)
    return len(new)


base = f"{ROOT}/content/base/"
loc = f"{ROOT}/localization/"
print("skills", append_entries(base + "skills.json", [s for s, _, _ in SKILLS]))
print("skills csv", append_csv(loc + "skills.csv",
      [r for s, n, d in SKILLS for r in ([f"skills.{s['id']}", *n], [f"skills.{s['id']}.desc", *d])]))
print("cards", append_entries(base + "cards.json", [c for c, _ in CARDS]))
print("cards csv", append_csv(loc + "cards.csv", [[f"cards.{c['id']}", *n] for c, n in CARDS]))
print("affixes", append_entries(base + "affixes.json", [a for a, _ in AFFIXES]))
print("items", append_entries(base + "items.json", [i for i, _ in ITEMS]))
print("items csv", append_csv(loc + "items.csv",
      [["rarities.base:legendary", "Lendário", "Legendary"]]
      + [[f"affixes.{a['id']}", *n] for a, n in AFFIXES]
      + [[f"items.{i['id']}", *n] for i, n in ITEMS]))
print("enemies", append_entries(base + "enemies.json", [e for e, _ in ENEMIES]))
print("enemies csv", append_csv(loc + "enemies.csv", [[f"enemies.{e['id']}", *n] for e, n in ENEMIES]))
print("encounters", append_entries(base + "encounters.json", ENCOUNTERS))
