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
var _draw_pile_view: PanelContainer     # contadores embaixo do botão de encerrar turno
var _discard_view: PanelContainer
var _pile_tooltip: ItemTooltip
var _draw_tip := {}
var _discard_tip := {}
var _answering := false


func _ready() -> void:
	battle = Battle.new(Game.next_encounter(), Game.backpack, Game.enemy_scale())
	Sound.music("boss" if Game.current_node().get("kind", "") in ["boss", "miniboss"] else "battle")

	_pile_tooltip = ItemTooltip.new()
	add_child(_pile_tooltip)
	BackpackPanel.add_to(self, true)     # mochila só para consulta durante a luta
	popup = QuestionPopup.new()
	add_child(popup)                     # acima da mochila (e move_to_front ao abrir)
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
	_build_side()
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
		battle.combo, Game.max_combo()]
	if not battle.last_elements.is_empty():
		text += "   " + tr("ui.battle.cycle") % " / ".join(battle.last_elements.map(
			func(e): return Elements.display(Elements.GENERATES[e])))
	top_bar.text = text
	_set_pile(_draw_pile_view, battle.draw_pile, tr("ui.battle.draw_pile"), true)
	_set_pile(_discard_view, battle.discard, tr("ui.battle.discard_pile"), false)
	log_label.text = "\n".join(battle.messages.slice(-5))   # 5: o acerto e a conta dele


# ---------------------------------------------------------------- lateral (botão e pilhas)

## Coluna à direita da mão: o botão de encerrar turno (menor que antes, para sobrar
## espaço para as cartas) e, embaixo, quantas cartas há na compra e no descarte.
## Passar o mouse num contador lista as cartas daquela pilha (a compra em ordem
## alfabética, para não revelar a ordem).
func _build_side() -> void:
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side.size_flags_vertical = Control.SIZE_SHRINK_END
	end_turn_button.add_sibling(side)
	end_turn_button.reparent(side)
	end_turn_button.custom_minimum_size = Vector2(150, 40)
	var piles := HBoxContainer.new()
	piles.add_theme_constant_override("separation", 6)
	side.add_child(piles)
	_draw_pile_view = _pile_view(tr("ui.battle.draw_pile"))
	_discard_view = _pile_view(tr("ui.battle.discard_pile"))
	_draw_pile_view.mouse_entered.connect(func(): _show_pile_tip(_draw_tip))
	_draw_pile_view.mouse_exited.connect(func(): _pile_tooltip.hide_tooltip())
	_discard_view.mouse_entered.connect(func(): _show_pile_tip(_discard_tip))
	_discard_view.mouse_exited.connect(func(): _pile_tooltip.hide_tooltip())
	piles.add_child(_draw_pile_view)
	piles.add_child(_discard_view)


func _show_pile_tip(data: Dictionary) -> void:
	if data.is_empty() or popup.visible or result_overlay.visible:
		return
	_pile_tooltip.show_data(data)


func _pile_view(title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(72, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", PixelArt.box(Color(0.16, 0.16, 0.2), Color(0.35, 0.35, 0.4), 2, 6, 4))
	panel.mouse_default_cursor_shape = Control.CURSOR_HELP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	for spec in [[title, 12, Color(0.75, 0.75, 0.8)], ["0", 20, Color.WHITE]]:
		var label := Label.new()
		label.text = spec[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", spec[1])
		label.add_theme_color_override("font_color", spec[2])
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)
	return panel


## Número da pilha e a lista de cartas dela na tooltip flutuante ("3× Fagulha").
func _set_pile(panel: PanelContainer, cards: Array, title: String, is_draw: bool) -> void:
	var count_label: Label = panel.get_child(0).get_child(1)
	count_label.text = str(cards.size())
	var counts := {}
	for card in cards:
		var card_name := Registry.display_name("cards", card.id)
		counts[card_name] = int(counts.get(card_name, 0)) + 1
	var names := counts.keys()
	names.sort()
	var lines: Array = names.map(func(n): return "%d× %s" % [counts[n], n])
	if lines.is_empty():
		lines = [tr("ui.battle.pile_empty")]
	var data := {"title": title, "color": Color(0.85, 0.85, 0.95), "subtitle": str(cards.size()), "lines": lines, "keywords": []}
	if is_draw:
		_draw_tip = data
	else:
		_discard_tip = data


# ---------------------------------------------------------------- ações

func _on_card_dropped(card: Dictionary, target) -> void:
	if _answering or popup.visible or result_overlay.visible:
		return
	if not battle.can_play(card, target):
		Sound.play("error")
		return
	var question := battle.pick_question(card)
	if question.is_empty():
		battle.messages.append(tr("ui.battle.no_question"))
		_refresh()
		return
	_pile_tooltip.hide_tooltip()
	_answering = true
	end_turn_button.disabled = true
	end_turn_button.release_focus()
	Sound.play("question_open")
	popup.open(card, question, battle.question_element)
	var correct: bool = await popup.answered
	_answering = false
	Sound.play("answer_correct" if correct else "answer_wrong")
	var before := _snapshot()
	battle.play(card, target, question, correct)
	_sounds_after(before)
	_refresh()
	_check_end()
	end_turn_button.disabled = result_overlay.visible


func _on_end_turn() -> void:
	if _answering or popup.visible or result_overlay.visible:
		return
	_pile_tooltip.hide_tooltip()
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
	_pile_tooltip.hide_tooltip()
	end_turn_button.disabled = true
	result_overlay.visible = true
