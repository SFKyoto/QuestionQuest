extends Control
## PROTÓTIPO de arte pixelada em tempo real (não faz parte do jogo).
## A arte é desenhada normalmente, em 640×400, dentro de um SubViewport com
## `stretch_shrink` = N: ele renderiza em 1/N da resolução e amplia com pixels nítidos.
## Por cima, um shader troca cada cor pela mais próxima de uma paleta limitada.
## O texto da interface fica FORA do SubViewport e continua nítido.
## Rode a cena ui/prototype/pixel_demo.tscn (F6 no editor).

const STAGE_SIZE := Vector2(640, 400)
const SHADER := preload("res://ui/prototype/pixel_palette.gdshader")
## Paleta própria de 16 cores (escura, quente/fria, pensada para masmorra).
const PALETTES := {
	"Masmorra": ["1a1423", "2e2438", "4a3b5c", "6b5a7e", "9c8aa5", "d9cfd6", "f2ece4", "7a3e3e",
		"c25b4a", "f0a35b", "f5d77a", "6fa36b", "2f6b5a", "3b5a8c", "6fa3d6", "b08a5b"],
	"Floresta": ["101a14", "1e3024", "2f4a33", "4a6b3d", "7a9a4a", "b8c46b", "eee7b0", "5a3b2a",
		"8a5a3b", "c48a5a", "e8c08a", "3b4a6b", "5a7a9a", "9ab8c4", "c45a4a", "f2f2e8"],
}

var _container: SubViewportContainer
var _stage: Control
var _material: ShaderMaterial
var _shrink := 3
var _palette := "Masmorra"
var _info := Label.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.09, 0.11)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_container = SubViewportContainer.new()
	_container.position = Vector2(24, 24)
	_container.size = STAGE_SIZE
	_container.stretch = true
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_container.material = _material
	add_child(_container)
	var viewport := SubViewport.new()
	viewport.transparent_bg = false
	_container.add_child(viewport)
	_stage = PixelStage.new()
	_stage.size = STAGE_SIZE
	viewport.add_child(_stage)

	# interface fora do SubViewport: texto nítido
	var side := VBoxContainer.new()
	side.position = Vector2(STAGE_SIZE.x + 48, 24)
	side.custom_minimum_size = Vector2(300, 0)
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	var title := Label.new()
	title.text = "Protótipo: arte pixelada"
	title.add_theme_font_size_override("font_size", 22)
	side.add_child(title)
	for n in [1, 2, 3, 4]:
		side.add_child(_button("Pixel ×%d" % n, func(): _set_shrink(n)))
	for pal in PALETTES:
		side.add_child(_button("Paleta: " + pal, func(): _set_palette(pal)))
	side.add_child(_button("Sem paleta", func(): _set_palette("")))
	side.add_child(_button("Dithering liga/desliga", func():
		_material.set_shader_parameter("dither", not _material.get_shader_parameter("dither"))
		_update()))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(300, 0)
	side.add_child(_info)
	var sample := Label.new()
	sample.text = "Texto fora da arte (nítido):\nQual elemento o Fogo controla?\nA) Metal   B) Água   C) Madeira"
	sample.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sample.custom_minimum_size = Vector2(300, 0)
	side.add_child(sample)
	_set_palette(_palette)
	_set_shrink(_shrink)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b


func _set_shrink(n: int) -> void:
	_shrink = n
	_container.stretch_shrink = n
	_stage.scale = Vector2.ONE / n          # desenha em 640×400, renderiza em 640/n × 400/n
	_update()


func _set_palette(pal: String) -> void:
	_palette = pal
	_material.set_shader_parameter("use_palette", pal != "")
	if pal != "":
		var colors := PackedVector3Array()
		for hex in PALETTES[pal]:
			var c := Color(hex)
			colors.append(Vector3(c.r, c.g, c.b))
		_material.set_shader_parameter("palette", colors)
		_material.set_shader_parameter("palette_size", colors.size())
	_update()


func _update() -> void:
	_info.text = "Pixel ×%d · %s · dithering %s\nA arte é desenhada em 640×400 e renderizada em %d×%d." % [
		_shrink, ("paleta " + _palette) if _palette != "" else "sem paleta",
		"ligado" if _material.get_shader_parameter("dither") else "desligado",
		int(STAGE_SIZE.x / _shrink), int(STAGE_SIZE.y / _shrink)]


