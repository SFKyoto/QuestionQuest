"""Mod Pinguim: Sonic, NieR Replicant, Kingdom Hearts, Mega Man X e Zero, e Inazuma Eleven (Super Onze).

Elemento sugerido para cada tema (os inimigos e itens de cada tema usam esse elemento):
  madeira -> Sonic            terra -> NieR Replicant     água -> Kingdom Hearts
  metal   -> Mega Man X/Zero  fogo  -> Inazuma Eleven
"""

META = {"id": "pinguim", "image": "art/icon.png", "name": "Pinguim", "version": "1.0.0", "author": "Akira",
        "description": "Sonic, NieR Replicant, Kingdom Hearts, Mega Man X e Zero, e Inazuma Eleven (Super Onze)."}

THEMES = [
    ({"id": "pinguim:sonic"}, ("Sonic", "Sonic")),
    ({"id": "pinguim:nier"}, ("NieR Replicant", "NieR Replicant")),
    ({"id": "pinguim:kingdom_hearts"}, ("Kingdom Hearts", "Kingdom Hearts")),
    ({"id": "pinguim:megaman"}, ("Mega Man X e Zero", "Mega Man X and Zero")),
    ({"id": "pinguim:inazuma"}, ("Inazuma Eleven (Super Onze)", "Inazuma Eleven")),
]

SUBTHEMES = [
    ({"id": "pinguim:sonic_speed", "theme": "pinguim:sonic"}, ("Sonic the Hedgehog", "Sonic the Hedgehog")),
    ({"id": "pinguim:replicant", "theme": "pinguim:nier"}, ("NieR Replicant", "NieR Replicant")),
    ({"id": "pinguim:keyblade", "theme": "pinguim:kingdom_hearts"}, ("Kingdom Hearts", "Kingdom Hearts")),
    ({"id": "pinguim:mmx", "theme": "pinguim:megaman"}, ("Mega Man X", "Mega Man X")),
    ({"id": "pinguim:mmz", "theme": "pinguim:megaman"}, ("Mega Man Zero", "Mega Man Zero")),
    ({"id": "pinguim:raimon", "theme": "pinguim:inazuma"}, ("Inazuma Eleven", "Inazuma Eleven")),
]

SKILLS = [
    ({"id": "pinguim:rings", "trigger": "enemy_attack", "effect": "reduce_damage", "chance": 0.3, "value": 5, "rarity": "base:rare"},
     ("Anéis", "Rings"), ("{chance_pct}% de chance de reduzir um ataque em {value}", "{chance_pct}% chance to reduce an attack by {value}")),
    ({"id": "pinguim:grimoire_weiss", "trigger": "answer_correct", "effect": "gain_block", "value": 3, "rarity": "base:uncommon"},
     ("Grimoire Weiss", "Grimoire Weiss"), ("ao acertar, ganha {value} de bloqueio", "on a correct answer, gain {value} block")),
    ({"id": "pinguim:keyblade_master", "trigger": "calc_damage", "effect": "mult_damage", "scope": "self", "value": 0.25, "rarity": "base:rare", "requires": {"cards": True}},
     ("Mestre da Keyblade", "Keyblade Master"), ("+{value_pct}% de dano nas cartas deste item", "+{value_pct}% damage on this item's cards")),
    ({"id": "pinguim:light_armor", "trigger": "turn_start", "effect": "gain_block", "value": 3, "rarity": "base:rare"},
     ("Armadura de Luz", "Light Armor"), ("no início do turno, ganha {value} de bloqueio", "at turn start, gain {value} block")),
    ({"id": "pinguim:cyber_elf", "trigger": "answer_wrong", "effect": "keep_combo", "chance": 0.3, "rarity": "base:rare"},
     ("Ciber-Elfo", "Cyber-elf"), ("ao errar, {chance_pct}% de chance de manter o combo", "on a wrong answer, {chance_pct}% chance to keep the combo")),
    ({"id": "pinguim:team_spirit", "trigger": "calc_damage", "effect": "add_damage", "min_combo": 2, "value": 3, "rarity": "base:uncommon"},
     ("Espírito de Equipe", "Team Spirit"), ("+{value} de dano com combo {min_combo} ou mais", "+{value} damage at combo {min_combo} or higher")),
]

