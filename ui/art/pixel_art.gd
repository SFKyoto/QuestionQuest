class_name PixelArt
extends RefCounted
## Opção "arte pixelada" (Settings.pixel_art): o jogo INTEIRO em pixel art, menos os
## textos, que continuam nítidos. Três peças:
##   theme()/apply_theme: tema global com caixas em blocos (PixelBox) para botões,
##     painéis, listas e campos de todas as telas
##   box(): caixa pixelada (ou StyleBoxFlat, desligado) para os painéis feitos por código
##   attach(): filtro de tela (pixel_screen.gdshader) sobre o que é DESENHADO por código
##     (mochila, mapa, ícones); textos dessas áreas vão numa camada por cima, nítidos
## Desligado, tudo volta ao visual de antes. Para remover de vez: tirar apply_theme do
## Settings, as chamadas de attach e trocar box() por StyleBoxFlat.

const SHADER := preload("res://ui/art/pixel_screen.gdshader")
const SIZES := [2, 3, 4]
## Paletas próprias de 16 cores (id -> cores). "" = sem paleta (só pixela).
const PALETTES := {
	"dungeon": ["1a1423", "2e2438", "4a3b5c", "6b5a7e", "9c8aa5", "d9cfd6", "f2ece4", "7a3e3e",
		"c25b4a", "f0a35b", "f5d77a", "6fa36b", "2f6b5a", "3b5a8c", "6fa3d6", "b08a5b"],
	"forest": ["101a14", "1e3024", "2f4a33", "4a6b3d", "7a9a4a", "b8c46b", "eee7b0", "5a3b2a",
		"8a5a3b", "c48a5a", "e8c08a", "3b4a6b", "5a7a9a", "9ab8c4", "c45a4a", "f2f2e8"],
}


## Espessura de linha que sobrevive ao filtro: com pixels de N, uma linha mais fina que N
## some em alguns lugares e aparece em outros. Desligado, devolve a espessura normal.
static func line(width: float) -> float:
	return maxf(width, float(Settings.pixel_size)) if Settings.pixel_art else width


## Arredonda para baixo num múltiplo do pixel (barras e preenchimentos em blocos).
static func snap(value: float) -> float:
	if not Settings.pixel_art:
		return value
	return floorf(value / Settings.pixel_size) * Settings.pixel_size


## Caixa para painéis feitos por código: PixelBox com a opção ligada, StyleBoxFlat sem ela.
## border_w e radius em px (viram blocos); margin = margem de conteúdo (-1 = nenhuma).
static func box(bg: Color, border := Color.TRANSPARENT, border_w := 0, radius := 0, margin := -1) -> StyleBox:
	var style: StyleBox
	if Settings.pixel_art:
		var p := PixelBox.new()
		p.pixel = Settings.pixel_size
		p.bg = bg
		p.border = border
		p.border_blocks = 0 if border_w <= 0 else maxi(1, roundi(float(border_w) / p.pixel))
		p.radius_blocks = roundi(float(radius) / p.pixel)
		style = p
	else:
		var f := StyleBoxFlat.new()
		f.bg_color = bg
		f.border_color = border
		f.set_border_width_all(border_w)
		f.set_corner_radius_all(radius)
		style = f
	if margin >= 0:
		style.set_content_margin_all(margin)
	return style


## Tema global com caixas pixeladas (botões, painéis, listas, campos). null = tema padrão.
static func theme() -> Theme:
	if not Settings.pixel_art:
		return null
	var t := Theme.new()
	var edge := Color(0.35, 0.35, 0.42)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, _padded(box(Color(0.17, 0.17, 0.21), edge, 3, 6)))
		t.set_stylebox("hover", type, _padded(box(Color(0.23, 0.23, 0.29), Color(0.55, 0.55, 0.65), 3, 6)))
		t.set_stylebox("pressed", type, _padded(box(Color(0.11, 0.11, 0.14), edge, 3, 6)))
		t.set_stylebox("disabled", type, _padded(box(Color(0.14, 0.14, 0.17, 0.8), Color(0.25, 0.25, 0.3), 3, 6)))
		t.set_stylebox("focus", type, box(Color.TRANSPARENT, Color(1, 0.85, 0.4), 3, 6))
	for type in ["Panel", "PanelContainer", "PopupMenu", "TooltipPanel"]:
		t.set_stylebox("panel", type, box(Color(0.12, 0.12, 0.15), edge, 3, 9))
	t.set_stylebox("normal", "LineEdit", _padded(box(Color(0.1, 0.1, 0.13), edge, 3, 3)))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, Color(1, 0.85, 0.4), 3, 3))
	return t


static func _padded(style: StyleBox) -> StyleBox:
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


## Aplica (ou tira) o tema pixelado em todas as telas. Chamado na abertura e ao mudar a opção.
static func apply_theme(root: Window) -> void:
	root.theme = theme()


## Põe o filtro por cima de `view` e devolve a camada de rótulos, que chama
## `draw_labels(canvas)` a cada quadro (para a área desenhar textos nítidos nela).
## behind_children = true: o filtro fica ANTES dos filhos do view (pixela só o desenho
## dele; filhos como textos e botões continuam como estão).
static func attach(view: Control, draw_labels := Callable(), behind_children := false) -> Control:
	var copy := BackBufferCopy.new()             # cada área lê a tela já com o próprio desenho
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT   # por região falhava em áreas com rolagem
	view.add_child(copy)
	var overlay := Overlay.new()
	view.add_child(overlay)
	var labels := Labels.new()
	labels.draw_labels = draw_labels
	view.add_child(labels)
	if behind_children:
		view.move_child(copy, 0)
		view.move_child(overlay, 1)
		view.move_child(labels, 2)
	return labels


## Retângulo com o shader; acompanha as opções (liga/desliga, tamanho, paleta).
class Overlay extends ColorRect:
	var _key := ""

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		material = ShaderMaterial.new()
		material.shader = SHADER
		_sync()

	func _process(_delta: float) -> void:
		_sync()

	func _sync() -> void:
		var key := "%s:%s:%s:%s" % [Settings.pixel_art, Settings.pixel_size, Settings.pixel_palette, Settings.pixel_dither]
		if key == _key:
			return
		_key = key
		visible = Settings.pixel_art
		material.set_shader_parameter("pixel_size", float(Settings.pixel_size))
		material.set_shader_parameter("dither", Settings.pixel_dither)
		var colors := PackedVector3Array()
		for hex in PALETTES.get(Settings.pixel_palette, []):
			var c := Color(hex)
			colors.append(Vector3(c.r, c.g, c.b))
		material.set_shader_parameter("use_palette", not colors.is_empty())
		if not colors.is_empty():
			material.set_shader_parameter("palette", colors)
			material.set_shader_parameter("palette_size", colors.size())


## Camada de textos, por cima do filtro: redesenha todo quadro (poucos textos).
class Labels extends Control:
	var draw_labels := Callable()

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		if draw_labels.is_valid():
			draw_labels.call(self)
