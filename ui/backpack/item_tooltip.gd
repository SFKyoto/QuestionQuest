class_name ItemTooltip
extends Control
## Tooltip flutuante de item, que segue o mouse. Usada na mochila, no chão e na loja.
##   caixa principal: nome, raridade, cartas "Nome (Elemento)", atributos e nomes das skills
##   ao lado: uma caixa por palavra-chave (carta ou skill) com a explicação
## Os dados vêm de Item.tooltip(bag); aqui só se desenha e posiciona.
##
## Tooltip mais alta que a tela: mostra só o que cabe e rola (misto, como no Arena):
## sozinha, desce devagar, para, volta; a roda do mouse rola na mão e pausa a automática.
##
## Uso:  var tip := ItemTooltip.new(); add_child(tip)
##       tip.show_data(item.tooltip(bag), "nota opcional em itálico")
##       tip.hide_tooltip()

const MAIN_WIDTH := 270
const KEYWORD_WIDTH := 250
const GAP := 8
const MOUSE_OFFSET := Vector2(20, 20)
const MARGIN := 4.0
const BAR_GAP := 2.0
const BAR_WIDTH := 3.0
const AUTO_SPEED := 45.0        # px/s descendo (subindo é o dobro)
const AUTO_PAUSE := 1.5         # s parada no topo e no fim
const WHEEL_STEP := 48.0
const WHEEL_HOLD := 3.0         # s sem rolagem automática depois de usar a roda

var _clip: Control              # janela visível (corta o que passa da tela)
var _main: PanelContainer
var _main_text: RichTextLabel
var _keywords: VBoxContainer
var _bar: ColorRect             # barrinha de rolagem, só quando não cabe
var _scroll := 0.0
var _overflow := 0.0
var _dir := 1
var _wait := AUTO_PAUSE
var _content_key := ""


func _ready() -> void:
	top_level = true                             # posição em coordenadas da tela
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_main = _box(Color(0.08, 0.08, 0.11, 0.97), Color(0.45, 0.45, 0.55))
	_main_text = _text(_main, MAIN_WIDTH, 14)
	_clip.add_child(_main)
	_keywords = VBoxContainer.new()
	_keywords.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keywords.add_theme_constant_override("separation", GAP)
	_clip.add_child(_keywords)
	_bar = ColorRect.new()
	_bar.color = Color(1, 1, 1, 0.45)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)


func show_data(data: Dictionary, note := "") -> void:
	var lines := []
	if note != "":
		lines.append("[i][color=#b0b0c0]%s[/color][/i]" % note)
	lines.append("[b][color=#%s]%s[/color][/b]" % [data.color.to_html(false), data.title])
	lines.append("[color=#9a9aaa]%s[/color]" % data.get("subtitle", ""))
	lines.append_array(data.lines)
	var text := "\n".join(lines)
	var key := text + str(data.get("keywords", []).map(func(k): return k.title))
	if key == _content_key and visible:
		return                                   # mesma tooltip: mantém a rolagem
	_content_key = key
	_scroll = 0.0
	_dir = 1
	_wait = AUTO_PAUSE
	_main_text.text = text
	var style := _main.get_theme_stylebox("panel")   # StyleBoxFlat ou PixelBox (arte pixelada)
	if style is StyleBoxFlat:
		style.border_color = data.color
	elif style is PixelBox:
		style.border = data.color
		style.emit_changed()

	for child in _keywords.get_children():
		_keywords.remove_child(child)
		child.queue_free()
	for k in data.get("keywords", []):
		var box := _box(Color(0.12, 0.12, 0.16, 0.97), Color(0.3, 0.3, 0.38))
		var label := _text(box, KEYWORD_WIDTH, 13)
		label.text = "[b][color=#%s]%s[/color][/b]\n%s" % [k.color.to_html(false), k.title, k.text]
		_keywords.add_child(box)
	visible = true
	_place()
	_place.call_deferred()


func hide_tooltip() -> void:
	visible = false
	_content_key = ""


