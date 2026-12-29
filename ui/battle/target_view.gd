class_name TargetView
extends PanelContainer
## Alvo de carta: um inimigo (enemy != null) ou o próprio jogador (enemy == null).
## Exibe badge visual de intenção (no topo dos inimigos), avatar procedural com
## respiração/idle bob (ou textura de mod), barra de vida animada, status, prévia Wu Xing
## durante o arrasto e feedback de hit-shake, flash e investida (play_lunge).

signal card_dropped(card: Dictionary, target)   # target = Enemy ou null

const DEAD_MODULATE := Color(0.42, 0.42, 0.48, 1.0)
const BASE_BG := Color(0.10, 0.10, 0.14, 0.88)
const BASE_BORDER := Color(0.32, 0.32, 0.42)
const VALID_BORDER := Color(0.4, 1.0, 0.4)

var battle: Battle
var enemy: Enemy = null          # null = este alvo é o jogador

var _box: VBoxContainer
var _intent_badge: _IntentBadge
var _sprite: _CombatantSprite
var _bar: HealthBar
var _status: RichTextLabel       # Veneno, Fraco, Vulnerável, Força
var _intent: Label               # mantido para leitura/tooltip
var _hint: RichTextLabel         # multiplicador Wu Xing (×2, ×0,5) durante o arrasto
var _last_hp := 0                # valores da última atualização, para números flutuantes e animações
var _last_block := 0
var _started := false
var _shake_tween: Tween = null
var _flash_tween: Tween = null
var _base_pos := Vector2.ZERO
var _has_base_pos := false


func setup(b: Battle, e: Enemy) -> TargetView:
	battle = b
	enemy = e
	custom_minimum_size = Vector2(205, 228)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 3)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_set_border(BASE_BORDER)

	# Badge de intenção no topo (somente inimigos)
	if enemy != null:
		_intent_badge = _IntentBadge.new()
		_intent_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(_intent_badge)

	# Nome, rank e elemento
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 0)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(header)
	if enemy == null:
		_add_centered_line(header, tr("ui.battle.you"), 17, Color.WHITE)
		var build_def := Registry.get_def("builds", Game.build_id)
		if not build_def.is_empty():
			_add_centered_line(header, Registry.display_name("builds", Game.build_id), 11,
				Color.from_string(str(build_def.get("color", "#cfd3dc")), Color("#cfd3dc")))
	else:
		var tags := []
		if int(enemy.rank_def.get("tier", 0)) > 0:
			tags.append(Registry.display_name("ranks", enemy.rank_def.id))
		if enemy.rank != "fight":
			tags.append(tr("ui.enemy." + enemy.rank))
		if not tags.is_empty():
			_add_centered_line(header, " · ".join(tags), 11, Color(1.0, 0.72, 0.35))
		_add_centered_line(header, enemy.display_name(), 15, Color.WHITE)
		_add_centered_line(header, Elements.display(enemy.element()), 11, Elements.color(enemy.element()))

	# Avatar procedural (ou textura de mod)
	_sprite = _CombatantSprite.new()
	_sprite.setup(battle, enemy)
	_sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_sprite)

	# Barra de vida com escudo e prévia
	_bar = HealthBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(_bar)

	# Status
	_status = RichTextLabel.new()
	_status.bbcode_enabled = true
	_status.fit_content = true
	_status.scroll_active = false
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_font_size_override("normal_font_size", 11)
	_box.add_child(_status)

	# Intenção em texto (mantida oculta como fallback/tooltip do badge)
	_intent = Label.new()
	_intent.visible = false
	_intent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_intent)

	# Multiplicador Wu Xing durante o arrasto
	_hint = RichTextLabel.new()
	_hint.bbcode_enabled = true
	_hint.fit_content = true
	_hint.scroll_active = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("normal_font_size", 15)
	_box.add_child(_hint)

	_last_hp = _hp()
	_last_block = _block()
	refresh()
	_started = true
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

	var floats := []
	if hp < _last_hp:
		floats.append(["-%d" % (_last_hp - hp), Color("ff5a5a")])
		if _started:
			_play_shake()
			_play_flash(Color(1.0, 0.45, 0.45))
	elif hp > _last_hp:
		floats.append(["+%d" % (hp - _last_hp), Color("6fe06f")])
		if _started:
			_play_flash(Color(0.65, 1.0, 0.65))
	if block > _last_block:
		floats.append([tr("ui.float.block") % (block - _last_block), Color("6fb0ff")])
		if _started and hp >= _last_hp:
			_play_flash(Color(0.65, 0.85, 1.0))
	for i in floats.size():
		FloatingText.spawn(self, floats[i][0], floats[i][1], i)
	_last_hp = hp
	_last_block = block

	var st_text := Status.text(battle.player_status if enemy == null else enemy.status)
	_status.text = "[center]%s[/center]" % st_text if st_text != "" else ""

	if _sprite:
		_sprite.is_alive = enemy == null or not enemy.is_dead()
		_sprite.has_shield = block > 0
		_sprite.queue_redraw()

	if enemy:
		var dead := enemy.is_dead()
		var txt := "" if dead else _intent_text(enemy.intent)
		_intent.text = "" if dead else tr("ui.battle.intent") % txt
		if _intent_badge:
			_intent_badge.visible = not dead
			if not dead:
				_intent_badge.set_intent(enemy, enemy.intent, battle)
				_intent_badge.tooltip_text = _intent.text
		modulate = DEAD_MODULATE if dead else Color.WHITE
	else:
		modulate = Color.WHITE


