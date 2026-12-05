class_name Enemy
extends RefCounted
## Um inimigo na luta. A intenção do próximo turno é sorteada com peso,
## sem repetir o mesmo move além do "max_repeat" dele (padrão 1).
## hp_mult e damage_mult vêm do nível da zona e do tipo de nó (ver Encounters.scale).

var def: Dictionary
var hp: int
var max_hp: int
var block := 0
var intent: Dictionary = {}    # move que ele vai executar no fim do turno do jogador
var status := {}               # Veneno, Fraco, Vulnerável, Força (ver Status)
var rank := "fight"            # tipo do nó: "fight", "elite", "miniboss" ou "boss" (tela)
var rank_def: Dictionary = {}  # rank do inimigo (ranks.json): Comum, Veterano, Ancestral

var _hp_mult := 1.0
var _damage_mult := 1.0
var _last_move := ""
var _streak := 0               # quantas vezes seguidas o último move saiu
var _turns := 0


func _init(definition: Dictionary, hp_mult := 1.0, damage_mult := 1.0, node_kind := "fight") -> void:
	def = definition
	rank_def = Registry.rank_of(definition)
	_hp_mult = hp_mult * float(rank_def.get("hp_mult", 1.0))
	_damage_mult = damage_mult * float(rank_def.get("damage_mult", 1.0))
	rank = node_kind
	max_hp = maxi(1, roundi(float(definition.hp) * _hp_mult))
	hp = max_hp


func element() -> String:
	return def.element


func display_name() -> String:
	return Registry.display_name("enemies", def.id)


func is_dead() -> bool:
	return hp <= 0


## Valor de um move já com a força do inimigo: "attack", "block" ou "heal".
## Use sempre isto em vez de move.attack, para a tela e a luta mostrarem o mesmo número.
func move_value(move: Dictionary, key: String) -> int:
	var mult := _hp_mult if key == "heal" else _damage_mult
	return roundi(float(move.get(key, 0)) * mult)


func choose_intent() -> void:
	var moves: Array = def.moves
	var move := {}
	if _turns == 0 and def.has("opener"):
		for m in moves:
			if m.id == def.opener:
				move = m
	if move.is_empty():
		var allowed := moves.filter(func(m):
			return not (m.id == _last_move and _streak >= int(m.get("max_repeat", 1))))
		if allowed.is_empty():
			allowed = moves
		move = Rng.weighted_pick(allowed, func(m): return float(m.get("weight", 1)))
	_streak = _streak + 1 if move.id == _last_move else 1
	_last_move = move.id
	_turns += 1
	intent = move


## Aplica dano passando primeiro pelo bloqueio (pierce = ignora o bloqueio).
## Devolve o dano que chegou na vida.
func take_damage(amount: int, pierce := false) -> int:
	var absorbed := 0 if pierce else mini(block, amount)
	block -= absorbed
	hp -= amount - absorbed
	return amount - absorbed
