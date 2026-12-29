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
var _hud_bar: PanelContainer
var _turn_label: Label
var _energy_orb: _EnergyOrb
var _combo_label: Label
var _cycle_pill: PanelContainer
var _cycle_label: RichTextLabel
var _pact_badge: PanelContainer
var _pact_label: Label


func _ready() -> void:
	battle = Battle.new(Game.next_encounter(), Game.backpack, Game.enemy_scale())
	var is_boss_music: bool = Game.current_node().get("kind", "") in ["boss", "miniboss"] or Game.next_encounter().get("robbery", false)
	Sound.music("boss" if is_boss_music else "battle")

	var backdrop := _ArenaBackdrop.new()
	backdrop.setup(Game.current_zone())
	add_child(backdrop)
	move_child(backdrop, 0)

	_pile_tooltip = ItemTooltip.new()
	add_child(_pile_tooltip)
	BackpackPanel.add_to(self, true)     # mochila só para consulta durante a luta
	popup = QuestionPopup.new()
	add_child(popup)                     # acima da mochila (e move_to_front ao abrir)
	PauseMenu.add_to(self, false)        # na luta, sair não grava (a luta recomeça)

	_build_top_hud()
	_style_log_panel()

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
	hand_box.resized.connect(_layout_hand)
	_build_side()
	result_overlay.visible = false
	_refresh()


func _refresh() -> void:
	for view in _targets:
		view.refresh()

	_pile_tooltip.hide_tooltip()
	for child in hand_box.get_children():
		hand_box.remove_child(child)
		child.queue_free()
	for card in battle.hand:
		var cv := CardView.new().setup(card, battle.energy >= card.cost, battle, _targets)
		cv.hovered.connect(_on_card_hovered)
		cv.unhovered.connect(_on_card_unhovered)
		hand_box.add_child(cv)
	_layout_hand()
	_layout_hand.call_deferred()

	var text := tr("ui.battle.top") % [battle.turn, battle.energy, Game.max_energy(),
		battle.combo, Game.max_combo()]
	if not battle.last_elements.is_empty():
		text += "   " + tr("ui.battle.cycle") % " / ".join(battle.last_elements.map(
			func(e): return Elements.display(Elements.GENERATES[e])))
	top_bar.text = text
	_update_top_hud()
	_set_pile(_draw_pile_view, battle.draw_pile, tr("ui.battle.draw_pile"), true)
	_set_pile(_discard_view, battle.discard, tr("ui.battle.discard_pile"), false)
	log_label.text = "\n".join(battle.messages.slice(-5))   # 5: o acerto e a conta dele


## Barra de HUD superior estilizada (turno, orbe de energia, combo e pílula do ciclo).
## Deixa folga à direita para os botões Menu e Mochila (B).
func _build_top_hud() -> void:
	top_bar.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top_bar.add_sibling(row)

	_hud_bar = PanelContainer.new()
	_hud_bar.add_theme_stylebox_override("panel", PixelArt.box(Color(0.08, 0.08, 0.12, 0.90), Color(0.32, 0.32, 0.42), 2, 8, 6))
	row.add_child(_hud_bar)

	var items := HBoxContainer.new()
	items.add_theme_constant_override("separation", 16)
	items.alignment = BoxContainer.ALIGNMENT_CENTER
	_hud_bar.add_child(items)

	_energy_orb = _EnergyOrb.new()
	items.add_child(_energy_orb)

	_turn_label = Label.new()
	_turn_label.add_theme_font_size_override("font_size", 16)
	_turn_label.add_theme_color_override("font_color", Color.WHITE)
	items.add_child(_turn_label)

	_combo_label = Label.new()
	_combo_label.add_theme_font_size_override("font_size", 16)
	items.add_child(_combo_label)

	_cycle_pill = PanelContainer.new()
	_cycle_pill.add_theme_stylebox_override("panel", PixelArt.box(Color(0.14, 0.12, 0.06, 0.95), Color("ffd24a"), 1, 6, 4))
	_cycle_label = RichTextLabel.new()
	_cycle_label.bbcode_enabled = true
	_cycle_label.fit_content = true
	_cycle_label.scroll_active = false
	_cycle_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_cycle_label.add_theme_font_size_override("normal_font_size", 14)
	_cycle_pill.add_child(_cycle_label)
	items.add_child(_cycle_pill)

	_pact_badge = PanelContainer.new()
	_pact_badge.add_theme_stylebox_override("panel", PixelArt.box(Color(0.24, 0.08, 0.09, 0.95), Color("e05a5a"), 1, 6, 4))
	_pact_label = Label.new()
	_pact_label.add_theme_font_size_override("font_size", 14)
	_pact_label.add_theme_color_override("font_color", Color("ff9a8a"))
	_pact_badge.add_child(_pact_label)
	items.add_child(_pact_badge)

	# Espaçador à direita para não encostar nos botões Menu / Mochila (B)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(305, 0)
	row.add_child(spacer)


