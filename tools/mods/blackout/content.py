"""Mod Blackout: Hot Wheels, Steven Universo, Sekiro, Ben 10 e Zelda (Ocarina of Time / Majora's Mask).

Elemento sugerido para cada tema (os inimigos e itens de cada tema usam esse elemento):
  fogo   -> Hot Wheels          terra -> Steven Universo     metal -> Sekiro
  madeira -> Ben 10             água  -> Zelda
"""

META = {"id": "blackout", "image": "art/icon.png", "name": "Blackout", "version": "1.0.0", "author": "Akira",
        "description": "Hot Wheels, Steven Universo, Sekiro, Ben 10 e Zelda (Ocarina of Time e Majora's Mask)."}

THEMES = [
    ({"id": "blackout:hot_wheels"}, ("Hot Wheels", "Hot Wheels")),
    ({"id": "blackout:steven_universe"}, ("Steven Universo", "Steven Universe")),
    ({"id": "blackout:sekiro"}, ("Sekiro", "Sekiro")),
    ({"id": "blackout:ben10"}, ("Ben 10", "Ben 10")),
    ({"id": "blackout:zelda"}, ("Zelda", "Zelda")),
]

SUBTHEMES = [
    ({"id": "blackout:hw_cars", "theme": "blackout:hot_wheels"}, ("Hot Wheels", "Hot Wheels")),
    ({"id": "blackout:su_gems", "theme": "blackout:steven_universe"}, ("Steven Universo", "Steven Universe")),
    ({"id": "blackout:sekiro_shinobi", "theme": "blackout:sekiro"}, ("Sekiro: Shadows Die Twice", "Sekiro: Shadows Die Twice")),
    ({"id": "blackout:ben10_aliens", "theme": "blackout:ben10"}, ("Ben 10", "Ben 10")),
    ({"id": "blackout:ocarina", "theme": "blackout:zelda"}, ("Ocarina of Time", "Ocarina of Time")),
    ({"id": "blackout:majora", "theme": "blackout:zelda"}, ("Majora's Mask", "Majora's Mask")),
]

# (definição, (nome pt, nome en), (descrição pt, descrição en))
SKILLS = [
    ({"id": "blackout:turbo", "trigger": "calc_damage", "effect": "add_damage", "min_combo": 2, "value": 3, "rarity": "base:uncommon"},
     ("Turbo", "Turbo"), ("+{value} de dano com combo {min_combo} ou mais", "+{value} damage at combo {min_combo} or higher")),
    ({"id": "blackout:healing_tears", "trigger": "answer_wrong", "effect": "heal", "value": 3, "rarity": "base:uncommon"},
     ("Lágrimas de Cura", "Healing Tears"), ("ao errar, cura {value}", "on a wrong answer, heal {value}")),
    ({"id": "blackout:resurrection", "trigger": "answer_wrong", "effect": "keep_combo", "chance": 0.35, "rarity": "base:rare"},
     ("Ressurreição", "Resurrection"), ("ao errar, {chance_pct}% de chance de manter o combo", "on a wrong answer, {chance_pct}% chance to keep the combo")),
    ({"id": "blackout:transformation", "trigger": "turn_start", "effect": "gain_energy", "chance": 0.2, "value": 1, "rarity": "base:rare"},
     ("Transformação", "Transformation"), ("no início do turno, {chance_pct}% de chance de +{value} de energia", "at turn start, {chance_pct}% chance of +{value} energy")),
    ({"id": "blackout:song_of_time", "trigger": "answer_wrong", "effect": "gain_block", "value": 5, "rarity": "base:uncommon"},
     ("Canção do Tempo", "Song of Time"), ("ao errar, ganha {value} de bloqueio", "on a wrong answer, gain {value} block")),
    ({"id": "blackout:fierce_deity", "trigger": "calc_damage", "effect": "mult_damage", "value": 0.15, "rarity": "base:epic"},
     ("Divindade Feroz", "Fierce Deity"), ("+{value_pct}% de dano em todas as cartas", "+{value_pct}% damage on all cards")),
]

