class_name CardView
extends PanelContainer
## Uma carta na mão. Pode ser arrastada (drag and drop nativo do Godot):
## _get_drag_data() entrega {"card": ...} para quem aceitar o drop.
##
## O dano mostrado é a conta da luta (Battle.damage_calc), como se a resposta fosse certa
## numa pergunta fácil: na mão, com os seus bônus; arrastando, com os do inimigo embaixo
## do mouse também (elemento, Vulnerável...). Verde = acima do impresso, vermelho = abaixo.
## Arrastando, a barra de vida do alvo mostra a prévia (TargetView.show_preview).

const SIZE := Vector2(150, 190)
const UP := "#7dff7d"
const DOWN := "#ff7d7d"

var card: Dictionary
var playable := true
var battle: Battle = null        # null = sem prévia (texto impresso)
var targets: Array = []          # TargetView da tela, para a cópia que segue o mouse
var _effect: RichTextLabel
var _following := false          # esta é a cópia presa ao mouse durante o arrasto
var _shown_target = false        # alvo da última prévia (false = nenhuma ainda)


## Monta a carta. can_afford = há energia suficiente para jogá-la.
func setup(c: Dictionary, can_afford: bool, b: Battle = null, target_views: Array = []) -> CardView:
	card = c
	playable = can_afford
	battle = b
	targets = target_views
	custom_minimum_size = SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_afford else Control.CURSOR_FORBIDDEN
	add_theme_stylebox_override("panel", _style(Elements.color(c.element)))
	modulate.a = 1.0 if can_afford else 0.45

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_add_label(box, tr("ui.card.cost") % c.cost, 12, Color(1, 0.9, 0.4))
	_add_label(box, Registry.display_name("cards", c.id), 16, Color.WHITE)
	var els := Elements.of_card(c)                   # multielemental: "Metal + Fogo", cada um na cor dele
	if els.size() > 1:
		var line := _rich(box, 13)
		line.text = " + ".join(els.map(func(e): return MapView.element_tag(e)))
	else:
		_add_label(box, Elements.display(c.element), 13, Elements.color(c.element))
	_add_label(box, tr("ui.card.target_enemy" if c.target == "enemy" else "ui.card.target_self"), 12, Color(0.8, 0.8, 0.8))
	_effect = _rich(box, 13)
	_add_label(box, c.source.display_name(), 11, Color(0.6, 0.6, 0.6))
	show_damage(null)
	return self


## Atualiza o dano do texto para este alvo (null = sem alvo). Multielemental e cartas
## sem dano ficam com o texto impresso.
func show_damage(target: Enemy) -> void:
	_shown_target = target
	var printed := Deck.effect_text(card, card.power)
	if battle == null or int(card.hit.get("damage", 0)) <= 0 or Elements.of_card(card).size() > 1:
		_effect.text = printed
		return
	var calc := battle.damage_calc(card, target, card.hit, true, 0, true)
	var base := int(card.hit.damage + card.power)
	var color := UP if calc.per_hit > base else DOWN if calc.per_hit < base else ""
	_effect.text = Deck.effect_text(card, card.power, calc.per_hit, color)


func _process(_delta: float) -> void:
	if not _following:
		return
	var hovered = null
	var mouse := get_global_mouse_position()
	for view in targets:
		if is_instance_valid(view) and view.enemy and view.get_global_rect().has_point(mouse) \
				and battle.can_play(card, view.enemy):
			hovered = view.enemy
			break
	if hovered != _shown_target:
		show_damage(hovered)
		_update_previews(hovered)


## Prévia na barra de vida do alvo sob o mouse (ou de todos, se a carta acerta todos).
func _update_previews(hovered) -> void:
	var all: bool = card.hit.get("all_enemies", false)
	for view in targets:
		if not is_instance_valid(view) or view.enemy == null:
			continue
		if hovered != null and (view.enemy == hovered or all) and battle.can_play(card, view.enemy):
			view.show_preview(card)
		else:
			view.clear_preview()


## Arrastar: a própria carta vai presa ao mouse (centralizada), e a da mão vira um "buraco".
func _get_drag_data(_at_position: Vector2) -> Variant:
	if not playable:
		Sound.play("error")
		return null
	Sound.play("card_pick")
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := CardView.new().setup(card, true, battle, targets)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy._following = true
	copy.position = -SIZE / 2
	copy.rotation_degrees = -3
	copy.modulate.a = 0.92
	holder.add_child(copy)
	set_drag_preview(holder)
	modulate.a = 0.25
	return {"card": card}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and playable:
		modulate.a = 1.0


static func _style(border: Color) -> StyleBox:
	return PixelArt.box(Color(0.16, 0.16, 0.2), border, 3, 8, 8)


static func _rich(box: Container, size: int) -> RichTextLabel:
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("normal_font_size", size)
	box.add_child(line)
	return line


static func _add_label(box: Container, text: String, size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	box.add_child(label)
