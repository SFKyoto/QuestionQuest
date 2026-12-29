class_name CardView
extends Control
## Carta no estilo Slay the Spire: medalhão de custo no canto superior esquerdo,
## faixa de título com cor de raridade, janela de arte (ícone do item de origem ou
## emblema elemental), pílula do elemento, caixa de efeito escura, gema de raridade
## embaixo e estrelas do tier da pergunta.
##
## Pode ser arrastada (drag and drop nativo do Godot): _get_drag_data() entrega
## {"card": ...} para quem aceitar o drop.
## O dano mostrado é a conta da luta (Battle.damage_calc), inclusive em multielementais:
## verde = acima do impresso, vermelho = abaixo. Arrastando sobre um inimigo, a barra
## de vida dele mostra a prévia (TargetView.show_preview).

signal hovered(card_view: CardView)
signal unhovered(card_view: CardView)

const SIZE := Vector2(164, 232)
const UP := "#7dff7d"
const DOWN := "#ff7d7d"
const HOVER_LIFT := -24.0
const HOVER_SCALE := 1.08
const DIM_MODULATE := Color(0.55, 0.55, 0.6, 1.0)

var card: Dictionary
var playable := true
var battle: Battle = null        # null = sem prévia (texto impresso)
var targets: Array = []          # TargetView da tela, para a cópia que segue o mouse

var _body: Control
var _frame: _CardFrame
var _effect: RichTextLabel
var _following := false          # esta é a cópia presa ao mouse durante o arrasto
var _shown_target = false        # alvo da última prévia (false = nenhuma ainda)
var _fan_angle := 0.0
var _fan_drop := 0.0
var _tween: Tween = null
var _is_hovered := false