CARDS = [
    # Sonic (madeira)
    ({"id": "pinguim:spin_dash", "element": "wood", "cost": 1, "target": "enemy", "hit": {"damage": 4, "hits": 2}, "miss": {"damage": 1, "hits": 2}}, ("Spin Dash", "Spin Dash")),
    ({"id": "pinguim:ring_burst", "element": "wood", "cost": 1, "target": "self", "hit": {"heal": 5, "block": 3}, "miss": {"heal": 2}}, ("Chuva de Anéis", "Ring Burst")),
    ({"id": "pinguim:chaos_control", "rarity": "base:rare", "element": "wood", "cost": 1, "target": "self", "hit": {"draw": 2, "energy": 1, "block": 4}, "miss": {"draw": 1}}, ("Chaos Control", "Chaos Control")),
    # NieR Replicant (terra)
    ({"id": "pinguim:dark_lance", "element": "earth", "cost": 1, "target": "enemy", "hit": {"damage": 7}, "miss": {"damage": 2}}, ("Lança Sombria", "Dark Lance")),
    ({"id": "pinguim:dark_hand", "rarity": "base:uncommon", "element": "earth", "cost": 2, "target": "enemy", "hit": {"damage": 15, "crush": 1}, "miss": {"damage": 3}}, ("Mão Sombria", "Dark Hand")),
    # Kingdom Hearts (água)
    ({"id": "pinguim:strike_raid", "element": "water", "cost": 1, "target": "enemy", "hit": {"damage": 5, "current": 2}, "miss": {"damage": 1}}, ("Strike Raid", "Strike Raid")),
    ({"id": "pinguim:curaga", "rarity": "base:uncommon", "element": "water", "cost": 1, "target": "self", "hit": {"heal": 8, "block": 3}, "miss": {"heal": 3}}, ("Curaga", "Curaga")),
    ({"id": "pinguim:ars_arcanum", "rarity": "base:rare", "element": "water", "cost": 2, "target": "enemy", "hit": {"damage": 5, "hits": 4}, "miss": {"damage": 1, "hits": 4}}, ("Ars Arcanum", "Ars Arcanum")),
    # Mega Man X e Zero (metal)
    ({"id": "pinguim:x_buster", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 8}, "miss": {"damage": 2}}, ("X-Buster", "X-Buster")),
    ({"id": "pinguim:charge_shot", "rarity": "base:uncommon", "element": "metal", "cost": 2, "target": "enemy", "hit": {"damage": 13, "pierce": True}, "miss": {"damage": 3}}, ("Tiro Carregado", "Charge Shot")),
    ({"id": "pinguim:z_saber", "rarity": "base:uncommon", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 7, "bleed": 2}, "miss": {"damage": 1}}, ("Z-Saber", "Z-Saber")),
    # Inazuma Eleven (fogo)
    ({"id": "pinguim:fire_tornado", "element": "fire", "cost": 1, "target": "enemy", "hit": {"damage": 6, "burn": 2}, "miss": {"damage": 2}}, ("Tornado de Fogo", "Fire Tornado")),
    ({"id": "pinguim:god_hand", "rarity": "base:uncommon", "element": "fire", "cost": 1, "target": "self", "hit": {"block": 10, "fortified": 1}, "miss": {"block": 3}}, ("God Hand", "God Hand")),
    # multielemental épica: Inazuma Break (Fogo + Madeira: o chute do trio, com Sonic na velocidade)
    ({"id": "pinguim:inazuma_break", "rarity": "base:epic", "element": "fire", "element2": "wood", "cost": 2, "target": "enemy", "hit": {"damage": 9, "damage2": 9, "burn": 2}, "miss": {"damage": 2, "damage2": 2}}, ("Inazuma Break", "Inazuma Break")),
]

AFFIXES = [
    ({"id": "pinguim:supersonic", "slot": "prefix", "rarity": "base:rare", "stats": {"power": 2, "max_hp": 4}}, ("Supersônico", "Supersonic")),
    ({"id": "pinguim:of_green_hill", "slot": "suffix", "rarity": "base:uncommon", "cards": ["pinguim:spin_dash"]}, ("de Green Hill", "of Green Hill")),
    ({"id": "pinguim:of_the_hunter", "slot": "suffix", "rarity": "base:uncommon", "cards": ["pinguim:x_buster"]}, ("do Caçador", "of the Hunter")),
    ({"id": "pinguim:of_raimon", "slot": "suffix", "rarity": "base:uncommon", "cards": ["pinguim:fire_tornado"]}, ("do Raimon", "of Raimon")),
    ({"id": "pinguim:heartless", "slot": "prefix", "rarity": "base:uncommon", "skills": [{"skill": "base:elemental_fury", "element": "water", "value": 2}], "stats": {"max_hp": 4}}, ("Sem Coração", "Heartless")),
]

