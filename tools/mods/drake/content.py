"""Mod Drake: Pokémon, Harry Potter, Monster Hunter, League of Legends e Zoologia.

Elemento sugerido para cada tema (os inimigos e itens de cada tema usam esse elemento):
  fogo  -> Pokémon             água    -> Harry Potter      terra -> Monster Hunter
  metal -> League of Legends   madeira -> Zoologia
"""

META = {"id": "drake", "image": "art/icon.png", "name": "Drake", "version": "1.0.0", "author": "Akira",
        "description": "Pokémon, Harry Potter, Monster Hunter, League of Legends e Zoologia."}

THEMES = [
    ({"id": "drake:pokemon"}, ("Pokémon", "Pokémon")),
    ({"id": "drake:harry_potter"}, ("Harry Potter", "Harry Potter")),
    ({"id": "drake:monster_hunter"}, ("Monster Hunter", "Monster Hunter")),
    ({"id": "drake:league"}, ("League of Legends", "League of Legends")),
    ({"id": "drake:zoology"}, ("Zoologia", "Zoology")),
]

SUBTHEMES = [
    ({"id": "drake:pkmn", "theme": "drake:pokemon"}, ("Pokémon", "Pokémon")),
    ({"id": "drake:hogwarts", "theme": "drake:harry_potter"}, ("Mundo Bruxo", "Wizarding World")),
    ({"id": "drake:mh_hunts", "theme": "drake:monster_hunter"}, ("Monster Hunter", "Monster Hunter")),
    ({"id": "drake:lol_rift", "theme": "drake:league"}, ("League of Legends", "League of Legends")),
    ({"id": "drake:animals", "theme": "drake:zoology"}, ("Zoologia", "Zoology")),
]

SKILLS = [
    ({"id": "drake:type_advantage", "trigger": "calc_damage", "effect": "mult_damage", "scope": "self", "value": 0.25, "rarity": "base:rare", "requires": {"cards": True}},
     ("Vantagem de Tipo", "Type Advantage"), ("+{value_pct}% de dano nas cartas deste item", "+{value_pct}% damage on this item's cards")),
    ({"id": "drake:felix_felicis", "trigger": "enemy_attack", "effect": "reduce_damage", "chance": 0.25, "value": 6, "rarity": "base:rare"},
     ("Felix Felicis", "Felix Felicis"), ("{chance_pct}% de chance de reduzir um ataque em {value}", "{chance_pct}% chance to reduce an attack by {value}")),
    ({"id": "drake:palico_support", "trigger": "turn_start", "effect": "heal", "value": 2, "rarity": "base:rare"},
     ("Apoio do Palico", "Palico Support"), ("no início do turno, cura {value}", "at turn start, heal {value}")),
    ({"id": "drake:critical_strike", "trigger": "calc_damage", "effect": "mult_damage", "scope": "self", "value": 0.3, "rarity": "base:epic", "requires": {"cards": True}},
     ("Acerto Crítico", "Critical Strike"), ("+{value_pct}% de dano nas cartas deste item", "+{value_pct}% damage on this item's cards")),
    ({"id": "drake:apex_predator", "trigger": "calc_damage", "effect": "add_damage", "min_combo": 3, "value": 5, "rarity": "base:rare"},
     ("Predador Alfa", "Apex Predator"), ("+{value} de dano com combo {min_combo} ou mais", "+{value} damage at combo {min_combo} or higher")),
]

