class_name MapNodeButton
extends Button
## Um nó do mapa, desenhado à mão: ícone do tipo à esquerda, faixa com as cores
## dos elementos em cima, texto (BBCode) à direita e, se houver, a barra de dificuldade.
## Nós que dá para escolher pulsam; passar o mouse aumenta um pouco o nó.
##
## info (vem do "describe" de quem usa o MapView):
##   icon       -> "fight", "elite", "miniboss", "boss", "rest", "shop" ou "zone"
##   text       -> texto em BBCode
##   colors     -> cores da faixa de cima (ex.: os elementos)
##   level      -> (opcional) nível 1..max_level, desenha a barra de dificuldade
##   max_level  -> (opcional) tamanho da barra
##   compact    -> (opcional) nó só com o símbolo e, embaixo, um ponto por cor de "colors"
##                 (zonas do mapa global); "image" = Texture2D do símbolo (sem ela, o
##                 círculo dividido nas cores) e "ring" = cor do contorno do símbolo
##   tooltip    -> (opcional) {title, color, subtitle, lines}: dica ao passar o mouse (MapView)

const ICON_COLORS := {
	"fight": Color("cfd3dc"), "elite": Color("c77dff"), "miniboss": Color("ff9a3d"), "boss": Color("ff5a5a"),
	"rest": Color("7fd6ff"), "shop": Color("ffd75a"), "zone": Color("cfd3dc"),
}
const COLOR_AVAILABLE := Color(1, 0.85, 0.4)
const COLOR_VISITED := Color(0.45, 0.85, 0.5)
const COLOR_IDLE := Color(0.35, 0.35, 0.42)
const ICON_SIZE := 40.0

var info: Dictionary = {}
var text_label: RichTextLabel      # o MapView move para cima do filtro de arte pixelada
var state := "locked"            # "available", "visited", "current" ou "locked"
var pulse := 0.0:                # 0..1, animado em loop nos nós disponíveis
	set(value):
		pulse = value
		queue_redraw()


func setup(node_info: Dictionary, node_state: String, node_size: Vector2) -> MapNodeButton:
	info = node_info
	state = node_state
	custom_minimum_size = node_size
	size = node_size
	focus_mode = Control.FOCUS_NONE
	disabled = state != "available"
	_apply_style()

	var compact: bool = info.get("compact", false)
	var label := RichTextLabel.new()
	label.visible = not compact
	label.bbcode_enabled = true
	label.text = info.get("text", "")
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE      # o clique passa para o botão
	label.add_theme_font_size_override("normal_font_size", 13)
	label.add_theme_font_size_override("bold_font_size", 13)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = ICON_SIZE + 14
	label.offset_right = -6
	label.offset_top = 6
	label.offset_bottom = -10 if info.has("level") else -4
	add_child(label)
	text_label = label

	if state == "locked":
		# escurece sem ficar transparente: as linhas do mapa continuam por trás do nó
		modulate = Color(0.55, 0.55, 0.6)
	if state == "available":
		var tween := create_tween().set_loops()
		tween.tween_property(self, "pulse", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		tween.tween_property(self, "pulse", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
		mouse_entered.connect(_grow.bind(1.07))
		mouse_exited.connect(_grow.bind(1.0))
	resized.connect(func(): pivot_offset = size / 2.0)
	return self


func _grow(target: float) -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE * target, 0.1)


func _apply_style() -> void:
	var border := COLOR_IDLE
	match state:
		"available": border = COLOR_AVAILABLE
		"visited", "current": border = COLOR_VISITED
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var style := PixelArt.box(Color(0.2, 0.2, 0.27) if style_name == "hover" else Color(0.13, 0.13, 0.17),
			border, 3 if state in ["available", "current"] else 1, 10)
		add_theme_stylebox_override(style_name, style)


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if state == "available":                         # brilho pulsando em volta
		var glow := Color(COLOR_AVAILABLE, 0.15 + 0.35 * pulse)
		draw_rect(r.grow(2 + 3 * pulse), glow, false, 2.0)

	var colors: Array = info.get("colors", [])     # faixa dos elementos
	if info.get("compact", false):
		_draw_compact(colors)
	elif not colors.is_empty():
		var w := (size.x - 20) / colors.size()
		for i in colors.size():
			draw_rect(Rect2(10 + i * w, 3, w, 4), colors[i])

	if info.get("compact", false):
		pass
	else:
		_draw_wide(colors)
	if state == "visited":                           # ✓ no canto
		var p := Vector2(size.x - 12, 12)
		draw_polyline(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(-1, 4), p + Vector2(6, -5)]),
			COLOR_VISITED, 2.5, true)


## Nó compacto: símbolo grande no meio e, embaixo, um ponto por elemento.
func _draw_compact(colors: Array) -> void:
	var dots_h := 16.0
	var radius := minf(size.x, size.y - dots_h) / 2.0 - 6.0
	var center := Vector2(size.x / 2.0, 6.0 + radius)
	var ring: Color = info.get("ring", Color("cfd3dc"))
	draw_circle(center, radius, Color(0.08, 0.08, 0.1))
	var tex: Texture2D = info.get("image")
	if tex != null:
		var s := radius * 1.5
		draw_texture_rect(tex, Rect2(center - Vector2(s, s) / 2.0, Vector2(s, s)), false)
	else:
		_pie(center, radius * 0.72, colors if not colors.is_empty() else [ring])
	draw_arc(center, radius, 0, TAU, 32, ring, 2.0, true)
	var n := colors.size()
	var gap := 13.0
	var start := size.x / 2.0 - gap * (n - 1) / 2.0
	for i in n:
		var p := Vector2(start + i * gap, size.y - 10.0)
		draw_circle(p, 6.0, Color(0, 0, 0, 0.75))
		draw_circle(p, 4.5, colors[i])