## Monta a carta. can_afford = há energia suficiente para jogá-la.
func setup(c: Dictionary, can_afford: bool, b: Battle = null, target_views: Array = []) -> CardView:
	card = c
	playable = can_afford
	battle = b
	targets = target_views
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_afford else Control.CURSOR_FORBIDDEN
	modulate = Color.WHITE if can_afford else DIM_MODULATE

	var els := Elements.of_card(c)
	var el1_color: Color = Elements.color(c.element)
	var el2_color: Color = Elements.color(els[1]) if els.size() > 1 else Color.TRANSPARENT
	var rarity_color: Color = _rarity_color(c)
	var card_kind: String = _card_kind(c)
	var source_tex: Texture2D = c.source.texture() if c.get("source") != null else null
	var cycle_glow: bool = can_afford and b != null and b.generates(c)

	_body = Control.new()
	_body.size = SIZE
	_body.pivot_offset = SIZE / 2.0
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	_frame = _CardFrame.new()
	_frame.setup(el1_color, el2_color, rarity_color, playable, cycle_glow,
		source_tex, c.element, card_kind, bool(c.hit.get("all_enemies", false)))
	_body.add_child(_frame)

	# 1. Custo (sobre o medalhão dourado no canto superior esquerdo)
	var cost_label := Label.new()
	cost_label.text = str(c.cost)
	cost_label.position = Vector2(0.0, 1.0)
	cost_label.size = Vector2(30.0, 30.0)
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_label.add_theme_font_size_override("font_size", 17)
	cost_label.add_theme_color_override("font_color", Color.WHITE if can_afford else Color("ff7070"))
	cost_label.add_theme_color_override("font_outline_color", Color.BLACK)
	cost_label.add_theme_constant_override("outline_size", 4)
	_body.add_child(cost_label)

	# 2. Título (auto-ajusta o tamanho para nomes compridos)
	var card_name: String = Registry.display_name("cards", c.id)
	var title_size := 14 if card_name.length() <= 14 else (12 if card_name.length() <= 19 else 11)
	var title_label := Label.new()
	title_label.text = card_name
	title_label.position = Vector2(31.0, 8.0)
	title_label.size = Vector2(SIZE.x - 38.0, 24.0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", title_size)
	title_label.add_theme_color_override("font_color", Color.WHITE)
	title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	title_label.add_theme_constant_override("outline_size", 3)
	_body.add_child(title_label)

	# 3. Pílula de elemento(s) sobre a borda inferior da janela de arte
	var el_label := RichTextLabel.new()
	el_label.bbcode_enabled = true
	el_label.scroll_active = false
	el_label.position = Vector2(16.0, 104.0)
	el_label.size = Vector2(SIZE.x - 32.0, 18.0)
	el_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	el_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	el_label.add_theme_font_size_override("normal_font_size", 11)
	var el_tags: Array = els.map(func(e): return MapView.element_tag(e))
	el_label.text = "[center]%s[/center]" % " + ".join(el_tags)
	_body.add_child(el_label)

	# 4. Caixa de descrição do efeito
	var printed_len: int = Deck.effect_text(c, c.power).length()
	_effect = RichTextLabel.new()
	_effect.bbcode_enabled = true
	_effect.scroll_active = false
	_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect.position = Vector2(14.0, 129.0)
	_effect.size = Vector2(SIZE.x - 28.0, 74.0)
	_effect.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect.add_theme_font_size_override("normal_font_size", 11 if printed_len > 46 else 12)
	_body.add_child(_effect)

	# 5. Rodapé: item de origem (esquerda) e estrelas do tier da pergunta (direita)
	var footer := HBoxContainer.new()
	footer.position = Vector2(12.0, 209.0)
	footer.size = Vector2(SIZE.x - 24.0, 18.0)
	footer.add_theme_constant_override("separation", 4)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(footer)

	var src_label := Label.new()
	src_label.text = c.source.display_name() if c.get("source") != null else ""
	src_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	src_label.clip_text = true
	src_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	src_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	src_label.add_theme_font_size_override("font_size", 10)
	src_label.add_theme_color_override("font_color", Color(0.68, 0.68, 0.75))
	footer.add_child(src_label)

	var stars_label := Label.new()
	stars_label.text = "★".repeat(QuestionBank.card_tier(c))
	stars_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars_label.add_theme_font_size_override("font_size", 10)
	stars_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	footer.add_child(stars_label)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	show_damage(null)
	return self


## Posição de leque na mão (definida por BattleScreen._layout_hand).
func set_hand_pose(angle_deg: float, drop_y: float) -> void:
	_fan_angle = angle_deg
	_fan_drop = drop_y
	if _body and not _is_hovered and not _following:
		_body.position = Vector2(0.0, _fan_drop)
		_body.rotation_degrees = _fan_angle
		_body.scale = Vector2.ONE


## Atualiza o dano do texto para este alvo (null = sem alvo), inclusive em multielementais.
func show_damage(target: Enemy) -> void:
	_shown_target = target
	if battle == null or int(card.hit.get("damage", 0)) <= 0:
		_effect.text = "[center]%s[/center]" % Deck.effect_text(card, card.power)
		return
	var calc: Dictionary = battle.damage_calc(card, target, card.hit, true, 0, true)
	var els := Elements.of_card(card)
	var part_hits: Array = calc.get("part_hits", [])
	if els.size() > 1 and part_hits.size() >= 2:
		var base1: int = int(card.hit.damage + card.power)
		var hit1: int = int(part_hits[0])
		var c1 := UP if hit1 > base1 else (DOWN if hit1 < base1 else "")
		var base2: int = int(card.hit.get("damage2", 0))
		var hit2: int = int(part_hits[1])
		var c2 := UP if hit2 > base2 else (DOWN if hit2 < base2 else "")
		_effect.text = "[center]%s[/center]" % Deck.effect_text(card, card.power, hit1, c1, hit2, c2)
		return
	var base := int(card.hit.damage + card.power)
	var color := UP if calc.per_hit > base else (DOWN if calc.per_hit < base else "")
	_effect.text = "[center]%s[/center]" % Deck.effect_text(card, card.power, calc.per_hit, color)


func _on_mouse_entered() -> void:
	if _following:
		return
	_is_hovered = true
	z_index = 20
	_animate_body(Vector2(0.0, HOVER_LIFT), 0.0, Vector2(HOVER_SCALE, HOVER_SCALE))
	hovered.emit(self)


func _on_mouse_exited() -> void:
	if _following:
		return
	_is_hovered = false
	z_index = 0
	_animate_body(Vector2(0.0, _fan_drop), _fan_angle, Vector2.ONE)
	unhovered.emit(self)


func _animate_body(target_pos: Vector2, target_angle: float, target_scale: Vector2) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_body, "position", target_pos, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_body, "rotation_degrees", target_angle, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_body, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if not _following:
		return
	var hovered_enemy = null
	var mouse := get_global_mouse_position()
	for view in targets:
		if is_instance_valid(view) and view.enemy and view.get_global_rect().has_point(mouse) \
				and battle.can_play(card, view.enemy):
			hovered_enemy = view.enemy
			break
	if hovered_enemy != _shown_target:
		show_damage(hovered_enemy)
		_update_previews(hovered_enemy)


## Prévia na barra de vida do alvo sob o mouse (ou de todos, se a carta acerta todos).
func _update_previews(hovered_enemy) -> void:
	var all: bool = card.hit.get("all_enemies", false)
	for view in targets:
		if not is_instance_valid(view) or view.enemy == null:
			continue
		if hovered_enemy != null and (view.enemy == hovered_enemy or all) and battle.can_play(card, view.enemy):
			view.show_preview(card)
		else:
			view.clear_preview()


## Arrastar: a própria carta vai presa ao mouse (centralizada), e a da mão vira um "buraco".
func _get_drag_data(_at_position: Vector2) -> Variant:
	if not playable:
		Sound.play("error")
		return null
	Sound.play("card_pick")
	unhovered.emit(self)
	_is_hovered = false
	z_index = 0
	if _tween and _tween.is_valid():
		_tween.kill()
	_body.position = Vector2(0.0, _fan_drop)
	_body.rotation_degrees = _fan_angle
	_body.scale = Vector2.ONE

	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := CardView.new().setup(card, true, battle, targets)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy._following = true
	copy.position = -SIZE / 2.0
	copy.rotation_degrees = -3.0
	copy.modulate.a = 0.94
	holder.add_child(copy)
	set_drag_preview(holder)
	modulate.a = 0.22
	return {"card": card}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		modulate = Color.WHITE if playable else DIM_MODULATE


static func _rarity_color(c: Dictionary) -> Color:
	var card_def := Registry.get_def("cards", str(c.get("id", "")))
	var r: Dictionary = Registry.rarity_of(card_def)
	return Color.from_string(str(r.get("color", "#d0d0d0")), Color("#d0d0d0"))


static func _card_kind(c: Dictionary) -> String:
	var hit: Dictionary = c.get("hit", {})
	if float(hit.get("damage", 0)) > 0.0:
		return "attack"
	if float(hit.get("block", 0)) > 0.0:
		return "defense"
	if float(hit.get("heal", 0)) > 0.0:
		return "heal"
	return "skill"


# ---------------------------------------------------------------- moldura desenhada

class _CardFrame extends Control:
	var el1_color := Color.WHITE
	var el2_color := Color.TRANSPARENT
	var rarity_color := Color("#d0d0d0")
	var is_playable := true
	var cycle_glow := false
	var source_tex: Texture2D = null
	var element := ""
	var card_kind := "attack"
	var all_enemies := false

	func setup(c1: Color, c2: Color, rc: Color, can_play: bool, glow: bool,
			tex: Texture2D, el: String, kind: String, aoe: bool) -> void:
		el1_color = c1
		el2_color = c2
		rarity_color = rc
		is_playable = can_play
		cycle_glow = glow
		source_tex = tex
		element = el
		card_kind = kind
		all_enemies = aoe
		size = SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if Settings.pixel_art:
			texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var plate := Rect2(Vector2.ZERO, SIZE)

		# Sombra suave
		draw_rect(Rect2(Vector2(3.0, 5.0), SIZE), Color(0, 0, 0, 0.35))

		# Brilho dourado quando a carta segue o ciclo Wu Xing da última resposta certa
		if cycle_glow:
			draw_style_box(PixelArt.box(Color.TRANSPARENT, Color(1.0, 0.84, 0.25, 0.45), 3, 12), plate.grow(4.0))
			draw_style_box(PixelArt.box(Color.TRANSPARENT, Color(1.0, 0.9, 0.4, 0.9), 2, 11), plate.grow(2.0))

		# Corpo da carta + borda do elemento
		var bg := Color(0.11, 0.11, 0.15).lerp(el1_color, 0.14)
		draw_style_box(PixelArt.box(bg, el1_color, 3, 10), plate)

		# Multielemental: realce sutil do 2º elemento na metade direita e nas bordas direita/inferior
		var multi := el2_color.a > 0.0
		if multi:
			draw_rect(Rect2(SIZE.x / 2.0, 3.0, SIZE.x / 2.0 - 3.0, SIZE.y - 6.0), Color(el2_color, 0.16))
			var lw := PixelArt.line(3.0)
			draw_line(Vector2(SIZE.x - lw / 2.0, 10.0), Vector2(SIZE.x - lw / 2.0, SIZE.y - 10.0), el2_color, lw)
			draw_line(Vector2(SIZE.x / 2.0, SIZE.y - lw / 2.0), Vector2(SIZE.x - 10.0, SIZE.y - lw / 2.0), el2_color, lw)

		# Filete interno de raridade
		draw_rect(Rect2(Vector2(5.0, 5.0), SIZE - Vector2(10.0, 10.0)), Color(rarity_color, 0.38), false, PixelArt.line(1.0))

		# Faixa de título
		var banner := Rect2(14.0, 7.0, SIZE.x - 22.0, 26.0)
		draw_style_box(PixelArt.box(Color(0.08, 0.08, 0.12), rarity_color, 2, 5), banner)

		# Janela de arte
		var art_rect := Rect2(12.0, 37.0, SIZE.x - 24.0, 74.0)
		draw_rect(art_rect, Color(0.07, 0.07, 0.11).lerp(el1_color, 0.24))
		if multi:
			var right_art := Rect2(art_rect.position.x + art_rect.size.x / 2.0, art_rect.position.y,
				art_rect.size.x / 2.0, art_rect.size.y)
			draw_rect(right_art, Color(0.07, 0.07, 0.11).lerp(el2_color, 0.28))
		draw_rect(art_rect, rarity_color, false, PixelArt.line(2.0))

		# Ícone do item de origem (ou emblema elemental se não houver imagem)
		var icon_area := Rect2(22.0, 43.0, SIZE.x - 44.0, 62.0)
		if source_tex != null:
			var tex_size := source_tex.get_size()
			var fit := tex_size * minf(icon_area.size.x / maxf(tex_size.x, 1.0), icon_area.size.y / maxf(tex_size.y, 1.0))
			var draw_pos := icon_area.position + (icon_area.size - fit) / 2.0
			draw_texture_rect(source_tex, Rect2(draw_pos + Vector2(2.0, 3.0), fit), false, Color(0, 0, 0, 0.45))
			draw_texture_rect(source_tex, Rect2(draw_pos, fit), false)
		else:
			_draw_element_emblem(icon_area.get_center(), 20.0, el1_color)

		# Ícone de tipo / alvo no canto superior direito da janela de arte
		_draw_kind_badge(Vector2(art_rect.end.x - 12.0, art_rect.position.y + 12.0))

		# Pílula de elemento(s)
		var pill := Rect2(18.0, 103.0, SIZE.x - 36.0, 19.0)
		draw_style_box(PixelArt.box(Color(0.07, 0.07, 0.1), rarity_color, 1, 6), pill)

		# Caixa de efeito escura
		var desc_box := Rect2(10.0, 126.0, SIZE.x - 20.0, 80.0)
		draw_style_box(PixelArt.box(Color(0.075, 0.075, 0.105), Color(0.32, 0.32, 0.42, 0.85), 1, 6), desc_box)

		# Gema de raridade centralizada na borda inferior
		var gem_c := Vector2(SIZE.x / 2.0, SIZE.y - 2.0)
		var gem := PackedVector2Array([
			gem_c + Vector2(0.0, -5.0), gem_c + Vector2(6.0, 0.0),
			gem_c + Vector2(0.0, 5.0), gem_c + Vector2(-6.0, 0.0),
		])
		draw_colored_polygon(gem, rarity_color)
		draw_polyline(gem + PackedVector2Array([gem[0]]), Color(0.05, 0.05, 0.08), 1.5, true)

		# Medalhão de custo de energia (canto superior esquerdo)
		var orb_c := Vector2(15.0, 16.0)
		var orb_r := 15.0
		draw_circle(orb_c + Vector2(1.0, 2.0), orb_r, Color(0, 0, 0, 0.5))
		draw_circle(orb_c, orb_r, Color("382810") if is_playable else Color("2b1818"))
		draw_arc(orb_c, orb_r, 0.0, TAU, 24, Color("ffd24a") if is_playable else Color("9e4b4b"), PixelArt.line(2.5), true)
		draw_arc(orb_c + Vector2(-1.0, -1.0), orb_r - 4.0, PI * 1.05, PI * 1.75, 10, Color(1, 1, 1, 0.28), 1.5, true)

	func _draw_kind_badge(c: Vector2) -> void:
		draw_circle(c, 9.0, Color(0.06, 0.06, 0.09, 0.82))
		var rim := Color("ffd24a") if all_enemies else Color(0.75, 0.75, 0.82, 0.75)
		draw_arc(c, 9.0, 0.0, TAU, 16, rim, 1.5 if all_enemies else 1.0, true)
		match card_kind:
			"attack":
				var col := Color("ff7a6b")
				draw_line(c + Vector2(-4.0, 4.0), c + Vector2(4.0, -4.0), col, 2.0, true)
				draw_line(c + Vector2(-4.0, -4.0), c + Vector2(4.0, 4.0), col, 2.0, true)
			"defense":
				var col := Color("6fb0ff")
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-4.0, -4.0), c + Vector2(4.0, -4.0), c + Vector2(4.0, 1.0),
					c + Vector2(0.0, 5.0), c + Vector2(-4.0, 1.0)]), col)
			"heal":
				var col := Color("6fe06f")
				draw_line(c + Vector2(0.0, -4.5), c + Vector2(0.0, 4.5), col, 2.2, true)
				draw_line(c + Vector2(-4.5, 0.0), c + Vector2(4.5, 0.0), col, 2.2, true)
			_:
				var col := Color("e5c1ff")
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -4.5), c + Vector2(4.0, 0.0),
					c + Vector2(0.0, 4.5), c + Vector2(-4.0, 0.0)]), col)

	func _draw_element_emblem(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r, Color(col, 0.16))
		match element:
			Elements.FIRE:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -r), c + Vector2(r * 0.6, r * 0.1), c + Vector2(r * 0.35, r * 0.8),
					c + Vector2(-r * 0.35, r * 0.8), c + Vector2(-r * 0.6, r * 0.1)]), col)
			Elements.WOOD:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -r), c + Vector2(r * 0.7, 0.0),
					c + Vector2(0.0, r * 0.7), c + Vector2(-r * 0.7, 0.0)]), col)
				draw_line(c + Vector2(0.0, -r * 0.6), c + Vector2(0.0, r * 0.95), col.darkened(0.45), 2.0, true)
			Elements.EARTH:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.85, r * 0.7), c + Vector2(-r * 0.25, -r * 0.7),
					c + Vector2(r * 0.15, 0.0), c + Vector2(r * 0.45, -r * 0.4),
					c + Vector2(r * 0.85, r * 0.7)]), col)
			Elements.METAL:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -r), c + Vector2(r * 0.35, r * 0.35),
					c + Vector2(0.0, r * 0.55), c + Vector2(-r * 0.35, r * 0.35)]), col)
				draw_line(c + Vector2(-r * 0.55, r * 0.5), c + Vector2(r * 0.55, r * 0.5), col.lightened(0.25), 2.5, true)
				draw_line(c + Vector2(0.0, r * 0.5), c + Vector2(0.0, r * 0.95), col.darkened(0.35), 2.5, true)
			Elements.WATER:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -r), c + Vector2(r * 0.65, r * 0.2),
					c + Vector2(0.0, r * 0.85), c + Vector2(-r * 0.65, r * 0.2)]), col)
			_:
				draw_circle(c, r * 0.6, col)