## Investida curta na direção do alvo ao atacar.
func play_lunge(toward_right: bool) -> void:
	if _sprite == null or not _sprite.is_alive:
		return
	var dir := 1.0 if toward_right else -1.0
	var tw := create_tween()
	tw.tween_property(_sprite, "position:x", _sprite.position.x + dir * 14.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sprite, "position:x", _sprite.position.x, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _play_shake() -> void:
	if _box == null:
		return
	if not _has_base_pos:
		_base_pos = _box.position
		_has_base_pos = true
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_property(_box, "position:x", _base_pos.x - 8.0, 0.04)
	_shake_tween.tween_property(_box, "position:x", _base_pos.x + 8.0, 0.05)
	_shake_tween.tween_property(_box, "position:x", _base_pos.x - 4.0, 0.04)
	_shake_tween.tween_property(_box, "position:x", _base_pos.x, 0.05)


func _play_flash(tint: Color) -> void:
	if _sprite == null or not _sprite.is_alive:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_sprite.modulate = tint
	_flash_tween = create_tween()
	_flash_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.22)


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
			_set_border(VALID_BORDER)
			if enemy and int(data.card.hit.get("damage", 0)) > 0:
				_hint.text = "[center]%s[/center]" % _multiplier_text(data.card)
	elif what == NOTIFICATION_DRAG_END:
		_set_border(BASE_BORDER)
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
	add_theme_stylebox_override("panel", PixelArt.box(BASE_BG, color, 2, 10, 8))