CARDS = [
    # Hot Wheels (fogo)
    ({"id": "blackout:nitro_boost", "rarity": "base:uncommon", "element": "fire", "cost": 1, "target": "enemy", "hit": {"damage": 8, "burn": 2}, "miss": {"damage": 1}}, ("Nitro", "Nitro Boost")),
    ({"id": "blackout:loop_de_loop", "rarity": "base:uncommon", "element": "fire", "cost": 2, "target": "enemy", "hit": {"damage": 14, "block": 4}, "miss": {"block": 3}}, ("Looping", "Loop de Loop")),
    # Steven Universo (terra)
    ({"id": "blackout:bubble_shield", "rarity": "base:uncommon", "element": "earth", "cost": 1, "target": "self", "hit": {"block": 10, "fortified": 1}, "miss": {"block": 3}}, ("Bolha Protetora", "Bubble Shield")),
    ({"id": "blackout:gem_fusion", "rarity": "base:uncommon", "element": "earth", "cost": 2, "target": "enemy", "hit": {"damage": 16}, "miss": {"damage": 4}}, ("Fusão", "Gem Fusion")),
    # Sekiro (metal)
    ({"id": "blackout:deflect", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 4, "block": 6}, "miss": {"block": 2}}, ("Desviar", "Deflect")),
    ({"id": "blackout:mikiri", "rarity": "base:uncommon", "element": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 10, "bleed": 2}, "miss": {"damage": 0}}, ("Contra-ataque Mikiri", "Mikiri Counter")),
    ({"id": "blackout:ichimonji", "rarity": "base:rare", "element": "metal", "cost": 2, "target": "enemy", "hit": {"damage": 17, "bleed": 3}, "miss": {"damage": 2}}, ("Ichimonji", "Ichimonji")),
    # Ben 10 (madeira)
    ({"id": "blackout:omnitrix_slam", "element": "wood", "cost": 1, "target": "enemy", "hit": {"damage": 7, "block": 2}, "miss": {"damage": 2}}, ("Golpe do Omnitrix", "Omnitrix Slam")),
    ({"id": "blackout:wildvine_grasp", "rarity": "base:uncommon", "element": "wood", "cost": 2, "target": "enemy", "hit": {"damage": 12, "heal": 3, "entangled": 2}, "miss": {"damage": 3}}, ("Agarrão do Cipó Selvagem", "Wildvine Grasp")),
    # Zelda (água)
    # multielemental: os fogos de artifício da prótese do Lobo (Fogo + Metal)
    ({"id": "blackout:shinobi_firecracker", "rarity": "base:uncommon", "element": "fire", "element2": "metal", "cost": 1, "target": "enemy", "hit": {"damage": 3, "damage2": 3, "vulnerable": 1}, "miss": {"damage": 1, "damage2": 1}}, ("Fogos de Artifício Shinobi", "Shinobi Firecracker")),
    ({"id": "blackout:spin_attack", "element": "water", "cost": 1, "target": "enemy", "hit": {"damage": 4, "hits": 2}, "miss": {"damage": 1, "hits": 2}}, ("Ataque Giratório", "Spin Attack")),
    ({"id": "blackout:song_of_storms", "rarity": "base:uncommon", "element": "water", "cost": 2, "target": "enemy", "hit": {"damage": 12, "current": 3}, "miss": {"damage": 3}}, ("Canção das Tempestades", "Song of Storms")),
    ({"id": "blackout:fairy_bottle", "element": "water", "cost": 1, "target": "self", "hit": {"heal": 6, "block": 2}, "miss": {"heal": 2}}, ("Fada na Garrafa", "Bottled Fairy")),
]