CARDS = [
    # Pokémon (fogo)
    ({"id": "drake:quick_attack", "element": "fire", "cost": 1, "target": "enemy", "hit": {"damage": 6}, "miss": {"damage": 3}}, ("Ataque Rápido", "Quick Attack")),
    ({"id": "drake:flamethrower", "rarity": "base:uncommon", "element": "fire", "cost": 2, "target": "enemy", "hit": {"damage": 14, "burn": 3}, "miss": {"damage": 3}}, ("Lança-Chamas", "Flamethrower")),
    # multielemental: Presa de Fogo (Fogo + Madeira: o Pokémon e a zoologia)
    ({"id": "drake:fire_fang", "rarity": "base:uncommon", "element": "fire", "element2": "wood", "cost": 1, "target": "enemy", "hit": {"damage": 3, "damage2": 3, "burn": 1}, "miss": {"damage": 1, "damage2": 1}}, ("Presa de Fogo", "Fire Fang")),
    # Harry Potter (água)
    ({"id": "drake:stupefy", "rarity": "base:uncommon", "element": "water", "cost": 1, "target": "enemy", "hit": {"damage": 8, "weak": 1}, "miss": {"damage": 1}}, ("Estupefaça", "Stupefy")),
    ({"id": "drake:expelliarmus", "element": "water", "cost": 1, "target": "enemy", "hit": {"damage": 5, "block": 4}, "miss": {"block": 2}}, ("Expelliarmus", "Expelliarmus")),
    ({"id": "drake:expecto_patronum", "rarity": "base:uncommon", "element": "water", "cost": 2, "target": "self", "hit": {"block": 12, "heal": 4}, "miss": {"block": 4}}, ("Expecto Patronum", "Expecto Patronum")),
    # Monster Hunter (terra)
    ({"id": "drake:true_charged_slash", "rarity": "base:rare", "element": "earth", "cost": 3, "target": "enemy", "hit": {"damage": 26, "crush": 2}, "miss": {"damage": 0}}, ("Golpe Carregado Verdadeiro", "True Charged Slash")),
    ({"id": "drake:mega_potion", "element": "earth", "cost": 1, "target": "self", "hit": {"heal": 7}, "miss": {"heal": 2}}, ("Megapoção", "Mega Potion")),
    # League of Legends (metal)
    ({"id": "drake:smite", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 9}, "miss": {"damage": 0}}, ("Golpear", "Smite")),
    ({"id": "drake:judgment", "rarity": "base:uncommon", "element": "metal", "cost": 2, "target": "enemy", "hit": {"damage": 5, "hits": 3, "bleed": 1}, "miss": {"damage": 1, "hits": 3}}, ("Julgamento", "Judgment")),
    # Zoologia (madeira)
    ({"id": "drake:pack_hunt", "element": "wood", "cost": 1, "target": "enemy", "hit": {"damage": 6, "block": 2, "bleed": 1}, "miss": {"damage": 2}}, ("Caça em Bando", "Pack Hunt")),
    ({"id": "drake:camouflage", "rarity": "base:uncommon", "element": "wood", "cost": 1, "target": "self", "hit": {"block": 9, "growth": 2}, "miss": {"block": 3}}, ("Camuflagem", "Camouflage")),
]

AFFIXES = [
    ({"id": "drake:shiny", "slot": "prefix", "rarity": "base:rare", "stats": {"power": 2, "max_hp": 4}}, ("Shiny", "Shiny")),
    ({"id": "drake:of_hogwarts", "slot": "suffix", "rarity": "base:uncommon", "cards": ["drake:expelliarmus"]}, ("de Hogwarts", "of Hogwarts")),
    ({"id": "drake:of_the_guild", "slot": "suffix", "rarity": "base:uncommon", "cards": ["drake:mega_potion"]}, ("da Guilda", "of the Guild")),
    ({"id": "drake:of_the_rift", "slot": "suffix", "rarity": "base:uncommon", "cards": ["drake:smite"]}, ("da Fenda", "of the Rift")),
    ({"id": "drake:feral", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "wood", "value": 2}], "stats": {"max_hp": 4}}, ("Selvagem", "Feral")),
]