static func _add_centered_line(box: Container, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	box.add_child(label)
	return label


# ---------------------------------------------------------------- badge de intenção

class _IntentBadge extends Control:
	var _entries: Array = []   # [{kind: "attack"|"block"|"heal"|"status", text: String, color: Color}]

	func _ready() -> void:
		custom_minimum_size = Vector2(180, 24)
		mouse_default_cursor_shape = Control.CURSOR_HELP

	func set_intent(e: Enemy, move: Dictionary, b: Battle) -> void:
		_entries.clear()
		if move.has("attack"):
			var dmg := b.enemy_hit_damage(e, move)
			var hits := int(move.get("hits", 1))
			_entries.append({"kind": "attack", "text": "%d×%d" % [dmg, hits] if hits > 1 else str(dmg),
				"color": Color("ff7a6b")})
		if move.has("block"):
			_entries.append({"kind": "block", "text": str(e.move_value(move, "block")),
				"color": Color("6fb0ff")})
		if move.has("heal"):
			_entries.append({"kind": "heal", "text": str(e.move_value(move, "heal")),
				"color": Color("6fe06f")})
		var applied := Status.in_effect(move)
		if not applied.is_empty():
			var total := 0
			for id in applied:
				total += int(applied[id])
			_entries.append({"kind": "status", "text": "+%d" % total if applied.size() == 1 else str(applied.size()),
				"color": Color("d39bff")})
		queue_redraw()

	func _draw() -> void:
		if _entries.is_empty():
			return
		var font := get_theme_default_font()
		var item_w := 0.0
		var widths: Array = []
		for en in _entries:
			var w: float = 18.0 + font.get_string_size(en.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			widths.append(w)
			item_w += w
		var gap := 10.0
		var total_w := item_w + gap * maxf(0, _entries.size() - 1) + 18.0
		var pill := Rect2((size.x - total_w) / 2.0, 1.0, total_w, 22.0)
		draw_style_box(PixelArt.box(Color(0.06, 0.06, 0.09, 0.94), Color(0.45, 0.42, 0.55), 1, 6), pill)
		var x := pill.position.x + 9.0
		var cy := pill.position.y + pill.size.y / 2.0
		for i in _entries.size():
			var en: Dictionary = _entries[i]
			var ic := Vector2(x + 6.0, cy)
			_draw_icon(en.kind, ic, en.color)
			draw_string(font, Vector2(x + 15.0, cy + 5.0), en.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, en.color)
			x += float(widths[i]) + gap

	func _draw_icon(kind: String, c: Vector2, col: Color) -> void:
		match kind:
			"attack":
				draw_line(c + Vector2(-4, 4), c + Vector2(4, -4), col, 2.2, true)
				draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), col, 2.2, true)
			"block":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-4.5, -4.5), c + Vector2(4.5, -4.5), c + Vector2(4.5, 1),
					c + Vector2(0, 5.5), c + Vector2(-4.5, 1)]), col)
			"heal":
				draw_line(c + Vector2(0, -5), c + Vector2(0, 5), col, 2.2, true)
				draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), col, 2.2, true)
			_:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -5), c + Vector2(4.5, 0), c + Vector2(0, 5), c + Vector2(-4.5, 0)]), col)


# ---------------------------------------------------------------- avatar procedural