func _process(delta: float) -> void:
	if visible:
		_auto_scroll(delta)
		_place()


## Roda do mouse: só é "comida" quando a tooltip está aberta e não cabe na tela.
func _input(event: InputEvent) -> void:
	if not visible or _overflow <= 0.0 or not event is InputEventMouseButton or not event.pressed:
		return
	var step := 0.0
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		step = WHEEL_STEP
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
		step = -WHEEL_STEP
	else:
		return
	_scroll = clampf(_scroll + step, 0.0, _overflow)
	_dir = 1 if step > 0 else -1
	_wait = WHEEL_HOLD
	get_viewport().set_input_as_handled()


## Desce devagar, para no fim, volta ao topo, para... (só quando não cabe).
func _auto_scroll(delta: float) -> void:
	if _overflow <= 0.0:
		_scroll = 0.0
		return
	if _wait > 0.0:
		_wait -= delta
		return
	_scroll += _dir * AUTO_SPEED * (1.0 if _dir > 0 else 2.0) * delta
	if _scroll >= _overflow:
		_scroll = _overflow
		_dir = -1
		_wait = AUTO_PAUSE
	elif _scroll <= 0.0:
		_scroll = 0.0
		_dir = 1
		_wait = AUTO_PAUSE


## Ao lado do mouse; se não couber à direita, vai para a esquerda. Nunca sai da tela:
## o que passar da altura fica cortado e rola.
func _place() -> void:
	_main.reset_size()
	_keywords.reset_size()
	var main_size: Vector2 = _main.get_combined_minimum_size().max(_main.size)
	var kw_size: Vector2 = _keywords.get_combined_minimum_size().max(_keywords.size) if _keywords.get_child_count() > 0 else Vector2.ZERO
	var total_w: float = main_size.x + (GAP + kw_size.x if kw_size.x > 0.0 else 0.0)
	var total_h: float = maxf(main_size.y, kw_size.y)
	var screen: Vector2 = get_viewport_rect().size
	var visible_h: float = minf(total_h, maxf(1.0, screen.y - 2.0 * MARGIN))
	_overflow = maxf(0.0, total_h - visible_h)
	_scroll = clampf(_scroll, 0.0, _overflow)
	var bar_extra: float = (BAR_GAP + BAR_WIDTH) if _overflow > 0.0 else 0.0
	var visible_w: float = minf(total_w, maxf(1.0, screen.x - 2.0 * MARGIN - bar_extra))
	var outer_w: float = visible_w + bar_extra
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var pos: Vector2 = mouse + MOUSE_OFFSET
	if pos.x + outer_w > screen.x:
		pos.x = mouse.x - MOUSE_OFFSET.x - outer_w
	pos.x = clampf(pos.x, MARGIN, maxf(MARGIN, screen.x - outer_w - MARGIN))
	pos.y = clampf(pos.y, MARGIN, maxf(MARGIN, screen.y - visible_h - MARGIN))
	global_position = pos
	size = Vector2(outer_w, visible_h)
	_clip.position = Vector2.ZERO
	_clip.size = Vector2(visible_w, visible_h)
	var main_over: float = maxf(0.0, main_size.y - visible_h)
	var kw_over: float = maxf(0.0, kw_size.y - visible_h)
	_main.position = Vector2(0.0, -minf(_scroll, main_over))
	_keywords.position = Vector2(main_size.x + GAP, -minf(_scroll, kw_over))
	_bar.visible = _overflow > 0.0
	if _bar.visible:
		var bar_h: float = maxf(16.0, visible_h * visible_h / total_h)
		_bar.size = Vector2(BAR_WIDTH, bar_h)
		_bar.position = Vector2(visible_w + BAR_GAP, (visible_h - bar_h) * _scroll / _overflow)


static func _box(bg: Color, border: Color) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", PixelArt.box(bg, border, 2, 8, 10))
	return box


static func _text(box: PanelContainer, width: int, font_size: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(width, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size + 2)
	label.add_theme_font_size_override("italics_font_size", font_size - 1)
	box.add_child(label)
	return label