func _update_top_hud() -> void:
	if _energy_orb == null:
		return
	_energy_orb.set_values(battle.energy, Game.max_energy())
	_turn_label.text = tr("ui.battle.top").get_slice("·", 0).strip_edges() % battle.turn
	_combo_label.text = "Combo %d/%d" % [battle.combo, Game.max_combo()]
	_combo_label.add_theme_color_override("font_color", Color("ffd24a") if battle.combo > 0 else Color(0.75, 0.75, 0.82))
	_cycle_pill.visible = not battle.last_elements.is_empty()
	if _cycle_pill.visible:
		var next_tags: Array = battle.last_elements.map(func(e): return MapView.element_tag(Elements.GENERATES[e]))
		_cycle_label.text = tr("ui.battle.cycle") % " / ".join(next_tags)
	var heat := Game.heat()
	_pact_badge.visible = heat > 0
	if _pact_badge.visible:
		_pact_label.text = "☠ %d" % heat


## Envolve o log de combate num painel translúcido escuro para leitura limpa sobre a arena.
func _style_log_panel() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", PixelArt.box(Color(0.06, 0.06, 0.09, 0.72), Color(0.26, 0.26, 0.34, 0.7), 1, 6, 8))
	log_label.add_sibling(frame)
	log_label.reparent(frame)
	log_label.custom_minimum_size = Vector2(10, 56)


## Leque e sobreposição dinâmica das cartas na mão (com 6+ cartas, encolhe o espaço
## entre elas para o botão de encerrar turno continuar dentro da tela).
func _layout_hand() -> void:
	var cards := hand_box.get_children()
	var n := cards.size()
	if n > 1:
		var avail: float = hand_box.size.x if hand_box.size.x > 100.0 else 1020.0
		var sep: int = mini(8, floori((avail - n * CardView.SIZE.x) / float(n - 1)))
		hand_box.add_theme_constant_override("separation", sep)
	var mid: float = (n - 1) / 2.0
	for i in n:
		var cv: CardView = cards[i]
		var off: float = i - mid
		cv.set_hand_pose(clampf(off * 2.4, -7.2, 7.2), absf(off) * absf(off) * 2.2)


## Dicas de palavras-chave ao passar o mouse numa carta (só abre se houver status,
## marcas ou skills para explicar).
func _on_card_hovered(view: CardView) -> void:
	if popup.visible or result_overlay.visible or get_viewport().gui_is_dragging():
		return
	var card: Dictionary = view.card
	var keywords := []
	for key in Deck.keywords(card):
		if Status.resolve(key) != "":
			keywords.append({"title": Status.display(key), "color": Status.color(key), "text": Status.description(key)})
		else:
			var title := TranslationServer.translate("ui.card." + key)
			if key == "splash":
				title = TranslationServer.translate("ui.card.splash_name")
			elif key == "hits":
				title = TranslationServer.translate("ui.card.hits_name")
			keywords.append({"title": title, "color": Color(0.8, 0.8, 0.9), "text": tr("keyword.%s.desc" % key)})
	for ref in card.get("skills", []):
		var skill := Skills.resolve(ref)
		if not skill.is_empty():
			keywords.append({"title": Registry.display_name("skills", skill.id), "color": Color(0.85, 0.85, 0.95),
				"text": Skills.describe_text(skill)})
	if keywords.is_empty():
		return
	var card_def := Registry.get_def("cards", str(card.id))
	var r := Registry.rarity_of(card_def)
	var r_color := Color.from_string(str(r.get("color", "#d0d0d0")), Color("#d0d0d0"))
	var els := Elements.of_card(card)
	var src_name: String = card.source.display_name() if card.get("source") != null else ""
	var stars := "★".repeat(QuestionBank.card_tier(card))
	var target_key := "ui.card.target_enemy" if card.target == "enemy" else "ui.card.target_self"
	_pile_tooltip.show_data({
		"title": Registry.display_name("cards", card.id),
		"color": r_color,
		"subtitle": "%s · %s" % [src_name, stars] if src_name != "" else stars,
		"lines": ["%s · %s" % [" + ".join(els.map(func(e): return Elements.display(e))), tr(target_key)]],
		"keywords": keywords,
	})


func _on_card_unhovered(_view: CardView) -> void:
	_pile_tooltip.hide_tooltip()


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
	end_turn_button.custom_minimum_size = Vector2(150, 42)
	end_turn_button.add_theme_stylebox_override("normal", PixelArt.box(Color("6e3418"), Color("f0a848"), 2, 6, 6))
	end_turn_button.add_theme_stylebox_override("hover", PixelArt.box(Color("8f451f"), Color("ffd26a"), 2, 6, 6))
	end_turn_button.add_theme_stylebox_override("pressed", PixelArt.box(Color("4a2210"), Color("d48c32"), 2, 6, 6))
	end_turn_button.add_theme_stylebox_override("disabled", PixelArt.box(Color(0.18, 0.16, 0.16), Color(0.32, 0.28, 0.28), 2, 6, 6))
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
	if _targets.size() > 0 and _enemy_took_damage(before):
		_targets[0].play_lunge(true)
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
	if Game.player_hp < before.hp or battle.block < before.block:
		for i in range(1, _targets.size()):
			var v: TargetView = _targets[i]
			if v.enemy and not v.enemy.is_dead():
				v.play_lunge(false)
	_check_end()