ITEMS = [
    # Pokémon
    ({"id": "drake:poke_ball", "image": "art/items/poke_ball.png", "tags": ["trinket", "drake:pokemon"], "weight": 9, "shape": [[0, 0]], "color": "#e53935", "random_cards": [{"tags": ["attack"]}],
      "cards": ["drake:quick_attack"]}, ("Pokébola", "Poké Ball")),
    ({"id": "drake:charmander_tail", "image": "art/items/charmander_tail.png", "weight": 7, "tags": ["weapon", "drake:pokemon"], "shape": [[0, 0], [0, 1]], "color": "#ff7043",
      "cards": ["drake:flamethrower", "drake:fire_fang"], "skills": ["drake:type_advantage"]}, ("Cauda de Charmander", "Charmander's Tail")),
    ({"id": "drake:fire_stone", "image": "art/items/fire_stone.png", "kind": "gem", "rarity": "base:rare", "weight": 4, "shape": [[0, 0]], "color": "#ff5722",
      "skills": [{"skill": "base:elemental_fury", "element": "fire", "value": 3}]}, ("Pedra do Fogo", "Fire Stone")),
    # exótico: único, fixo, fora do sorteio; sempre cai ao vencer o Mewtwo
    ({"id": "drake:master_ball", "image": "art/items/master_ball.png", "rarity": "base:exotic", "drops_from": ["drake:mewtwo"], "tags": ["trinket", "drake:pokemon"],
      "shape": [[0, 0]], "color": "#7e57c2", "cards": ["drake:quick_attack", "drake:flamethrower", "drake:fire_fang"],
      "skills": ["drake:type_advantage"]}, ("Master Ball", "Master Ball")),
    # Harry Potter
    ({"id": "drake:elder_wand", "image": "art/items/elder_wand.png", "weight": 6, "tags": ["weapon", "staff", "magic", "drake:harry_potter"], "sockets": 1, "shape": [[0, 0], [0, 1]], "color": "#8d6e63",
      "cards": ["drake:stupefy", "drake:expelliarmus"], "skills": [{"skill": "base:sharp", "value": 2}]}, ("Varinha das Varinhas", "Elder Wand")),
    ({"id": "drake:invisibility_cloak", "image": "art/items/invisibility_cloak.png", "tags": ["armor", "garment", "drake:harry_potter"], "weight": 5, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#90a4ae",
      "cards": ["drake:expecto_patronum"], "skills": ["drake:felix_felicis"]}, ("Capa da Invisibilidade", "Invisibility Cloak")),
    ({"id": "drake:time_turner", "image": "art/items/time_turner.png", "tags": ["trinket", "magic", "drake:harry_potter"], "weight": 3, "shape": [[0, 0]], "color": "#ffd54f",
      "skills": ["base:inspiration"]}, ("Vira-Tempo", "Time-Turner")),
    # relíquia (Harry Potter): mais energia por turno, mas os inimigos acham você (-1 de armadura)
    ({"id": "drake:marauders_map", "image": "art/items/marauders_map.png", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#d7ccc8",
      "stats": {"energy": 1, "armor": -1}, "tag_weights": {"magic": 1.5, "drake:harry_potter": 1.5}}, ("Mapa do Maroto", "Marauder's Map")),
    # Monster Hunter
    ({"id": "drake:great_sword", "image": "art/items/great_sword.png", "weight": 6, "tags": ["weapon", "sword", "drake:monster_hunter"], "shape": [[0, 0], [0, 1], [0, 2], [1, 2]], "color": "#a1887f",
      "cards": ["drake:true_charged_slash", "base:pebble"]}, ("Espadão", "Great Sword")),
    ({"id": "drake:palico_charm", "image": "art/items/palico_charm.png", "tags": ["trinket", "drake:monster_hunter"], "weight": 7, "shape": [[0, 0]], "color": "#ffcc80",
      "cards": ["drake:mega_potion"], "skills": ["drake:palico_support"]}, ("Amuleto do Palico", "Palico Charm")),
    ({"id": "drake:wyvern_gem", "image": "art/items/wyvern_gem.png", "kind": "gem", "rarity": "base:epic", "weight": 2, "shape": [[0, 0]], "color": "#c62828",
      "stats": {"power": 2, "max_hp": 6}}, ("Gema de Wyvern", "Wyvern Gem")),
    # League of Legends
    ({"id": "drake:infinity_edge", "image": "art/items/infinity_edge.png", "weight": 5, "tags": ["weapon", "sword", "drake:league"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#ffca28",
      "cards": ["drake:judgment", "drake:smite"], "skills": ["drake:critical_strike"]}, ("Gume do Infinito", "Infinity Edge")),
    ({"id": "drake:dorans_shield", "image": "art/items/dorans_shield.png", "tags": ["armor", "shield", "drake:league"], "weight": 9, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#78909c",
      "cards": ["base:wall"], "stats": {"armor": 1}, "skills": [{"skill": "base:vigor", "value": 4}]}, ("Escudo de Doran", "Doran's Shield")),
    # Zoologia
    ({"id": "drake:wolf_fang", "image": "art/items/wolf_fang.png", "weight": 8, "tags": ["weapon", "dagger", "drake:zoology"], "shape": [[0, 0], [0, 1]], "color": "#bdbdbd",
      "cards": ["drake:pack_hunt", "drake:pack_hunt"], "skills": ["drake:apex_predator"]}, ("Presa de Lobo", "Wolf Fang")),
    ({"id": "drake:field_guide", "image": "art/items/field_guide.png", "tags": ["book", "drake:zoology"], "weight": 8, "shape": [[0, 0], [0, 1]], "color": "#689f38", "random_cards": [{"any": ["wood"]}],
      "cards": ["drake:camouflage"]}, ("Guia de Campo", "Field Guide")),
]

ENEMIES = [
    # Pokémon (fogo)
    ({"id": "drake:wild_growlithe", "tags": ["drake:pokemon"], "element": "fire", "hp": 24, "moves": [
        {"id": "ember", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "bite", "attack": 4, "block": 3, "weight": 1}]},
     ("Growlithe Selvagem", "Wild Growlithe")),
    ({"id": "drake:rocket_grunt", "tags": ["drake:pokemon"], "element": "fire", "hp": 32, "moves": [
        {"id": "koffing_smog", "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "prepare_for_trouble", "block": 7, "weight": 1}]},
     ("Recruta da Equipe Rocket", "Team Rocket Grunt")),
    ({"id": "drake:blaine", "tags": ["drake:pokemon"], "role": "elite", "element": "fire", "hp": 72, "opener": "quiz", "moves": [
        {"id": "quiz", "block": 10, "weight": 1}, {"id": "fire_blast", "attack": 16, "weight": 1}, {"id": "flame_wheel", "attack": 11, "weight": 2}]},
     ("Líder de Ginásio Blaine", "Gym Leader Blaine")),
    ({"id": "drake:mewtwo", "tags": ["drake:pokemon"], "role": "boss", "element": "fire", "hp": 108, "opener": "barrier", "moves": [
        {"id": "psystrike", "attack": 13, "weight": 2, "max_repeat": 2}, {"id": "shadow_ball", "attack": 20, "weight": 1}, {"id": "barrier", "block": 12, "heal": 8, "weight": 1}]},
     ("Mewtwo", "Mewtwo")),
    # variantes de rank
    ({"id": "drake:rocket_grunt_vet", "variant_of": "drake:rocket_grunt", "rank": "base:veteran", "tags": ["drake:pokemon"],
      "extra_moves": [{"id": "double_battle", "attack": 4, "hits": 2, "burn": 1, "weight": 1}]}, ("Recruta da Equipe Rocket Veterano", "Veteran Team Rocket Grunt")),
    # Harry Potter (água)
    ({"id": "drake:dementor", "tags": ["drake:harry_potter"], "element": "water", "hp": 30, "moves": [
        {"id": "kiss", "weak": 1, "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "chill", "attack": 3, "block": 5, "heal": 2, "weight": 1}]},
     ("Dementador", "Dementor")),
    ({"id": "drake:death_eater", "tags": ["drake:harry_potter"], "element": "water", "hp": 28, "moves": [
        {"id": "crucio", "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "protego", "block": 7, "weight": 1}]},
     ("Comensal da Morte", "Death Eater")),
    ({"id": "drake:basilisk", "tags": ["drake:harry_potter"], "role": "elite", "element": "water", "hp": 76, "opener": "coil", "moves": [
        {"id": "coil", "poison": 3, "block": 12, "weight": 1}, {"id": "venom_fang", "attack": 12, "weight": 2}, {"id": "deadly_gaze", "attack": 17, "weight": 1}]},
     ("Basilisco", "Basilisk")),
    ({"id": "drake:voldemort", "tags": ["drake:harry_potter"], "role": "boss", "element": "water", "hp": 112, "opener": "horcrux", "moves": [
        {"id": "dark_curse", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "avada_kedavra", "attack": 22, "weight": 1}, {"id": "horcrux", "block": 10, "heal": 10, "weight": 1}]},
     ("Lorde Voldemort", "Lord Voldemort")),
    # Monster Hunter (terra)
    ({"id": "drake:velociprey", "tags": ["drake:monster_hunter"], "element": "earth", "hp": 22, "moves": [
        {"id": "pounce", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "hop_back", "block": 5, "weight": 1}]},
     ("Velociprey", "Velociprey")),
    ({"id": "drake:great_jagras", "tags": ["drake:monster_hunter"], "element": "earth", "hp": 40, "moves": [
        {"id": "swallow", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "bloat", "block": 8, "heal": 3, "weight": 1}]},
     ("Grande Jagras", "Great Jagras")),
    ({"id": "drake:diablos", "tags": ["drake:monster_hunter"], "role": "elite", "element": "earth", "hp": 80, "opener": "burrow", "moves": [
        {"id": "burrow", "crush": 2, "block": 13, "weight": 1}, {"id": "horn_charge", "attack": 17, "weight": 1}, {"id": "tail_slam", "attack": 11, "weight": 2}]},
     ("Diablos", "Diablos")),
    ({"id": "drake:fatalis", "tags": ["drake:monster_hunter"], "role": "boss", "element": "earth", "hp": 120, "opener": "intimidate", "moves": [
        {"id": "claw", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "hellfire", "attack": 22, "weight": 1}, {"id": "intimidate", "block": 16, "weight": 1}]},
     ("Fatalis", "Fatalis")),
    ({"id": "drake:velociprey_vet", "variant_of": "drake:velociprey", "rank": "base:veteran", "tags": ["drake:monster_hunter"],
      "extra_moves": [{"id": "pack_leap", "attack": 6, "bleed": 2, "weight": 1}]}, ("Velociprey Veterano", "Veteran Velociprey")),
    # League of Legends (metal)
    ({"id": "drake:caster_minion", "tags": ["drake:league"], "element": "metal", "hp": 20, "moves": [
        {"id": "bolt", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "huddle", "attack": 2, "block": 4, "weight": 1}]},
     ("Tropa Mago", "Caster Minion")),
    ({"id": "drake:cannon_minion", "tags": ["drake:league"], "element": "metal", "hp": 40, "moves": [
        {"id": "cannon_shot", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "siege", "block": 9, "weight": 1}]},
     ("Tropa de Cerco", "Cannon Minion")),
    ({"id": "drake:baron_nashor", "tags": ["drake:league"], "role": "elite", "element": "metal", "hp": 82, "opener": "acid_pool", "moves": [
        {"id": "acid_pool", "vulnerable": 1, "attack": 6, "block": 10, "weight": 1}, {"id": "tentacle_knock", "attack": 12, "weight": 2}, {"id": "voracious_corrosion", "attack": 17, "weight": 1}]},
     ("Barão Na'Shor", "Baron Nashor")),
    ({"id": "drake:elder_dragon", "tags": ["drake:league"], "role": "boss", "element": "metal", "hp": 115, "opener": "aspect", "moves": [
        {"id": "aspect", "block": 12, "heal": 8, "weight": 1}, {"id": "elder_flame", "attack": 13, "weight": 2, "max_repeat": 2}, {"id": "execute", "attack": 22, "weight": 1}]},
     ("Dragão Ancião", "Elder Dragon")),
    # Zoologia (madeira)
    ({"id": "drake:honey_badger", "tags": ["drake:zoology"], "element": "wood", "hp": 26, "moves": [
        {"id": "maul", "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "thick_hide", "block": 6, "weight": 1}]},
     ("Texugo-do-mel", "Honey Badger")),
    ({"id": "drake:komodo_dragon", "tags": ["drake:zoology"], "element": "wood", "hp": 38, "moves": [
        {"id": "venom_bite", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "bask", "block": 6, "heal": 3, "weight": 1}]},
     ("Dragão-de-komodo", "Komodo Dragon")),
    ({"id": "drake:silverback", "tags": ["drake:zoology"], "role": "elite", "element": "wood", "hp": 78, "opener": "chest_beat", "moves": [
        {"id": "chest_beat", "block": 12, "weight": 1}, {"id": "pummel", "attack": 12, "weight": 2}, {"id": "charge", "attack": 16, "weight": 1}]},
     ("Gorila Costas-prateadas", "Silverback Gorilla")),
    ({"id": "drake:saltwater_croc", "tags": ["drake:zoology"], "role": "boss", "element": "wood", "hp": 112, "opener": "ambush", "moves": [
        {"id": "ambush", "bleed": 2, "attack": 8, "block": 12, "weight": 1}, {"id": "death_roll", "attack": 21, "weight": 1}, {"id": "jaws", "attack": 12, "weight": 2, "max_repeat": 2}]},
     ("Crocodilo-de-água-salgada", "Saltwater Crocodile")),
]

ENCOUNTERS = [
    {"id": "drake:tall_grass", "tier": 1, "enemies": ["drake:wild_growlithe", "drake:wild_growlithe"]},
    {"id": "drake:rocket_hideout", "tier": 3, "enemies": ["drake:rocket_grunt", "drake:rocket_grunt", "drake:wild_growlithe"]},
    {"id": "drake:cinnabar_gym", "kind": "miniboss", "tier": 3, "enemies": ["drake:blaine"]},
    {"id": "drake:azkaban", "tier": 1, "enemies": ["drake:dementor", "drake:dementor"]},
    {"id": "drake:graveyard", "tier": 3, "enemies": ["drake:death_eater", "drake:death_eater", "drake:dementor"]},
    {"id": "drake:chamber_of_secrets", "kind": "miniboss", "tier": 3, "enemies": ["drake:basilisk"]},
    {"id": "drake:ancient_forest", "tier": 1, "enemies": ["drake:velociprey", "drake:velociprey"]},
    {"id": "drake:jagras_pack", "tier": 3, "enemies": ["drake:great_jagras", "drake:velociprey", "drake:velociprey"]},
    {"id": "drake:wildspire_waste", "kind": "miniboss", "tier": 3, "enemies": ["drake:diablos"]},
    {"id": "drake:minion_wave", "tier": 1, "enemies": ["drake:caster_minion", "drake:caster_minion", "drake:caster_minion"]},
    {"id": "drake:siege_wave", "tier": 3, "enemies": ["drake:cannon_minion", "drake:caster_minion", "drake:caster_minion"]},
    {"id": "drake:baron_pit", "kind": "miniboss", "tier": 3, "enemies": ["drake:baron_nashor"]},
    {"id": "drake:savanna", "tier": 1, "enemies": ["drake:honey_badger", "drake:honey_badger"]},
    {"id": "drake:komodo_island", "tier": 3, "enemies": ["drake:komodo_dragon", "drake:komodo_dragon"]},
    {"id": "drake:misty_mountains", "kind": "miniboss", "tier": 3, "enemies": ["drake:silverback"]},
    # encontros mistos
    {"id": "drake:safari_zone", "tier": 2, "enemies": ["drake:wild_growlithe", "drake:komodo_dragon"]},
    {"id": "drake:forbidden_forest", "tier": 2, "enemies": ["drake:dementor", "drake:honey_badger"]},
]

# Classe inicial do mod: liberada ao derrotar o Blaine (elite do tema Pokémon).
BUILDS = [
    ({"id": "drake:trainer", "color": "#e53935",
      "items": ["drake:poke_ball", "drake:charmander_tail", "base:canteen", "base:dagger", "base:rune_stone"],
      "tag_weights": {"drake:pokemon": 2.0},
      "unlock": {"stat": "kills:drake:blaine", "at_least": 1}},
     ("Treinador Pokémon", "Pokémon Trainer"),
     ("Pokébola e Cauda de Charmander; o loot puxa itens de Pokémon. Liberada ao derrotar o Blaine.",
      "Poké Ball and Charmander's Tail; loot leans to Pokémon items. Unlocked by defeating Blaine.")),
]

# Subtema de zona: Kanto, só em zonas de chefe, só inimigos de Pokémon e o Mewtwo fixo
# (a Master Ball cai dele).
ZONE_THEMES = [
    ({"id": "drake:kanto", "subtheme": True, "image": "art/zones/kanto.png", "color": "#e53935", "chance": 0.3,
      "only_end": ["boss"], "enemy_tags": ["drake:pokemon"], "boss": "drake:mewtwo", "tag_weights": {"drake:pokemon": 3.0}},
     ("Kanto (Pokémon)", "Kanto (Pokémon)")),
]