AFFIXES = [
    ({"id": "blackout:of_the_track", "slot": "suffix", "rarity": "base:uncommon", "cards": ["blackout:nitro_boost"]}, ("da Pista Laranja", "of the Orange Track")),
    ({"id": "blackout:crystal_gem", "slot": "prefix", "rarity": "base:rare", "stats": {"armor": 1, "max_hp": 6}}, ("Cristalino", "Crystal")),
    ({"id": "blackout:shinobi", "slot": "prefix", "rarity": "base:rare", "skills": [{"skill": "blackout:resurrection", "chance": 0.25}]}, ("Shinobi", "Shinobi")),
    ({"id": "blackout:alien", "slot": "prefix", "rarity": "base:uncommon", "stats": {"max_hp": 10}}, ("Alienígena", "Alien")),
    ({"id": "blackout:of_hyrule", "slot": "suffix", "rarity": "base:uncommon", "cards": ["blackout:fairy_bottle"]}, ("de Hyrule", "of Hyrule")),
]

ITEMS = [
    # Hot Wheels
    ({"id": "blackout:twin_mill", "image": "art/items/twin_mill.png", "weight": 8, "tags": ["weapon", "blackout:hot_wheels"], "shape": [[0, 0], [1, 0]], "color": "#ff6d00",
      "cards": ["blackout:nitro_boost", "blackout:nitro_boost"], "skills": ["blackout:turbo"]}, ("Twin Mill", "Twin Mill")),
    ({"id": "blackout:orange_track", "image": "art/items/orange_track.png", "tags": ["tool", "blackout:hot_wheels"], "weight": 8, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#ff9100",
      "cards": ["blackout:loop_de_loop", "blackout:nitro_boost"]}, ("Pista Laranja", "Orange Track")),
    # Steven Universo
    ({"id": "blackout:rose_shield", "image": "art/items/rose_shield.png", "tags": ["armor", "shield", "blackout:steven_universe"], "weight": 7, "shape": [[0, 0], [1, 0], [0, 1], [1, 1]], "color": "#f48fb1",
      "cards": ["blackout:bubble_shield"], "stats": {"armor": 1}, "skills": ["blackout:healing_tears"]}, ("Escudo da Rose", "Rose's Shield")),
    ({"id": "blackout:amethyst_whip", "image": "art/items/amethyst_whip.png", "weight": 8, "tags": ["weapon", "blackout:steven_universe"], "shape": [[0, 0], [0, 1], [0, 2]], "color": "#9c27b0",
      "cards": ["blackout:gem_fusion", "base:pebble"]}, ("Chicote da Ametista", "Amethyst's Whip")),
    ({"id": "blackout:pink_diamond", "image": "art/items/pink_diamond.png", "kind": "gem", "rarity": "base:epic", "weight": 2, "shape": [[0, 0]], "color": "#ff80ab",
      "skills": ["blackout:healing_tears", {"skill": "base:sturdy", "value": 6}]}, ("Diamante Rosa", "Pink Diamond")),
    # Sekiro
    ({"id": "blackout:kusabimaru", "image": "art/items/kusabimaru.png", "weight": 7, "tags": ["weapon", "sword", "blackout:sekiro"], "sockets": 1, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#cfd8dc",
      "cards": ["blackout:ichimonji", "blackout:deflect"], "skills": [{"skill": "base:sharp", "value": 2}]}, ("Kusabimaru", "Kusabimaru")),
    ({"id": "blackout:shinobi_prosthetic", "image": "art/items/shinobi_prosthetic.png", "tags": ["tool", "blackout:sekiro"], "weight": 6, "shape": [[0, 0], [0, 1]], "color": "#6d4c41",
      "cards": ["blackout:mikiri", "blackout:shinobi_firecracker"], "skills": ["blackout:resurrection"]}, ("Prótese Shinobi", "Shinobi Prosthetic")),
    ({"id": "blackout:healing_gourd", "image": "art/items/healing_gourd.png", "tags": ["vessel", "blackout:sekiro"], "weight": 8, "shape": [[0, 0]], "color": "#8bc34a",
      "skills": [{"skill": "base:vigor", "value": 6}]}, ("Cabaça Curativa", "Healing Gourd")),
    # relíquia (Zelda): +1 de combo máximo e mais magia no loot, mas -6 de vida máxima
    ({"id": "blackout:triforce_shard", "image": "art/items/triforce_shard.png", "kind": "relic", "rarity": "base:rare", "drop": False, "shape": [[0, 0]], "color": "#ffd54f",
      "stats": {"max_combo": 1, "max_hp": -6}, "tag_weights": {"magic": 2.0, "blackout:zelda": 1.5}}, ("Fragmento da Triforce", "Triforce Shard")),
    # Ben 10
    # exótico: único, fixo, fora do sorteio; sempre cai ao vencer o Vilgax
    ({"id": "blackout:omnitrix", "image": "art/items/omnitrix.png", "tags": ["trinket", "blackout:ben10"], "rarity": "base:exotic", "drops_from": ["blackout:vilgax"], "shape": [[0, 0]],
      "color": "#00e676", "cards": ["blackout:omnitrix_slam", "blackout:omnitrix_slam", "blackout:wildvine_grasp"],
      "skills": ["blackout:transformation"]}, ("Omnitrix", "Omnitrix")),
    ({"id": "blackout:plumber_badge", "image": "art/items/plumber_badge.png", "tags": ["trinket", "blackout:ben10"], "weight": 9, "shape": [[0, 0], [1, 0]], "color": "#43a047",
      "cards": ["blackout:wildvine_grasp", "blackout:omnitrix_slam"]}, ("Distintivo de Encanador", "Plumber Badge")),
    # Zelda
    ({"id": "blackout:master_sword", "image": "art/items/master_sword.png", "weight": 6, "tags": ["weapon", "sword", "blackout:zelda"], "sockets": 1, "shape": [[0, 0], [0, 1], [0, 2]], "color": "#90caf9",
      "cards": ["blackout:spin_attack", "blackout:spin_attack"], "skills": [{"skill": "base:sharp", "value": 3}]}, ("Espada Mestra", "Master Sword")),
    ({"id": "blackout:ocarina_of_time", "image": "art/items/ocarina_of_time.png", "tags": ["magic", "trinket", "blackout:zelda"], "weight": 6, "shape": [[0, 0]], "color": "#1565c0",
      "cards": ["blackout:song_of_storms"], "skills": ["blackout:song_of_time"]}, ("Ocarina do Tempo", "Ocarina of Time")),
    ({"id": "blackout:majoras_mask", "image": "art/items/majoras_mask.png", "tags": ["magic", "trinket", "blackout:zelda"], "weight": 3, "shape": [[0, 0], [1, 0]], "color": "#7b1fa2",
      "cards": ["blackout:fairy_bottle"], "skills": ["blackout:fierce_deity"]}, ("Máscara de Majora", "Majora's Mask")),
]

