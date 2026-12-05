class_name TargetView
extends PanelContainer
## Alvo de carta: um inimigo (enemy != null) ou o próprio jogador (enemy == null).
## Recebe o drop das cartas e destaca a borda quando a carta arrastada pode ser solta aqui.

signal card_dropped(card: Dictionary, target)   # target = Enemy ou null

var battle: Battle
var enemy: Enemy = null          # null = este alvo é o jogador

var _box: VBoxContainer
var _bar: HealthBar
var _status: RichTextLabel       # Veneno, Fraco, Vulnerável, Força
var _intent: Label
var _hint: RichTextLabel          # multiplicador Wu Xing (×2, ×0,5) durante o arrasto
var _last_hp := 0                # valores da última atualização, para os números flutuantes
var _last_block := 0


func setup(b: Battle, e: Enemy) -> TargetView:
	battle = b
	enemy = e
	custom_minimum_size = Vector2(210, 150)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # do tamanho do conteúdo, sem esticar
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_set_border(Color(0.35, 0.35, 0.4))
	# a estrutura é montada uma vez; refresh() só atualiza os valores
	if enemy == null:
		_line(tr("ui.battle.you"), 20, Color.WHITE)
	else:
		if int(enemy.rank_def.get("tier", 0)) > 0:
			_line(Registry.display_name("ranks", enemy.rank_def.id), 13,
				Color.from_string(enemy.rank_def.get("color", "#ffffff"), Color.WHITE))
		if enemy.rank != "fight":
			_line(tr("ui.enemy." + enemy.rank), 14, Color(1, 0.6, 0.2))   # ★ Elite / ☠ Chefe
		_line(enemy.display_name(), 18, Color.WHITE)
		_line(Elements.display(enemy.element()), 14, Elements.color(enemy.element()))
	_bar = HealthBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_bar)
	_status = RichTextLabel.new()
	_status.bbcode_enabled = true
	_status.fit_content = true
	_status.scroll_active = false
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_font_size_override("normal_font_size", 13)
	_box.add_child(_status)
	_intent = _line("", 14, Color(1, 0.85, 0.4))
	_intent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint = RichTextLabel.new()
	_hint.bbcode_enabled = true
	_hint.fit_content = true
	_hint.scroll_active = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("normal_font_size", 18)
	_box.add_child(_hint)
	_last_hp = _hp()
	_last_block = _block()
	refresh()
	return self


func _hp() -> int:
	return maxi(Game.player_hp if enemy == null else enemy.hp, 0)


func _max_hp() -> int:
	return Game.max_hp() if enemy == null else enemy.max_hp


func _block() -> int:
	return battle.block if enemy == null else enemy.block


func refresh() -> void:
	var hp := _hp()
	var block := _block()
	_bar.set_values(hp, _max_hp(), block)
	# números flutuantes: o que mudou desde a última atualização
	var floats := []
	if hp < _last_hp:
		floats.append(["-%d" % (_last_hp - hp), Color("ff5a5a")])
	elif hp > _last_hp:
		floats.append(["+%d" % (hp - _last_hp), Color("6fe06f")])
	if block > _last_block:
		floats.append([tr("ui.float.block") % (block - _last_block), Color("6fb0ff")])
	for i in floats.size():
		FloatingText.spawn(self, floats[i][0], floats[i][1], i)
	_last_hp = hp
	_last_block = block
	_status.text = Status.text(battle.player_status if enemy == null else enemy.status)

	if enemy:
		_intent.text = "" if enemy.is_dead() else tr("ui.battle.intent") % _intent_text(enemy.intent)
		modulate = Color(1, 1, 1, 0.35) if enemy.is_dead() else Color.WHITE


## O ataque já vem com Força, Fraco, Vulnerável e armadura (Battle.enemy_hit_damage).
func _intent_text(move: Dictionary) -> String:
	var parts := []
	if move.has("attack"):
		var text: String = tr("ui.intent.attack") % battle.enemy_hit_damage(enemy, move)
		if int(move.get("hits", 1)) > 1:
			text += "×%d" % int(move.hits)
		parts.append(text)
	for key in ["block", "heal"]:
		if move.has(key):
			parts.append(tr("ui.intent." + key) % enemy.move_value(move, key))
	var applied := Status.in_effect(move)
	for id in applied:
		var key := "ui.intent.buff" if Status.for_caster(id) else "ui.intent.status"
		parts.append(tr(key) % [Status.display(id), applied[id]])
	return " · ".join(parts)


# ---------------------------------------------------------------- drag and drop

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("card") and battle.can_play(data.card, enemy)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	card_dropped.emit(data.card, enemy)


## Ao começar/terminar QUALQUER arrasto, destaca os alvos válidos.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var data = get_viewport().gui_get_drag_data()
		if data is Dictionary and data.has("card") and battle.can_play(data.card, enemy):
			_set_border(Color(0.4, 1, 0.4))
			if enemy and int(data.card.hit.get("damage", 0)) > 0:
				_hint.text = _multiplier_text(data.card)
	elif what == NOTIFICATION_DRAG_END:
		_set_border(Color(0.35, 0.35, 0.4))
		if _hint:
			_hint.text = ""
		clear_preview()


## Se a carta é efetiva contra este inimigo, pelo Wu Xing: "×2" verde, "×0,5" vermelho,
## "×1" cinza. Multielemental mostra um por elemento ("Metal ×2 · Fogo ×0,5").
func _multiplier_text(card: Dictionary) -> String:
	var els := Elements.of_card(card)
	var parts := []
	for el in els:
		var mult := Elements.damage_multiplier(el, enemy.element())
		var color := "#7dff7d" if mult > 1.0 else "#ff7d7d" if mult < 1.0 else "#b0b0b0"
		var text := "×" + _number(mult)
		if els.size() > 1:
			text = "%s %s" % [Elements.display(el), text]
		parts.append("[color=%s]%s[/color]" % [color, text])
	return " · ".join(parts)


## 2 → "2", 0.5 → "0,5", 1.25 → "1,25" (vírgula em português).
static func _number(value: float) -> String:
	var text := ("%.2f" % value).rstrip("0").rstrip(".")
	if TranslationServer.get_locale().begins_with("pt"):
		text = text.replace(".", ",")
	return text


## Prévia na barra de vida do que a carta tiraria deste inimigo (acerto e erro).
func show_preview(card: Dictionary) -> void:
	if enemy == null or enemy.is_dead():
		return
	var after_hit := enemy.hp - battle.preview_hp_loss(card, enemy, true)
	var after_miss := enemy.hp - battle.preview_hp_loss(card, enemy, false)
	_bar.set_preview(after_hit, after_miss)


func clear_preview() -> void:
	if _bar:
		_bar.clear_preview()


func _set_border(color: Color) -> void:
	add_theme_stylebox_override("panel", PixelArt.box(Color(0.14, 0.14, 0.18), color, 3, 10, 12))


func _line(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	_box.add_child(label)
	return label
