class_name ItemArt
extends RefCounted
## Desenho de um item. Duas partes, para a opção de arte pixelada (PixelArt):
##   draw         a ARTE: casas coloridas, sockets e ícone de vizinhos (pode ser pixelada)
##   draw_labels  os TEXTOS: nome e pilha (desenhados por cima, sempre nítidos)
## O mesmo desenho serve para a mochila (GridView), o chão (FloorView) e o item na mão.


## `origin` = canto de cima à esquerda do item, em pixels do `canvas`.
## `active` = false desenha o ícone de vizinhos em cinza (item desativado).
static func draw(canvas: CanvasItem, item: Item, origin: Vector2, cell: float, active := true, alpha := 1.0) -> void:
	var tex := item.texture()
	for offset in item.shape:
		var r := Rect2(origin + Vector2(offset) * cell, Vector2(cell, cell)).grow(-3)
		var fill := item.color().darkened(0.55) if tex != null else item.color()   # com imagem, só um fundo
		canvas.draw_rect(r, Color(fill, alpha * (0.6 if tex != null else 1.0)))
		canvas.draw_rect(r, Color(item.rarity_color(), alpha), false, PixelArt.line(2.0))
	if tex != null:
		_draw_image(canvas, item, tex, origin, cell, alpha)
	origin += Vector2(item.shape[0]) * cell          # ícones na primeira casa do formato
	var row := _row_width(item) * cell
	if item.uses_neighbors():
		_draw_neighbor_icon(canvas, origin + Vector2(row - 12, 12), active)
	for i in item.sockets:                           # ○ socket livre, ● gema
		var center := origin + Vector2(12 + i * 16, cell - 12)
		if i < item.gems.size():
			canvas.draw_circle(center, 6, item.gems[i].color())
		canvas.draw_arc(center, 6, 0, TAU, 16, Color.WHITE, 1.5)


## A imagem cobre o formato ORIGINAL do item (uma casa da imagem por casa do item) e gira
## junto com ele. Partes transparentes deixam ver o fundo das casas.
## Proporção diferente da do item: não estica; encaixa inteira e fica centralizada.
static func _draw_image(canvas: CanvasItem, item: Item, tex: Texture2D, origin: Vector2, cell: float, alpha: float) -> void:
	var base := Vector2(item.base_size()) * cell
	var now := base if item.turns % 2 == 0 else Vector2(base.y, base.x)
	var tex_size := tex.get_size()
	var fit := tex_size * minf(base.x / tex_size.x, base.y / tex_size.y)
	canvas.draw_set_transform(origin + now / 2.0, item.turns * PI / 2.0)
	canvas.draw_texture_rect(tex, Rect2(-fit / 2.0, fit), false, Color(1, 1, 1, alpha))
	canvas.draw_set_transform(Vector2.ZERO)


## Textos do item (nome e pilha), na primeira casa do formato.
## Item com imagem não mostra o nome (a imagem já diz o que é; o nome fica na tooltip).
static func draw_labels(canvas: CanvasItem, item: Item, origin: Vector2, cell: float, alpha := 1.0) -> void:
	var font: Font = (canvas as Control).get_theme_default_font() if canvas is Control else ThemeDB.fallback_font
	origin += Vector2(item.shape[0]) * cell
	if item.texture() != null:
		if item.max_stack() > 1:
			var s := 17 if cell >= 56 else 14
			canvas.draw_string_outline(font, origin + Vector2(5, cell - 7), "×%d" % item.count,
				HORIZONTAL_ALIGNMENT_LEFT, -1, s, 4, Color(0, 0, 0, alpha))
			canvas.draw_string(font, origin + Vector2(5, cell - 7), "×%d" % item.count,
				HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(1, 1, 1, alpha))
		return
	var name_width := _row_width(item) * cell - 10
	if item.uses_neighbors():
		name_width -= 14
	var size := 12 if cell >= 56 else 10
	canvas.draw_string(font, origin + Vector2(6, 6 + size), _fit(item.display_name(), font, size, name_width),
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, alpha))
	if item.max_stack() > 1:                         # quantidade da pilha (moedas)
		var count_size := 17 if cell >= 56 else 14
		canvas.draw_string(font, origin + Vector2(5, cell - 7), "×%d" % item.count,
			HORIZONTAL_ALIGNMENT_LEFT, -1, count_size, Color(0, 0, 0, alpha))


## Contorno em volta de cada casa do item (destaque de vizinho, opção de recompensa...).
static func outline(canvas: CanvasItem, item: Item, origin: Vector2, cell: float, color: Color, width := 3.0) -> void:
	for offset in item.shape:
		canvas.draw_rect(Rect2(origin + Vector2(offset) * cell, Vector2(cell, cell)).grow(-1), color, false, width)


## Ícone de "usa os vizinhos": um ponto com 4 setas curtas (as 4 direções da adjacência).
## Amarelo como o contorno dos vizinhos; cinza se o item estiver desativado.
static func _draw_neighbor_icon(canvas: CanvasItem, center: Vector2, active: bool) -> void:
	var color := Color(1, 0.85, 0.3) if active else Color(0.55, 0.55, 0.55)
	canvas.draw_circle(center, 8, Color(0, 0, 0, 0.55))
	canvas.draw_circle(center, 2.2, color)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var tip: Vector2 = center + dir * 6.5
		canvas.draw_line(center + dir * 3.5, tip, color, 1.5)
		var side: Vector2 = Vector2(-dir.y, dir.x) * 2.0
		canvas.draw_line(tip, tip - dir * 2.0 + side, color, 1.5)
		canvas.draw_line(tip, tip - dir * 2.0 - side, color, 1.5)


## Quantas casas seguidas à direita da primeira casa do item (onde cabe o nome).
static func _row_width(item: Item) -> int:
	var first: Vector2i = item.shape[0]
	var n := 1
	while (first + Vector2i(n, 0)) in item.shape:
		n += 1
	return n


## Corta o texto com "…" para caber na largura.
static func _fit(text: String, font: Font, font_size: int, width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	while text.length() > 1 and font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		text = text.left(-1)
	return text + "…"
