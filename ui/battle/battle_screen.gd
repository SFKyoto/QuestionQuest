extends Control
## Tela de batalha. A lógica toda está em Battle; aqui só montamos as views,
## recebemos os drops e mostramos o resultado.

@onready var top_bar: Label = %TopBar
@onready var player_slot: Container = %PlayerSlot
@onready var enemies_box: HBoxContainer = %Enemies
@onready var log_label: Label = %Log
@onready var hand_box: HBoxContainer = %Hand
@onready var end_turn_button: Button = %EndTurnButton
@onready var result_overlay: Control = %ResultOverlay
@onready var result_label: Label = %ResultLabel
@onready var result_button: Button = %ResultButton

var battle: Battle
var popup: QuestionPopup
var _targets: Array = []        # TargetView do jogador + inimigos


func _ready() -> void:
	battle = Battle.new(Game.next_encounter(), Game.backpack, Game.enemy_scale())
	Sound.music("boss" if Game.current_node().get("kind", "") in ["boss", "miniboss"] else "battle")

	popup = QuestionPopup.new()
	add_child(popup)                     # último filho = desenhado por cima
	BackpackPanel.add_to(self, true)     # mochila só para consulta durante a luta
	PauseMenu.add_to(self, false)        # na luta, sair não grava (a luta recomeça)

	var player_view := TargetView.new().setup(battle, null)
	player_slot.add_child(player_view)
	_targets.append(player_view)
	for e in battle.enemies:
		var view := TargetView.new().setup(battle, e)
		enemies_box.add_child(view)
		_targets.append(view)
	for view in _targets:
		view.card_dropped.connect(_on_card_dropped)

	end_turn_button.pressed.connect(_on_end_turn)
	result_overlay.visible = false
	_refresh()


func _refresh() -> void:
	for view in _targets:
		view.refresh()

	for child in hand_box.get_children():
		hand_box.remove_child(child)
		child.queue_free()
	for card in battle.hand:
		hand_box.add_child(CardView.new().setup(card, battle.energy >= card.cost, battle, _targets))

	var text := tr("ui.battle.top") % [battle.turn, battle.energy, Game.max_energy(),
		battle.combo, Game.max_combo(), battle.draw_pile.size(), battle.discard.size()]
	if not battle.last_elements.is_empty():
		text += "   " + tr("ui.battle.cycle") % " / ".join(battle.last_elements.map(
			func(e): return Elements.display(Elements.GENERATES[e])))
	top_bar.text = text
	log_label.text = "\n".join(battle.messages.slice(-5))   # 5: o acerto e a conta dele


# ---------------------------------------------------------------- ações

func _on_card_dropped(card: Dictionary, target) -> void:
	if not battle.can_play(card, target):
		Sound.play("error")
		return
	var question := battle.pick_question(card)
	if question.is_empty():
		battle.messages.append(tr("ui.battle.no_question"))
		_refresh()
		return
	Sound.play("question_open")
	popup.open(card, question, battle.question_element)
	var correct: bool = await popup.answered
	Sound.play("answer_correct" if correct else "answer_wrong")
	var before := _snapshot()
	battle.play(card, target, question, correct)
	_sounds_after(before)
	_refresh()
	_check_end()


func _on_end_turn() -> void:
	var before := _snapshot()
	battle.end_turn()
	_sounds_after(before)
	_refresh()
	_check_end()


## Estado antes de uma ação, para os sons do que mudou (o modelo da luta não toca som).
func _snapshot() -> Dictionary:
	return {"hp": Game.player_hp, "block": battle.block,
		"enemies": battle.enemies.map(func(e): return e.hp)}


func _sounds_after(before: Dictionary) -> void:
	var hit := false
	var killed := false
	for i in battle.enemies.size():
		var e: Enemy = battle.enemies[i]
		if e.hp < before.enemies[i]:
			hit = true
			if e.is_dead() and before.enemies[i] > 0:
				killed = true
	if killed:
		Sound.play("enemy_defeated")
	elif hit:
		Sound.play("hit_enemy")
	if Game.player_hp < before.hp:
		Sound.play("player_hurt")
	elif battle.block < before.block:
		Sound.play("block_absorb")               # o golpe parou no bloqueio
	elif battle.block > before.block:
		Sound.play("block_gain")


func _check_end() -> void:
	match battle.state():
		"won":
			var result := Game.finish_fight()
			if result.next == "victory":
				_show_result(tr("ui.battle.won_run"), "ui.battle.to_start", "res://ui/main_menu/main_menu.tscn")
				return
			_show_result(tr("ui.battle.won") % [result.healed, result.gold],
				"ui.battle.to_reward", "res://ui/reward/reward_screen.tscn")
		"lost":
			Game.lose_run()
			_show_result(tr("ui.battle.lost") % [Game.zone_number(), Game.ZONES_PER_RUN,
				Game.floor_number(), Game.ZONE_FLOORS],
				"ui.battle.to_start", "res://ui/main_menu/main_menu.tscn")


func _show_result(text: String, button_key: String, next_scene: String) -> void:
	match battle.state():
		"won":
			if Game.next_after_node() == "victory":
				Sound.play("run_won")
				Sound.music("victory")
			else:
				Sound.play("battle_won")
		"lost":
			Sound.play("battle_lost")
			Sound.stop_music()
	result_label.text = text
	result_button.text = tr(button_key)
	result_button.pressed.connect(func(): get_tree().change_scene_to_file(next_scene))
	end_turn_button.disabled = true
	result_overlay.visible = true