## O que vai DENTRO do SubViewport: fundo, itens reais da mochila (ItemArt) e ícones
## simples "grandes, com contorno", do jeito que dá para desenhar à mão.
class PixelStage extends Control:
	const OUTLINE := Color("1a1423")

	func _draw() -> void:
		# fundo: parede de masmorra
		draw_rect(Rect2(Vector2.ZERO, size), Color("2e2438"))
		for y in range(0, int(size.y), 40):
			for x in range(0, int(size.x), 80):
				var off := 40 if (y / 40) % 2 == 1 else 0
				draw_rect(Rect2(x + off - 40, y, 78, 38), Color("3b3048"))
		draw_rect(Rect2(0, 300, size.x, 100), Color("1f1828"))
		# itens reais, com a arte atual (blocos + nome)
		var ids := ["base:iron_sword", "base:bronze_shield", "base:fire_tome", "base:canteen"]
		var x := 20.0
		for id in ids:
			var item := ItemFactory.plain(id)
			if item:
				ItemArt.draw(self, item, Vector2(x, 20), 48)
				x += (ItemFactory_width(item) + 0.5) * 48
		# ícones simples: contorno grosso, 2-3 cores chapadas
		_sword(Vector2(120, 330))
		_shield(Vector2(240, 330))
		_potion(Vector2(360, 330))
		_flame(Vector2(480, 330))
		_slime(Vector2(560, 250))

	func ItemFactory_width(item: Item) -> float:
		var w := 0
		for c in item.shape:
			w = maxi(w, c.x + 1)
		return w

	func _poly(points: Array, color: Color) -> void:
		var packed := PackedVector2Array(points)
		draw_colored_polygon(packed, color)
		packed.append(points[0])
		draw_polyline(packed, OUTLINE, 6.0)

	func _sword(c: Vector2) -> void:
		_poly([c + Vector2(-8, -90), c + Vector2(8, -90), c + Vector2(8, -20), c + Vector2(-8, -20)], Color("d9cfd6"))
		_poly([c + Vector2(-30, -22), c + Vector2(30, -22), c + Vector2(30, -8), c + Vector2(-30, -8)], Color("b08a5b"))
		_poly([c + Vector2(-7, -8), c + Vector2(7, -8), c + Vector2(7, 30), c + Vector2(-7, 30)], Color("7a3e3e"))

	func _shield(c: Vector2) -> void:
		_poly([c + Vector2(-40, -70), c + Vector2(40, -70), c + Vector2(40, -10), c + Vector2(0, 30), c + Vector2(-40, -10)], Color("6fa3d6"))
		_poly([c + Vector2(-10, -60), c + Vector2(10, -60), c + Vector2(10, 10), c + Vector2(-10, 10)], Color("f5d77a"))

	func _potion(c: Vector2) -> void:
		_poly([c + Vector2(-10, -80), c + Vector2(10, -80), c + Vector2(10, -50), c + Vector2(-10, -50)], Color("9c8aa5"))
		_poly([c + Vector2(-35, -50), c + Vector2(35, -50), c + Vector2(35, 25), c + Vector2(-35, 25)], Color("c25b4a"))
		_poly([c + Vector2(-20, -40), c + Vector2(-8, -40), c + Vector2(-8, 0), c + Vector2(-20, 0)], Color("f2ece4"))

	func _flame(c: Vector2) -> void:
		_poly([c + Vector2(0, -90), c + Vector2(35, -20), c + Vector2(25, 25), c + Vector2(-25, 25), c + Vector2(-35, -20)], Color("f0a35b"))
		_poly([c + Vector2(0, -40), c + Vector2(15, 0), c + Vector2(0, 20), c + Vector2(-15, 0)], Color("f5d77a"))

	func _slime(c: Vector2) -> void:
		_poly([c + Vector2(-50, 40), c + Vector2(-45, 0), c + Vector2(-20, -30), c + Vector2(20, -30), c + Vector2(45, 0), c + Vector2(50, 40)], Color("6fa36b"))
		draw_circle(c + Vector2(-15, 0), 7, OUTLINE)
		draw_circle(c + Vector2(15, 0), 7, OUTLINE)
