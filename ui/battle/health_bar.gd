class_name HealthBar
extends Control
## Barra de vida com escudo (bloqueio). A parte vermelha desce suave; um "rastro" claro
## mostra por um instante quanto foi perdido. Com bloqueio, aparece um escudo azul
## com o valor à esquerda e a barra ganha borda azul.
##
## Prévia (arrastando uma carta sobre o alvo): o pedaço que a carta tiraria pisca em
## duas cores. Branco = sai mesmo errando; amarelo, atrás dele = sai só se acertar.

const PREVIEW_HIT := Color("ffd24a")    # perdido só no acerto
const PREVIEW_MISS := Color("ffffff")   # perdido também no erro

var hp := 0
var max_hp := 1
var block := 0
var _shown := 0.0                # vida desenhada (anima até hp)
var _trail := 0.0                # rastro do dano, desce depois
var _started := false
var _after_hit := -1             # vida depois do acerto / do erro (-1 = sem prévia)
var _after_miss := -1
var _pulse := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(170, 24)


func set_values(new_hp: int, new_max: int, new_block: int) -> void:
	max_hp = maxi(new_max, 1)
	block = new_block
	hp = clampi(new_hp, 0, max_hp)
	if not _started:                     # primeira vez: sem animação
		_started = true
		_shown = hp
		_trail = hp
		queue_redraw()
		return
	var tween := create_tween()
	tween.tween_method(_set_shown, _shown, float(hp), 0.25)
	tween.tween_method(_set_trail, maxf(_trail, _shown), float(hp), 0.45)
	queue_redraw()


## Mostra a prévia: vida que sobraria no acerto e no erro.
func set_preview(after_hit: int, after_miss: int) -> void:
	_after_hit = clampi(after_hit, 0, hp)
	_after_miss = clampi(maxi(after_miss, after_hit), 0, hp)
	_pulse = 0.0
	queue_redraw()


func clear_preview() -> void:
	if _after_hit < 0:
		return
	_after_hit = -1
	_after_miss = -1
	queue_redraw()


func _process(delta: float) -> void:
	if _after_hit >= 0:
		_pulse += delta
		queue_redraw()


func _set_shown(value: float) -> void:
	_shown = value
	queue_redraw()


func _set_trail(value: float) -> void:
	_trail = value
	queue_redraw()


func _draw() -> void:
	var shield_w := 30.0 if block > 0 else 0.0
	var bar := Rect2(shield_w + (4 if block > 0 else 0), 2, size.x - shield_w - (4 if block > 0 else 0), size.y - 4)
	draw_rect(bar, Color(0.18, 0.08, 0.08))
	draw_rect(Rect2(bar.position, Vector2(PixelArt.snap(bar.size.x * _trail / max_hp), bar.size.y)), Color(1, 0.85, 0.75, 0.8))
	draw_rect(Rect2(bar.position, Vector2(PixelArt.snap(bar.size.x * _shown / max_hp), bar.size.y)), Color("d9433b"))
	if _after_hit >= 0 and _after_hit < hp:
		var alpha := 0.55 + 0.45 * absf(sin(_pulse * 4.0))
		_draw_span(bar, _after_hit, _after_miss, Color(PREVIEW_HIT, alpha))
		_draw_span(bar, _after_miss, hp, Color(PREVIEW_MISS, alpha))
	draw_rect(bar, Color("5aa0ff") if block > 0 else Color(0, 0, 0, 0.6), false, PixelArt.line(2.0 if block > 0 else 1.0))
	var font := get_theme_default_font()
	var text_pos := Vector2(bar.position.x, bar.position.y + bar.size.y - 5)
	var text := "%d/%d" % [hp, max_hp]
	draw_string_outline(font, text_pos, text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 14, 4, Color(0, 0, 0, 0.85))
	draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 14, Color.WHITE)
	if block > 0:
		_draw_shield(Vector2(shield_w / 2.0, size.y / 2.0), font)


## Pedaço da barra entre duas vidas (from < to).
func _draw_span(bar: Rect2, from: int, to: int, color: Color) -> void:
	if to <= from:
		return
	var x0 := PixelArt.snap(bar.size.x * from / max_hp)
	var x1 := PixelArt.snap(bar.size.x * to / max_hp)
	draw_rect(Rect2(bar.position + Vector2(x0, 0), Vector2(x1 - x0, bar.size.y)), color)


## Escudo: polígono azul com o valor do bloqueio.
func _draw_shield(c: Vector2, font: Font) -> void:
	var w := 13.0
	var h := 14.0
	var points := PackedVector2Array([
		c + Vector2(-w, -h), c + Vector2(w, -h), c + Vector2(w, h * 0.2),
		c + Vector2(0, h), c + Vector2(-w, h * 0.2)])
	draw_colored_polygon(points, Color("3b7fe0"))
	draw_polyline(points + PackedVector2Array([points[0]]), Color("a9cbff"), 1.5, true)
	draw_string(font, c + Vector2(-w, 5), str(block), HORIZONTAL_ALIGNMENT_CENTER, w * 2, 13, Color.WHITE)