ENEMIES = [
    # Hot Wheels (fogo)
    ({"id": "blackout:rival_racer", "element": "fire", "hp": 24, "moves": [
        {"id": "ram", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "drift", "attack": 3, "block": 4, "weight": 1}]},
     ("Piloto Rival", "Rival Racer")),
    ({"id": "blackout:monster_truck", "element": "fire", "hp": 42, "moves": [
        {"id": "crush", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "rev", "block": 7, "weight": 1}]},
     ("Monster Truck", "Monster Truck")),
    ({"id": "blackout:sharkruiser", "role": "elite", "element": "fire", "hp": 70, "opener": "jaws", "moves": [
        {"id": "bite", "attack": 11, "weight": 2}, {"id": "jaws", "attack": 5, "block": 8, "weight": 1}, {"id": "full_throttle", "attack": 16, "weight": 1}]},
     ("Sharkruiser", "Sharkruiser")),
    ({"id": "blackout:city_t_rex", "role": "boss", "element": "fire", "hp": 105, "opener": "roar", "moves": [
        {"id": "chomp", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "tail_whip", "attack": 19, "weight": 1}, {"id": "roar", "block": 12, "heal": 6, "weight": 1}]},
     ("T-Rex da Cidade", "City T-Rex")),
    # Steven Universo (terra)
    ({"id": "blackout:corrupted_gem", "element": "earth", "hp": 28, "moves": [
        {"id": "lunge", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "shell", "attack": 2, "block": 6, "weight": 1}]},
     ("Gem Corrompida", "Corrupted Gem")),
    ({"id": "blackout:centipeetle", "element": "earth", "hp": 36, "moves": [
        {"id": "acid_spit", "poison": 2, "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "curl", "block": 8, "weight": 1}]},
     ("Centopeia", "Centipeetle")),
    ({"id": "blackout:jasper", "role": "elite", "element": "earth", "hp": 74, "opener": "helmet", "moves": [
        {"id": "spin_dash", "attack": 12, "weight": 2}, {"id": "helmet", "block": 12, "weight": 1}, {"id": "headbutt", "attack": 15, "weight": 1}]},
     ("Jasper", "Jasper")),
    ({"id": "blackout:white_diamond", "role": "boss", "element": "earth", "hp": 112, "opener": "command", "moves": [
        {"id": "light_beam", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "shatter", "attack": 20, "weight": 1}, {"id": "command", "block": 14, "weight": 1}]},
     ("Diamante Branco", "White Diamond")),
    # Sekiro (metal)
    ({"id": "blackout:ashina_soldier", "element": "metal", "hp": 26, "moves": [
        {"id": "slash", "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "guard", "block": 6, "weight": 1}]},
     ("Soldado de Ashina", "Ashina Soldier")),
    ({"id": "blackout:shinobi_hunter", "element": "metal", "hp": 36, "moves": [
        {"id": "spear_thrust", "attack": 9, "weight": 2, "max_repeat": 2}, {"id": "sweep", "attack": 5, "block": 5, "weight": 1}]},
     ("Caçador de Shinobi", "Shinobi Hunter")),
    ({"id": "blackout:genichiro", "role": "elite", "element": "metal", "hp": 74, "opener": "stance", "moves": [
        {"id": "lightning", "bleed": 2, "attack": 15, "weight": 1}, {"id": "flurry", "attack": 11, "weight": 2}, {"id": "stance", "block": 10, "weight": 1}]},
     ("Genichiro Ashina", "Genichiro Ashina")),
    ({"id": "blackout:isshin", "role": "boss", "element": "metal", "hp": 115, "opener": "ashina_cross", "moves": [
        {"id": "ashina_cross", "bleed": 3, "attack": 21, "weight": 1}, {"id": "cut", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "posture", "block": 14, "heal": 5, "weight": 1}]},
     ("Isshin, o Santo da Espada", "Isshin, the Sword Saint")),
    # Ben 10 (madeira)
    ({"id": "blackout:forever_knight", "element": "wood", "hp": 30, "moves": [
        {"id": "lance", "attack": 7, "weight": 2, "max_repeat": 2}, {"id": "armor_up", "block": 7, "weight": 1}]},
     ("Cavaleiro Eterno", "Forever Knight")),
    ({"id": "blackout:mutant_frog", "element": "wood", "hp": 24, "moves": [
        {"id": "tongue", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "leap", "attack": 3, "block": 4, "heal": 2, "weight": 1}]},
     ("Sapo Mutante", "Mutant Frog")),
    ({"id": "blackout:kevin_11", "role": "elite", "element": "wood", "hp": 72, "opener": "absorb", "moves": [
        {"id": "absorb", "block": 12, "heal": 5, "weight": 1}, {"id": "energy_blast", "attack": 12, "weight": 2}, {"id": "overload", "attack": 16, "weight": 1}]},
     ("Kevin 11", "Kevin 11")),
    ({"id": "blackout:vilgax", "role": "boss", "element": "wood", "hp": 110, "opener": "conquer", "moves": [
        {"id": "tentacle", "entangled": 1, "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "ship_cannon", "attack": 20, "weight": 1}, {"id": "conquer", "block": 12, "heal": 8, "weight": 1}]},
     ("Vilgax", "Vilgax")),
    # variantes de rank (aparecem do meio da run em diante)
    ({"id": "blackout:ashina_soldier_vet", "variant_of": "blackout:ashina_soldier", "rank": "base:veteran", "tags": ["blackout:sekiro"],
      "extra_moves": [{"id": "thrust", "attack": 7, "bleed": 2, "weight": 1}]}, ("Soldado de Ashina Veterano", "Veteran Ashina Soldier")),
    ({"id": "blackout:forever_knight_vet", "variant_of": "blackout:forever_knight", "rank": "base:veteran", "tags": ["blackout:ben10"],
      "extra_moves": [{"id": "laser_lance", "attack": 5, "hits": 2, "weight": 1}]}, ("Cavaleiro Eterno Veterano", "Veteran Forever Knight")),
    # Zelda (água)
    ({"id": "blackout:octorok", "element": "water", "hp": 22, "moves": [
        {"id": "rock_spit", "attack": 6, "weight": 2, "max_repeat": 2}, {"id": "submerge", "block": 5, "weight": 1}]},
     ("Octorok", "Octorok")),
    ({"id": "blackout:skulltula", "element": "water", "hp": 32, "moves": [
        {"id": "drop", "attack": 8, "weight": 2, "max_repeat": 2}, {"id": "web", "attack": 3, "block": 6, "weight": 1}]},
     ("Skulltula", "Skulltula")),
    ({"id": "blackout:dark_link", "role": "elite", "element": "water", "hp": 72, "opener": "mirror", "moves": [
        {"id": "mirror", "block": 12, "weight": 1}, {"id": "shadow_slash", "attack": 12, "weight": 2}, {"id": "jump_attack", "attack": 16, "weight": 1}]},
     ("Link Sombrio", "Dark Link")),
    ({"id": "blackout:ganondorf", "role": "boss", "element": "water", "hp": 110, "opener": "dark_orb", "moves": [
        {"id": "dark_orb", "weak": 1, "attack": 8, "block": 10, "weight": 1}, {"id": "punch", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "triforce_of_power", "attack": 21, "weight": 1}]},
     ("Ganondorf", "Ganondorf")),
    ({"id": "blackout:majoras_wrath", "role": "boss", "element": "water", "hp": 105, "opener": "dance", "moves": [
        {"id": "whip", "attack": 12, "weight": 2, "max_repeat": 2}, {"id": "falling_moon", "attack": 22, "weight": 1}, {"id": "dance", "block": 10, "heal": 8, "weight": 1}]},
     ("Fúria de Majora", "Majora's Wrath")),
]

ENCOUNTERS = [
    {"id": "blackout:street_race", "tier": 1, "enemies": ["blackout:rival_racer", "blackout:rival_racer"]},
    {"id": "blackout:monster_jam", "tier": 3, "enemies": ["blackout:monster_truck", "blackout:rival_racer", "blackout:rival_racer"]},
    {"id": "blackout:shark_attack", "kind": "miniboss", "tier": 3, "enemies": ["blackout:sharkruiser"]},
    {"id": "blackout:beach_city", "tier": 1, "enemies": ["blackout:corrupted_gem", "blackout:corrupted_gem"]},
    {"id": "blackout:kindergarten", "tier": 3, "enemies": ["blackout:centipeetle", "blackout:corrupted_gem", "blackout:centipeetle"]},
    {"id": "blackout:quartz_soldier", "kind": "miniboss", "tier": 3, "enemies": ["blackout:jasper"]},
    {"id": "blackout:ashina_outskirts", "tier": 1, "enemies": ["blackout:ashina_soldier", "blackout:ashina_soldier"]},
    {"id": "blackout:castle_gate", "tier": 3, "enemies": ["blackout:shinobi_hunter", "blackout:ashina_soldier", "blackout:ashina_soldier"]},
    {"id": "blackout:castle_top", "kind": "miniboss", "tier": 3, "enemies": ["blackout:genichiro"]},
    {"id": "blackout:bellwood", "tier": 1, "enemies": ["blackout:mutant_frog", "blackout:mutant_frog"]},
    {"id": "blackout:knight_castle", "tier": 3, "enemies": ["blackout:forever_knight", "blackout:forever_knight", "blackout:mutant_frog"]},
    {"id": "blackout:osmosian", "kind": "miniboss", "tier": 3, "enemies": ["blackout:kevin_11"]},
    {"id": "blackout:lake_hylia", "tier": 1, "enemies": ["blackout:octorok", "blackout:octorok"]},
    {"id": "blackout:spider_house", "tier": 2, "enemies": ["blackout:skulltula", "blackout:skulltula", "blackout:octorok"]},
    {"id": "blackout:water_temple", "kind": "miniboss", "tier": 3, "enemies": ["blackout:dark_link"]},
    # encontros mistos (só aparecem em zonas que têm os dois elementos)
    {"id": "blackout:crossover_rally", "tier": 2, "enemies": ["blackout:rival_racer", "blackout:forever_knight"]},
    {"id": "blackout:time_rift", "tier": 3, "enemies": ["blackout:ashina_soldier", "blackout:skulltula", "blackout:ashina_soldier"]},
]

# Classe inicial do mod: liberada ao derrotar o Vilgax (contador "kills:<inimigo>" do perfil).
BUILDS = [
    ({"id": "blackout:plumber", "color": "#43a047",
      "items": ["blackout:plumber_badge", "blackout:healing_gourd", "base:branch", "base:canteen", "base:dagger"],
      "tag_weights": {"magic": 1.5},
      "unlock": {"stat": "kills:blackout:vilgax", "at_least": 1}},
     ("Encanador", "Plumber"),
     ("Agente dos Encanadores, com o distintivo e a cabaça. Liberada ao derrotar o Vilgax.",
      "A Plumbers agent, with the badge and the gourd. Unlocked by defeating Vilgax.")),
]

# Tags dos inimigos por tema (subtemas de zona usam "enemy_tags").
_ENEMY_TAGS = {
    "blackout:hot_wheels": ["rival_racer", "monster_truck", "sharkruiser", "city_t_rex"],
    "blackout:steven_universe": ["corrupted_gem", "centipeetle", "jasper", "white_diamond"],
    "blackout:sekiro": ["ashina_soldier", "shinobi_hunter", "genichiro", "isshin"],
    "blackout:ben10": ["forever_knight", "mutant_frog", "kevin_11", "vilgax"],
    "blackout:zelda": ["octorok", "skulltula", "dark_link", "ganondorf", "majoras_wrath"],
}
for _e, _ in ENEMIES:
    for _tag, _ids in _ENEMY_TAGS.items():
        if _e["id"].split(":", 1)[1] in _ids:
            _e.setdefault("tags", []).append(_tag)

# Subtema de zona: Ben 10 só em zonas de chefe, só inimigos do Ben 10 e o Vilgax fixo
# (o Omnitrix cai dele). Os elementos da zona viram os desses inimigos (Madeira).
ZONE_THEMES = [
    ({"id": "blackout:ashina_castle", "subtheme": True, "image": "art/zones/ashina_castle.png", "color": "#b0bec5",
      "chance": 0.3, "only_end": ["boss"], "enemy_tags": ["blackout:sekiro"], "boss": "blackout:isshin",
      "tag_weights": {"blackout:sekiro": 3.0}},
     ("Castelo de Ashina (Sekiro)", "Ashina Castle (Sekiro)")),
    ({"id": "blackout:ben10_zone", "subtheme": True, "image": "art/zones/ben10_zone.png", "color": "#00e676", "chance": 0.35, "only_end": ["boss"],
      "enemy_tags": ["blackout:ben10"], "boss": "blackout:vilgax", "tag_weights": {"blackout:ben10": 3.0}},
     ("Bellwood (Ben 10)", "Bellwood (Ben 10)")),
]