## Círculo dividido em fatias iguais, uma por cor.
func _pie(c: Vector2, radius: float, colors: Array) -> void:
	var n := colors.size()
	for i in n:
		var points := PackedVector2Array([c])
		var from := -PI / 2 + TAU * i / n
		for k in 17:
			var angle := from + TAU / n * k / 16.0
			points.append(c + Vector2(cos(angle), sin(angle)) * radius)
		draw_colored_polygon(points, colors[i])


## Nó largo: ícone do tipo à esquerda, texto à direita, barra de dificuldade embaixo.
func _draw_wide(colors: Array) -> void:
	var center := Vector2(8 + ICON_SIZE / 2.0, size.y / 2.0 - (3 if info.has("level") else 0))
	var kind: String = info.get("icon", "fight")
	var tint: Color = ICON_COLORS.get(kind, Color.WHITE)
	draw_circle(center, ICON_SIZE / 2.0, Color(0.08, 0.08, 0.1))
	draw_arc(center, ICON_SIZE / 2.0, 0, TAU, 32, tint, 2.0, true)
	_draw_icon(kind, center, ICON_SIZE * 0.3, tint, colors)

	if info.has("level"):                            # barra de dificuldade
		var max_level: int = info.get("max_level", 9)
		var level: int = info.level
		var seg := (size.x - 20) / max_level
		for i in max_level:
			var filled := i < level
			var c := difficulty_color(level, max_level) if filled else Color(0.25, 0.25, 0.3)
			draw_rect(Rect2(10 + i * seg + 1, size.y - 9, seg - 2, 4), c)


## Verde (fácil) -> amarelo -> vermelho (difícil).
static func difficulty_color(level: int, max_level: int) -> Color:
	var t := clampf(float(level - 1) / maxf(max_level - 1, 1), 0.0, 1.0)
	if t < 0.5:
		return Color("5fd35f").lerp(Color("f2d24b"), t * 2.0)
	return Color("f2d24b").lerp(Color("ff5a5a"), (t - 0.5) * 2.0)


## Ícones simples feitos com linhas e polígonos (não dependem de fonte com emoji).
func _draw_icon(kind: String, c: Vector2, s: float, tint: Color, colors: Array) -> void:
	match kind:
		"fight":                                     # duas espadas cruzadas
			for side in [-1.0, 1.0]:
				var a := c + Vector2(-s * side, s)
				var b := c + Vector2(s * side, -s)
				draw_line(a, b, tint, 3.0, true)
				var guard := a.lerp(b, 0.25)
				var perp := Vector2(s * 0.35, s * 0.35 * side)
				draw_line(guard - perp, guard + perp, tint, 2.5, true)
		"elite":                                     # losango com espada
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.15), c + Vector2(s * 0.95, 0),
				c + Vector2(0, s * 1.15), c + Vector2(-s * 0.95, 0)]), tint)
			draw_line(c + Vector2(0, -s * 0.6), c + Vector2(0, s * 0.6), Color("2a1838"), 3.0, true)
			draw_line(c + Vector2(-s * 0.35, s * 0.25), c + Vector2(s * 0.35, s * 0.25), Color("2a1838"), 2.5, true)
		"miniboss":                                  # estrela
			var points := PackedVector2Array()
			for i in 10:
				var radius := s * 1.15 if i % 2 == 0 else s * 0.5
				var angle := -PI / 2 + i * PI / 5
				points.append(c + Vector2(cos(angle), sin(angle)) * radius)
			draw_colored_polygon(points, tint)
		"boss":                                      # coroa
			var w := s * 1.2
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-w, s * 0.7), c + Vector2(-w, -s * 0.5), c + Vector2(-w * 0.5, 0),
				c + Vector2(0, -s * 0.9), c + Vector2(w * 0.5, 0), c + Vector2(w, -s * 0.5),
				c + Vector2(w, s * 0.7)]), tint)
		"rest":                                      # fogueira: chama + lenha
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s * 1.1), c + Vector2(s * 0.6, 0), c + Vector2(s * 0.4, s * 0.5),
				c + Vector2(-s * 0.4, s * 0.5), c + Vector2(-s * 0.6, 0)]), Color("ff9a3d"))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s * 0.4), c + Vector2(s * 0.3, s * 0.2), c + Vector2(0, s * 0.45),
				c + Vector2(-s * 0.3, s * 0.2)]), Color("ffe08a"))
			draw_line(c + Vector2(-s, s * 0.9), c + Vector2(s, s * 0.6), Color("9a6a3a"), 3.0, true)
			draw_line(c + Vector2(-s, s * 0.6), c + Vector2(s, s * 0.9), Color("9a6a3a"), 3.0, true)
		"shop":                                      # moeda
			draw_circle(c, s * 1.05, tint)
			draw_arc(c, s * 0.75, 0, TAU, 24, Color("b8922a"), 2.0, true)
			var font := get_theme_default_font()
			draw_string(font, c + Vector2(-s * 0.4, s * 0.45), "$", HORIZONTAL_ALIGNMENT_LEFT, -1,
				int(s * 1.4), Color("6b5210"))
		"zone":                                      # círculo dividido nas cores dos elementos
			_pie(c, s * 1.1, colors if not colors.is_empty() else [tint])