func _enemy_took_damage(before: Dictionary) -> bool:
	for i in battle.enemies.size():
		if battle.enemies[i].hp < before.enemies[i]:
			return true
	return false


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
			if result.get("robbery", false):
				var msg_key := "ui.battle.won_robbery_banned" if result.get("banned", false) else "ui.battle.won_robbery"
				_show_result(tr(msg_key) % [result.stolen, result.gold, result.healed],
					"ui.battle.to_loot", "res://ui/map/zone_map_screen.tscn")
				return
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


# ---------------------------------------------------------------- cenário e orbe

class _ArenaBackdrop extends Control:
	var _top_color := Color(0.08, 0.08, 0.13)
	var _mid_color := Color(0.14, 0.11, 0.18)
	var _floor_color := Color(0.09, 0.08, 0.11)
	var _accent := Color("8888aa")
	var _motes: Array = []

	func setup(zone: Dictionary) -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_accent = ZoneThemes.color(zone)
		var el_colors: Array = zone.get("elements", []).map(func(e): return Elements.color(e))
		var c1: Color = el_colors[0] if not el_colors.is_empty() else _accent
		var c2: Color = el_colors[1] if el_colors.size() > 1 else _accent
		_top_color = Color(0.05, 0.05, 0.08).lerp(c1, 0.12)
		_mid_color = Color(0.10, 0.09, 0.13).lerp(c2, 0.16)
		_floor_color = Color(0.07, 0.06, 0.09).lerp(_accent, 0.08)
		for i in 18:
			_motes.append({
				"x": randf(),
				"y": randf(),
				"r": randf_range(1.5, 3.8),
				"speed": randf_range(0.012, 0.032),
				"drift": randf_range(-0.008, 0.008),
				"col": c1 if i % 2 == 0 else c2,
				"a": randf_range(0.12, 0.26),
			})

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		for m in _motes:
			m.y -= float(m.speed) * delta
			m.x += float(m.drift) * delta
			if m.y < -0.02:
				m.y = 1.02
				m.x = randf()
			if m.x < -0.02:
				m.x = 1.02
			elif m.x > 1.02:
				m.x = -0.02
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var horizon := h * 0.48
		# Gradiente vertical da abóbada / céu
		var steps := 12
		for i in steps:
			var t0 := float(i) / steps
			var y0 := horizon * t0
			var sh := horizon / steps + 1.0
			draw_rect(Rect2(0.0, y0, w, sh), _top_color.lerp(_mid_color, t0))
		# Piso da arena com perspectiva sutil
		draw_rect(Rect2(0.0, horizon, w, h - horizon), _floor_color)
		draw_line(Vector2(0.0, horizon), Vector2(w, horizon), Color(_accent, 0.25), 2.0)
		for k in 9:
			var bx := w * (k - 4) * 0.19 + w * 0.5
			var tx := w * (k - 4) * 0.08 + w * 0.5
			draw_line(Vector2(tx, horizon), Vector2(bx, h), Color(1, 1, 1, 0.035), 1.0)
		for r in 4:
			var fy := horizon + (h - horizon) * pow(float(r + 1) / 4.0, 1.4)
			draw_line(Vector2(0.0, fy), Vector2(w, fy), Color(1, 1, 1, 0.03), 1.0)
		# Partículas elementais suaves
		for m in _motes:
			draw_circle(Vector2(float(m.x) * w, float(m.y) * h), float(m.r), Color(m.col, float(m.a)))
		# Vinheta escura nas bordas
		draw_rect(Rect2(0, 0, w, 28), Color(0, 0, 0, 0.28))
		draw_rect(Rect2(0, h - 42, w, 42), Color(0, 0, 0, 0.35))


class _EnergyOrb extends Control:
	var _energy := 0
	var _max_energy := 3

	func _ready() -> void:
		custom_minimum_size = Vector2(46, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(e: int, m: int) -> void:
		_energy = e
		_max_energy = maxi(m, 1)
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y / 2.0)
		var r := 16.0
		var active := _energy > 0
		draw_circle(c + Vector2(1, 2), r, Color(0, 0, 0, 0.45))
		draw_circle(c, r, Color("4a3512") if active else Color("2a1a1a"))
		draw_arc(c, r, 0.0, TAU, 24, Color("ffd24a") if active else Color("8f4a4a"), PixelArt.line(2.5), true)
		var font := get_theme_default_font()
		var txt := "%d/%d" % [_energy, _max_energy]
		draw_string_outline(font, Vector2(0, c.y + 5), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, 3, Color.BLACK)
		draw_string(font, Vector2(0, c.y + 5), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13,
			Color.WHITE if active else Color("ff8080"))