ITEMS = [
    # Sonic
    ({"id": "pinguim:speed_shoes", "tags": ["armor", "garment", "pinguim:sonic"], "weight": 8, "shape": [[0, 0], [1, 0]], "color": "#e53935",
      "cards": ["pinguim:spin_dash", "pinguim:spin_dash"]}, ("Tênis Velozes", "Speed Shoes")),
    ({"id": "pinguim:gold_ring", "tags": ["trinket", "pinguim:sonic"], "weight": 8, "shape": [[0, 0]], "color": "#ffd600",
      "cards": ["pinguim:ring_burst"], "skills": ["pinguim:rings"]}, ("Anel de Ouro", "Gold Ring")),
    # exótico: único, fixo, fora do sorteio; sempre cai ao vencer o Dr. Eggman
    ({"id": "pinguim:chaos_emerald", "rarity": "base:exotic", "drops_from": ["pinguim:eggman"], "tags": ["trinket", "magic", "pinguim:sonic"],
      "shape": [[0, 0]], "color": "#00c853", "cards": ["pinguim:chaos_control", "pinguim:spin_dash", "pinguim:spin_dash"],
      "skills": ["base:inspiration"]}, ("Esmeralda do Caos", "Chaos Emerald")),
    # NieR Replicant
    ({"id": "pinguim:grimoire_weiss_book", "tags": ["book", "magic", "pinguim:nier"], "weight": 6, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#eeeeee",
      "cards": ["pinguim:dark_lance", "pinguim:dark_hand"], "skills": ["pinguim:grimoire_weiss"]}, ("Grimoire Weiss", "Grimoire Weiss")),
    ({"id": "pinguim:nameless_blade", "tags": ["weapon", "sword", "pinguim:nier"], "weight": 8, "sockets": 1, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#757575",
      "cards": ["pinguim:dark_lance", "base:pebble"], "skills": [{"skill": "base:sharp", "value": 2}]}, ("Lâmina sem Nome", "Nameless Blade")),
    ({"id": "pinguim:lunar_tear", "kind": "gem", "rarity": "base:rare", "weight": 4, "shape": [[0, 0]], "color": "#b3e5fc",
      "skills": [{"skill": "base:elemental_fury", "element": "earth", "value": 3}]}, ("Lágrima Lunar", "Lunar Tear")),
    # Kingdom Hearts
    ({"id": "pinguim:kingdom_key", "tags": ["weapon", "sword", "magic", "pinguim:kingdom_hearts"], "weight": 6, "sockets": 1, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#c0c0c0",
      "cards": ["pinguim:strike_raid", "pinguim:ars_arcanum"], "skills": ["pinguim:keyblade_master"]}, ("Keyblade Reino", "Kingdom Key")),
    ({"id": "pinguim:paopu_fruit", "tags": ["vessel", "pinguim:kingdom_hearts"], "weight": 8, "shape": [[0, 0]], "color": "#ffeb3b",
      "cards": ["pinguim:curaga"], "skills": [{"skill": "base:tidal_grace", "element": "water", "value": 3}]}, ("Fruta Paopu", "Paopu Fruit")),
    # relíquia (Kingdom Hearts): +1 de combo máximo, mas menos vida
    ({"id": "pinguim:crown_pendant", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#cfd8dc",
      "stats": {"max_combo": 1, "max_hp": -6}, "tag_weights": {"magic": 1.5, "pinguim:kingdom_hearts": 1.5}}, ("Colar da Coroa", "Crown Necklace")),
    # Mega Man X e Zero
    ({"id": "pinguim:x_armor", "tags": ["armor", "pinguim:megaman"], "weight": 7, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#1e88e5",
      "cards": ["pinguim:x_buster", "pinguim:charge_shot"], "skills": ["pinguim:light_armor"]}, ("Armadura de X", "X's Armor")),
    ({"id": "pinguim:z_saber_hilt", "tags": ["weapon", "sword", "pinguim:megaman"], "weight": 7, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#43a047",
      "cards": ["pinguim:z_saber", "pinguim:z_saber"]}, ("Cabo do Z-Saber", "Z-Saber Hilt")),
    ({"id": "pinguim:cyber_elf_jar", "tags": ["trinket", "magic", "pinguim:megaman"], "weight": 5, "shape": [[0, 0]], "color": "#80deea",
      "skills": ["pinguim:cyber_elf"]}, ("Ciber-Elfo", "Cyber-elf")),
    # Inazuma Eleven
    ({"id": "pinguim:soccer_ball", "tags": ["weapon", "pinguim:inazuma"], "weight": 9, "shape": [[0, 0]], "color": "#fafafa",
      "cards": ["pinguim:fire_tornado", "pinguim:fire_tornado"]}, ("Bola de Futebol", "Soccer Ball")),
    ({"id": "pinguim:goalkeeper_gloves", "tags": ["armor", "garment", "pinguim:inazuma"], "weight": 7, "shape": [[0, 0], [1, 0]], "color": "#ff9800",
      "cards": ["pinguim:god_hand"], "skills": [{"skill": "base:vigor", "value": 4}]}, ("Luvas de Goleiro", "Goalkeeper Gloves")),
    ({"id": "pinguim:raimon_jersey", "tags": ["garment", "pinguim:inazuma"], "weight": 5, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#1565c0",
      "cards": ["pinguim:inazuma_break"], "skills": ["pinguim:team_spirit"]}, ("Camisa do Raimon", "Raimon Jersey")),
]