class _CombatantSprite extends Control:
	const SPRITE_SIZE := Vector2(116, 92)
	var battle: Battle
	var enemy: Enemy = null
	var is_alive := true
	var has_shield := false
	var _phase := 0.0

	func setup(b: Battle, e: Enemy) -> void:
		battle = b
		enemy = e
		custom_minimum_size = SPRITE_SIZE
		size = SPRITE_SIZE
		_phase = randf() * TAU

	func _process(delta: float) -> void:
		if is_alive and is_visible_in_tree():
			_phase += delta * 2.6
			queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y / 2.0 + 4.0)
		var bob := sin(_phase) * 3.0 if is_alive else 0.0

		# Sombra elíptica no chão
		var shadow_pts := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			shadow_pts.append(Vector2(c.x + cos(a) * 34.0, size.y - 8.0 + sin(a) * 6.0))
		draw_colored_polygon(shadow_pts, Color(0, 0, 0, 0.42))

		if enemy == null:
			_draw_player(c + Vector2(0, bob))
			if has_shield:
				draw_arc(c + Vector2(0, bob), 40.0, -PI * 0.4, PI * 0.4, 16, Color(0.45, 0.72, 1.0, 0.55), 3.0, true)
			return

		var tex := Registry.texture_of(enemy.def)
		if tex != null:
			var area := Rect2(10, 4 + bob, size.x - 20, size.y - 16)
			var ts := tex.get_size()
			var fit := ts * minf(area.size.x / maxf(ts.x, 1.0), area.size.y / maxf(ts.y, 1.0))
			draw_texture_rect(tex, Rect2(area.position + (area.size - fit) / 2.0, fit), false)
		else:
			_draw_enemy(c + Vector2(0, bob), Elements.color(enemy.element()), str(enemy.def.get("id", "")))

		# Coroa ou aura de rank / chefe
		if enemy.rank in ["boss", "miniboss", "elite"]:
			var crown_c := Vector2(c.x, 10.0 + bob * 0.6)
			var crown_col := Color("ff5a5a") if enemy.rank == "boss" else (Color("ff9a3d") if enemy.rank == "miniboss" else Color("c77dff"))
			draw_colored_polygon(PackedVector2Array([
				crown_c + Vector2(-10, 4), crown_c + Vector2(-10, -4), crown_c + Vector2(-4, 0),
				crown_c + Vector2(0, -7), crown_c + Vector2(4, 0), crown_c + Vector2(10, -4),
				crown_c + Vector2(10, 4)]), crown_col)

	func _draw_player(c: Vector2) -> void:
		var build_def := Registry.get_def("builds", Game.build_id)
		var accent := Color.from_string(str(build_def.get("color", "#64b5f6")), Color("#64b5f6"))
		var dark := accent.darkened(0.6)
		var ink := Color(0.05, 0.05, 0.08)

		# Mochila nas costas (identidade visual do jogo!)
		draw_rect(Rect2(c + Vector2(-24, -10), Vector2(16, 26)), Color("7c5333"))
		draw_rect(Rect2(c + Vector2(-24, -10), Vector2(16, 26)), ink, false, 2.0)
		draw_rect(Rect2(c + Vector2(-22, -4), Vector2(12, 5)), Color("d4a448"))

		# Capa / corpo encapuzado
		var body := PackedVector2Array([
			c + Vector2(-16, 28), c + Vector2(-12, -10), c + Vector2(10, -10), c + Vector2(16, 28)])
		draw_colored_polygon(body, dark)
		draw_polyline(body + PackedVector2Array([body[0]]), ink, 2.5, true)
		# Faixa de cor da classe
		draw_rect(Rect2(c + Vector2(-10, 4), Vector2(20, 6)), accent)

		# Capuz / cabeça
		var hood := PackedVector2Array([
			c + Vector2(-13, -10), c + Vector2(-10, -28), c + Vector2(2, -32),
			c + Vector2(12, -24), c + Vector2(11, -10)])
		draw_colored_polygon(hood, accent.darkened(0.32))
		draw_polyline(hood + PackedVector2Array([hood[0]]), ink, 2.5, true)
		# Olhos brilhantes sob o capuz
		draw_circle(c + Vector2(1, -18), 2.2, Color("ffe08a"))
		draw_circle(c + Vector2(7, -18), 2.2, Color("ffe08a"))

		# Cajado / lanterna elemental à frente
		draw_line(c + Vector2(21, -24), c + Vector2(18, 28), Color("8a6240"), 4.0, true)
		draw_circle(c + Vector2(22, -26), 8.0, Color(accent, 0.32))
		draw_circle(c + Vector2(22, -26), 4.5, accent.lightened(0.35))

	func _draw_enemy(c: Vector2, col: Color, id: String) -> void:
		var ink := Color(0.05, 0.05, 0.08)
		var dark := col.darkened(0.45)
		var light := col.lightened(0.3)

		if "shopkeeper" in id:
			# Mercador encapuzado com chapéu largo, olhos dourados e balança
			var robe := PackedVector2Array([c + Vector2(-24, 30), c + Vector2(-16, -8), c + Vector2(16, -8), c + Vector2(24, 30)])
			draw_colored_polygon(robe, Color("4a2c40"))
			draw_polyline(robe + PackedVector2Array([robe[0]]), ink, 2.5, true)
			draw_circle(c + Vector2(0, -14), 12.0, Color("241620"))
			# Chapéu de mercador + faixa dourada
			draw_rect(Rect2(c + Vector2(-22, -22), Vector2(44, 6)), Color("6e3d32"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -22), c + Vector2(-4, -38), c + Vector2(12, -22)]), Color("6e3d32"))
			draw_rect(Rect2(c + Vector2(-12, -25), Vector2(24, 4)), Color("f2c94c"))
			# Olhos brilhantes e balança de moedas
			draw_circle(c + Vector2(-5, -14), 2.5, Color("ffd24a"))
			draw_circle(c + Vector2(4, -14), 2.5, Color("ffd24a"))
			draw_line(c + Vector2(-26, -6), c + Vector2(-14, -6), Color("ffd24a"), 2.0, true)
			draw_circle(c + Vector2(-26, 2), 4.0, Color("ffd24a"))
			draw_circle(c + Vector2(22, 8), 7.0, Color("ffd24a"))
			draw_arc(c + Vector2(22, 8), 7.0, 0.0, TAU, 14, ink, 1.5, true)
		elif "slime" in id:
			var blob := PackedVector2Array([
				c + Vector2(-26, 26), c + Vector2(-28, 6), c + Vector2(-18, -14),
				c + Vector2(0, -22), c + Vector2(18, -14), c + Vector2(28, 6), c + Vector2(26, 26)])
			draw_colored_polygon(blob, col)
			draw_polyline(blob + PackedVector2Array([blob[0]]), ink, 2.5, true)
			_draw_slime_gloss(c + Vector2(-10, -8), 8.0, 4.0, light)
			draw_circle(c + Vector2(-9, 2), 4.0, ink)
			draw_circle(c + Vector2(9, 2), 4.0, ink)
			draw_circle(c + Vector2(-8, 1), 1.5, Color.WHITE)
			draw_circle(c + Vector2(10, 1), 1.5, Color.WHITE)
		elif "wolf" in id or "hound" in id:
			var head := PackedVector2Array([
				c + Vector2(-24, 24), c + Vector2(-22, -4), c + Vector2(-26, -24), c + Vector2(-8, -14),
				c + Vector2(8, -14), c + Vector2(22, -26), c + Vector2(20, -2), c + Vector2(26, 12), c + Vector2(10, 26)])
			draw_colored_polygon(head, dark)
			draw_polyline(head + PackedVector2Array([head[0]]), ink, 2.5, true)
			draw_circle(c + Vector2(-8, -2), 3.0, Color("ff5a5a"))
			draw_circle(c + Vector2(8, -2), 3.0, Color("ff5a5a"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 12), c + Vector2(-4, 20), c + Vector2(0, 12)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(2, 12), c + Vector2(6, 20), c + Vector2(10, 12)]), Color.WHITE)
		elif "dragon" in id:
			# Asas + corpo com chifres
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-40, -26), c + Vector2(-34, 6), c + Vector2(-10, 12)]), dark)
			draw_colored_polygon(PackedVector2Array([c + Vector2(4, 0), c + Vector2(40, -26), c + Vector2(34, 6), c + Vector2(10, 12)]), dark)
			var body := PackedVector2Array([c + Vector2(-16, 28), c + Vector2(-14, -8), c + Vector2(-20, -26), c + Vector2(-6, -16), c + Vector2(6, -16), c + Vector2(20, -26), c + Vector2(14, -8), c + Vector2(16, 28)])
			draw_colored_polygon(body, col)
			draw_polyline(body + PackedVector2Array([body[0]]), ink, 2.5, true)
			draw_circle(c + Vector2(-6, -6), 2.8, Color("ffe08a"))
			draw_circle(c + Vector2(6, -6), 2.8, Color("ffe08a"))
		elif "sprout" in id or "creeper" in id or "treant" in id or "moss" in id:
			draw_rect(Rect2(c + Vector2(-14, -6), Vector2(28, 34)), Color("5c4028"))
			draw_rect(Rect2(c + Vector2(-14, -6), Vector2(28, 34)), ink, false, 2.5)
			var crown := PackedVector2Array([c + Vector2(-28, 0), c + Vector2(-18, -22), c + Vector2(0, -30), c + Vector2(18, -22), c + Vector2(28, 0), c + Vector2(14, 6), c + Vector2(-14, 6)])
			draw_colored_polygon(crown, col)
			draw_polyline(crown + PackedVector2Array([crown[0]]), ink, 2.5, true)
			draw_circle(c + Vector2(-6, 6), 2.6, Color("ffe08a"))
			draw_circle(c + Vector2(6, 6), 2.6, Color("ffe08a"))
		elif "golem" in id or "titan" in id or "colossus" in id or "sentinel" in id or "king" in id:
			var body := PackedVector2Array([
				c + Vector2(-24, 28), c + Vector2(-32, -4), c + Vector2(-22, -24),
				c + Vector2(0, -30), c + Vector2(22, -24), c + Vector2(32, -4), c + Vector2(24, 28)])
			draw_colored_polygon(body, col)
			draw_polyline(body + PackedVector2Array([body[0]]), ink, 3.0, true)
			draw_line(c + Vector2(-18, -6), c + Vector2(18, -6), light, 2.0)
			draw_rect(Rect2(c + Vector2(-10, -15), Vector2(6, 5)), Color("ffe08a"))
			draw_rect(Rect2(c + Vector2(4, -15), Vector2(6, 5)), Color("ffe08a"))
		elif "armor" in id or "soldier" in id or "knight" in id or "principal" in id or "guard" in id:
			# Corpo blindado + capacete + arma
			var torso := PackedVector2Array([c + Vector2(-18, 28), c + Vector2(-20, -4), c + Vector2(20, -4), c + Vector2(18, 28)])
			draw_colored_polygon(torso, dark)
			draw_polyline(torso + PackedVector2Array([torso[0]]), ink, 2.5, true)
			draw_rect(Rect2(c + Vector2(-12, -26), Vector2(24, 22)), col)
			draw_rect(Rect2(c + Vector2(-12, -26), Vector2(24, 22)), ink, false, 2.5)
			draw_rect(Rect2(c + Vector2(-8, -16), Vector2(16, 4)), ink)
			draw_circle(c + Vector2(-4, -14), 1.8, Color("ff7a6b"))
			draw_circle(c + Vector2(4, -14), 1.8, Color("ff7a6b"))
			# Lâmina / alabarda lateral
			draw_line(c + Vector2(26, -30), c + Vector2(24, 28), Color("8d99ae"), 4.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(26, -34), c + Vector2(34, -18), c + Vector2(20, -18)]), light)
		elif "bat" in id or "wisp" in id or "spirit" in id or "phoenix" in id:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-38, -18), c + Vector2(-26, 8), c + Vector2(-8, 12)]), dark)
			draw_colored_polygon(PackedVector2Array([c + Vector2(8, 0), c + Vector2(38, -18), c + Vector2(26, 8), c + Vector2(8, 12)]), dark)
			var core := PackedVector2Array([c + Vector2(0, -28), c + Vector2(16, -2), c + Vector2(8, 22), c + Vector2(0, 14), c + Vector2(-8, 22), c + Vector2(-16, -2)])
			draw_colored_polygon(core, col)
			draw_polyline(core + PackedVector2Array([core[0]]), ink, 2.0, true)
			draw_circle(c + Vector2(-5, -6), 2.5, Color.WHITE)
			draw_circle(c + Vector2(5, -6), 2.5, Color.WHITE)
		elif "serpent" in id or "kraken" in id or "leviathan" in id or "queen" in id:
			for x_off in [-20, -8, 8, 20]:
				draw_line(c + Vector2(x_off, 4), c + Vector2(x_off * 1.25, 28), dark, 6.0, true)
			draw_circle(c + Vector2(0, -4), 20.0, col)
			draw_arc(c + Vector2(0, -4), 20.0, 0.0, TAU, 20, ink, 2.5, true)
			draw_circle(c + Vector2(-7, -8), 3.2, Color("ffe08a"))
			draw_circle(c + Vector2(7, -8), 3.2, Color("ffe08a"))
		else:
			# Guardião elemental genérico (bom fallback para mods)
			var g := PackedVector2Array([
				c + Vector2(-18, 26), c + Vector2(-24, 0), c + Vector2(-16, -22),
				c + Vector2(0, -14), c + Vector2(16, -22), c + Vector2(24, 0), c + Vector2(18, 26)])
			draw_colored_polygon(g, col)
			draw_polyline(g + PackedVector2Array([g[0]]), ink, 2.5, true)
			draw_circle(c + Vector2(-7, -4), 3.0, Color.WHITE)
			draw_circle(c + Vector2(7, -4), 3.0, Color.WHITE)

	func _draw_slime_gloss(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 12:
			var a := PI + PI * i / 11.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, 3.0, true)
