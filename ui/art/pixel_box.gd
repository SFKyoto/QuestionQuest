class_name PixelBox
extends StyleBox
## Caixa (painel, botão, carta...) desenhada em BLOCOS de `pixel` px, para a arte pixelada:
## cantos em degraus e borda com espessura inteira de blocos. Usada no lugar do
## StyleBoxFlat quando Settings.pixel_art está ligado (ver PixelArt.box e PixelArt.theme).
## O texto dos controles continua sendo desenhado pela fonte normal, nítido.

var bg := Color(0.13, 0.13, 0.17)
var border := Color.TRANSPARENT
var border_blocks := 0          # espessura da borda, em blocos
var radius_blocks := 0          # raio dos cantos, em blocos
var pixel := 3


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var outer := Rect2(rect.position.round(), rect.size.round())
	var has_border := border_blocks > 0 and border.a > 0.0
	var inner := outer.grow(-border_blocks * pixel) if has_border else outer
	var inner_k := maxi(radius_blocks - border_blocks, 0) if has_border else radius_blocks
	if bg.a > 0.0:
		_fill(to_canvas_item, inner, inner_k, bg)
	if has_border:
		_ring(to_canvas_item, outer, radius_blocks, inner, inner_k)


## Quanto a linha `row` (em blocos, de cima) de um retângulo com cantos de `k` blocos
## entra para dentro, em px.
func _inset(rows: int, k: int, row: int) -> float:
	var from_edge := mini(row, rows - 1 - row)
	if from_edge >= k:
		return 0.0
	var d := float(k - from_edge) - 0.5
	return roundf(float(k) - sqrt(maxf(0.0, float(k * k) - d * d))) * pixel


func _rows(r: Rect2) -> int:
	return int(ceil(r.size.y / pixel))


func _clamp_k(r: Rect2, k: int) -> int:
	return mini(k, int(minf(r.size.x, r.size.y) / (2 * pixel)))


## Preenchimento com cantos em degraus.
func _fill(ci: RID, r: Rect2, k: int, color: Color) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	k = _clamp_k(r, k)
	var rows := _rows(r)
	for i in rows:
		var y := r.position.y + i * pixel
		var h := minf(pixel, r.end.y - y)
		var dx := _inset(rows, k, i)
		if r.size.x - 2.0 * dx > 0:
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + dx, y, r.size.x - 2.0 * dx, h), color)


## Só a borda: em cada linha, o que está entre o contorno de fora e o de dentro.
func _ring(ci: RID, outer: Rect2, k: int, inner: Rect2, inner_k: int) -> void:
	k = _clamp_k(outer, k)
	inner_k = _clamp_k(inner, inner_k)
	var rows := _rows(outer)
	var inner_rows := _rows(inner) if inner.size.y > 0 and inner.size.x > 0 else 0
	var first_inner := int(roundf((inner.position.y - outer.position.y) / pixel))
	for i in rows:
		var y := outer.position.y + i * pixel
		var h := minf(pixel, outer.end.y - y)
		var ox := outer.position.x + _inset(rows, k, i)
		var ow := outer.end.x - _inset(rows, k, i) - ox
		if ow <= 0:
			continue
		var j := i - first_inner
		if j < 0 or j >= inner_rows:
			RenderingServer.canvas_item_add_rect(ci, Rect2(ox, y, ow, h), border)
			continue
		var ix := inner.position.x + _inset(inner_rows, inner_k, j)
		var iend := inner.end.x - _inset(inner_rows, inner_k, j)
		if ix > ox:
			RenderingServer.canvas_item_add_rect(ci, Rect2(ox, y, ix - ox, h), border)
		if ox + ow > iend:
			RenderingServer.canvas_item_add_rect(ci, Rect2(iend, y, ox + ow - iend, h), border)