ENEMIES = [
    # Sonic (madeira)
    ({"id": "pinguim:motobug", "element": "wood", "hp": 22, "moves": [
        {"id": "ram", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "reverse", "block": 5, "weight": 1}]},
     ("Motobug", "Motobug")),
    ({"id": "pinguim:buzz_bomber", "element": "wood", "hp": 30, "moves": [
        {"id": "sting_shot", "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "hover", "attack": 3, "block": 5, "weight": 1}]},
     ("Buzz Bomber", "Buzz Bomber")),
    ({"id": "pinguim:metal_sonic", "role": "elite", "element": "wood", "hp": 74, "opener": "overdrive", "moves": [
        {"id": "overdrive", "block": 12, "weight": 1}, {"id": "spin_attack", "attack": 12, "weight": 2}, {"id": "black_shield_dash", "attack": 16, "weight": 1}]},
     ("Metal Sonic", "Metal Sonic")),
    ({"id": "pinguim:eggman", "role": "boss", "element": "wood", "hp": 110, "opener": "egg_mobile", "moves": [
        {"id": "wrecking_ball", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "death_egg_laser", "attack": 21, "weight": 1}, {"id": "egg_mobile", "block": 12, "heal": 8, "weight": 1}]},
     ("Dr. Eggman", "Dr. Eggman")),
    # NieR Replicant (terra)
    ({"id": "pinguim:small_shade", "element": "earth", "hp": 24, "moves": [
        {"id": "claw", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "dissolve", "attack": 2, "block": 5, "weight": 1}]},
     ("Sombra Pequena", "Small Shade")),
    ({"id": "pinguim:armored_shade", "element": "earth", "hp": 40, "moves": [
        {"id": "smash", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "brace", "block": 8, "weight": 1}]},
     ("Sombra Blindada", "Armored Shade")),
    ({"id": "pinguim:hook", "role": "elite", "element": "earth", "hp": 78, "opener": "burrow", "moves": [
        {"id": "burrow", "crush": 2, "block": 12, "weight": 1}, {"id": "tail_sweep", "attack": 11, "weight": 2}, {"id": "dark_breath", "attack": 16, "weight": 1}]},
     ("Hook", "Hook")),
    ({"id": "pinguim:shadowlord", "role": "boss", "element": "earth", "hp": 115, "opener": "grimoire_noir", "moves": [
        {"id": "dark_orbs", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "black_scrawl", "attack": 21, "weight": 1}, {"id": "grimoire_noir", "block": 14, "heal": 6, "weight": 1}]},
     ("Rei Sombrio", "Shadowlord")),
    ({"id": "pinguim:small_shade_vet", "variant_of": "pinguim:small_shade", "rank": "base:veteran", "tags": ["pinguim:nier"],
      "extra_moves": [{"id": "black_scrawl", "attack": 6, "weak": 1, "weight": 1}]}, ("Sombra Pequena Veterana", "Veteran Small Shade")),
    # Kingdom Hearts (água)
    ({"id": "pinguim:shadow_heartless", "element": "water", "hp": 22, "moves": [
        {"id": "scratch", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "sink", "block": 5, "weight": 1}]},
     ("Shadow", "Shadow")),
    ({"id": "pinguim:nobody_dusk", "element": "water", "hp": 32, "moves": [
        {"id": "whip", "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "twist", "attack": 3, "block": 6, "weight": 1}]},
     ("Dusk", "Dusk")),
    ({"id": "pinguim:darkside", "role": "elite", "element": "water", "hp": 76, "opener": "dark_pool", "moves": [
        {"id": "dark_pool", "block": 12, "weight": 1}, {"id": "heartless_rain", "attack": 11, "weight": 2}, {"id": "giant_fist", "attack": 17, "weight": 1}]},
     ("Lado Sombrio", "Darkside")),
    ({"id": "pinguim:ansem", "role": "boss", "element": "water", "hp": 112, "opener": "guardian", "moves": [
        {"id": "guardian", "weak": 1, "attack": 8, "block": 10, "weight": 1}, {"id": "dark_strike", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "kingdom_hearts", "attack": 22, "weight": 1}]},
     ("Ansem, Buscador da Escuridão", "Ansem, Seeker of Darkness")),
    # Mega Man X e Zero (metal)
    ({"id": "pinguim:mettaur", "element": "metal", "hp": 20, "moves": [
        {"id": "pellet", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "hide", "block": 7, "weight": 1}]},
     ("Mettaur", "Mettaur")),
    ({"id": "pinguim:pantheon_hunter", "element": "metal", "hp": 34, "moves": [
        {"id": "buster_shot", "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "guard", "attack": 3, "block": 6, "weight": 1}]},
     ("Pantheon Hunter", "Pantheon Hunter")),
    ({"id": "pinguim:vile", "role": "elite", "element": "metal", "hp": 78, "opener": "ride_armor", "moves": [
        {"id": "ride_armor", "block": 13, "weight": 1}, {"id": "shoulder_cannon", "attack": 12, "weight": 2}, {"id": "electric_shock", "vulnerable": 1, "attack": 14, "weight": 1}]},
     ("Vile", "Vile")),
    ({"id": "pinguim:sigma", "role": "boss", "element": "metal", "hp": 115, "opener": "sigma_virus", "moves": [
        {"id": "sigma_virus", "bleed": 2, "attack": 8, "block": 12, "weight": 1}, {"id": "beam_saber", "attack": 13, "weight": 2, "max_repeat": 2}, {"id": "wolf_sigma", "attack": 22, "weight": 1}]},
     ("Sigma", "Sigma")),
    ({"id": "pinguim:pantheon_hunter_vet", "variant_of": "pinguim:pantheon_hunter", "rank": "base:veteran", "tags": ["pinguim:megaman"],
      "extra_moves": [{"id": "triple_shot", "attack": 4, "hits": 2, "weight": 1}]}, ("Pantheon Hunter Veterano", "Veteran Pantheon Hunter")),
    # Inazuma Eleven (fogo)
    ({"id": "pinguim:rival_striker", "element": "fire", "hp": 24, "moves": [
        {"id": "shoot", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "dribble", "attack": 3, "block": 4, "weight": 1}]},
     ("Atacante Rival", "Rival Striker")),
    ({"id": "pinguim:teikoku_defender", "element": "fire", "hp": 38, "moves": [
        {"id": "slide_tackle", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "wall", "block": 8, "weight": 1}]},
     ("Zagueiro da Teikoku", "Teikoku Defender")),
    ({"id": "pinguim:kidou", "role": "elite", "element": "fire", "hp": 72, "opener": "tactics", "moves": [
        {"id": "tactics", "block": 11, "weight": 1}, {"id": "illusion_ball", "attack": 11, "weight": 2}, {"id": "death_zone", "burn": 2, "attack": 15, "weight": 1}]},
     ("Kidou Yuuto", "Jude Sharp")),
    ({"id": "pinguim:zeus_captain", "role": "boss", "element": "fire", "hp": 108, "opener": "aqua_of_gods", "moves": [
        {"id": "aqua_of_gods", "block": 12, "heal": 8, "weight": 1}, {"id": "heavens_time", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "gungnir", "attack": 20, "weight": 1}]},
     ("Capitão da Zeus", "Zeus Captain")),
]

ENCOUNTERS = [
    {"id": "pinguim:green_hill", "tier": 1, "enemies": ["pinguim:motobug", "pinguim:motobug"]},
    {"id": "pinguim:badnik_swarm", "tier": 3, "enemies": ["pinguim:buzz_bomber", "pinguim:motobug", "pinguim:buzz_bomber"]},
    {"id": "pinguim:stardust_speedway", "kind": "miniboss", "tier": 3, "enemies": ["pinguim:metal_sonic"]},
    {"id": "pinguim:northern_plains", "tier": 1, "enemies": ["pinguim:small_shade", "pinguim:small_shade"]},
    {"id": "pinguim:lost_shrine", "tier": 3, "enemies": ["pinguim:armored_shade", "pinguim:small_shade", "pinguim:small_shade"]},
    {"id": "pinguim:hook_lair", "kind": "miniboss", "tier": 3, "enemies": ["pinguim:hook"]},
    {"id": "pinguim:traverse_town", "tier": 1, "enemies": ["pinguim:shadow_heartless", "pinguim:shadow_heartless"]},
    {"id": "pinguim:twilight_town", "tier": 3, "enemies": ["pinguim:nobody_dusk", "pinguim:shadow_heartless", "pinguim:nobody_dusk"]},
    {"id": "pinguim:dive_to_the_heart", "kind": "miniboss", "tier": 3, "enemies": ["pinguim:darkside"]},
    {"id": "pinguim:intro_stage", "tier": 1, "enemies": ["pinguim:mettaur", "pinguim:mettaur", "pinguim:mettaur"]},
    {"id": "pinguim:neo_arcadia", "tier": 3, "enemies": ["pinguim:pantheon_hunter", "pinguim:pantheon_hunter", "pinguim:mettaur"]},
    {"id": "pinguim:vile_ambush", "kind": "miniboss", "tier": 3, "enemies": ["pinguim:vile"]},
    {"id": "pinguim:riverside", "tier": 1, "enemies": ["pinguim:rival_striker", "pinguim:rival_striker"]},
    {"id": "pinguim:teikoku_match", "tier": 3, "enemies": ["pinguim:teikoku_defender", "pinguim:rival_striker", "pinguim:rival_striker"]},
    {"id": "pinguim:teikoku_captain", "kind": "miniboss", "tier": 3, "enemies": ["pinguim:kidou"]},
    # encontros mistos (só aparecem em zonas que têm os dois elementos)
    {"id": "pinguim:crossover_race", "tier": 2, "enemies": ["pinguim:motobug", "pinguim:rival_striker"]},
    {"id": "pinguim:dark_realm", "tier": 2, "enemies": ["pinguim:shadow_heartless", "pinguim:small_shade"]},
]

# Classe inicial do mod: liberada ao derrotar o Kidou (elite do tema Inazuma Eleven).
BUILDS = [
    ({"id": "pinguim:striker", "color": "#1565c0",
      "items": ["pinguim:soccer_ball", "pinguim:goalkeeper_gloves", "base:canteen", "base:dagger", "base:rune_stone"],
      "tag_weights": {"pinguim:inazuma": 2.0},
      "unlock": {"stat": "kills:pinguim:kidou", "at_least": 1}},
     ("Artilheiro", "Striker"),
     ("Bola de futebol e luvas de goleiro; o loot puxa itens de Inazuma Eleven. Liberada ao derrotar o Kidou.",
      "Soccer ball and goalkeeper gloves; loot leans to Inazuma Eleven items. Unlocked by defeating Jude Sharp.")),
]

# Tags dos inimigos por tema (subtemas de zona usam "enemy_tags").
_ENEMY_TAGS = {
    "pinguim:sonic": ["motobug", "buzz_bomber", "metal_sonic", "eggman"],
    "pinguim:nier": ["small_shade", "armored_shade", "hook", "shadowlord"],
    "pinguim:kingdom_hearts": ["shadow_heartless", "nobody_dusk", "darkside", "ansem"],
    "pinguim:megaman": ["mettaur", "pantheon_hunter", "vile", "sigma"],
    "pinguim:inazuma": ["rival_striker", "teikoku_defender", "kidou", "zeus_captain"],
}
for _e, _ in ENEMIES:
    for _tag, _ids in _ENEMY_TAGS.items():
        if _e["id"].split(":", 1)[1] in _ids:
            _e.setdefault("tags", []).append(_tag)

# Subtema de zona: Sonic só em zonas de chefe, só inimigos do Sonic e o Eggman fixo
# (a Esmeralda do Caos cai dele).
ZONE_THEMES = [
    ({"id": "pinguim:south_island", "subtheme": True, "color": "#00c853", "chance": 0.3,
      "only_end": ["boss"], "enemy_tags": ["pinguim:sonic"], "boss": "pinguim:eggman",
      "tag_weights": {"pinguim:sonic": 3.0}},
     ("South Island (Sonic)", "South Island (Sonic)")),
]
