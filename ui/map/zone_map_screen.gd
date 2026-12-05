extends Control
## Mapa da zona: escolher o próximo nó. Cada luta mostra os inimigos e o elemento
## de cada um; dá para abrir a mochila (botão ou B) e montar o deck antes de escolher.
## Escolher um nó anda uma casa: o que ficou no chão some.

## Tela de cada tipo de nó. Tipo novo de nó = uma linha aqui.
const SCENES := {
	"fight": "res://ui/battle/battle_screen.tscn",
	"elite": "res://ui/battle/battle_screen.tscn",
	"miniboss": "res://ui/battle/battle_screen.tscn",
	"boss": "res://ui/battle/battle_screen.tscn",
	"rest": "res://ui/rest/rest_screen.tscn",
	"shop": "res://ui/shop/shop_screen.tscn",
}
const KIND_COLORS := {"elite": "c77dff", "miniboss": "ff9a3d", "boss": "ff5a5a", "rest": "7fd6ff", "shop": "ffd75a"}
const MIN_DECK := 3

@onready var info: Label = %Info
@onready var map_slot: ScrollContainer = %MapSlot

var backpack_panel: BackpackPanel


func _ready() -> void:
	Sound.music("menu")
	var view := MapView.new().setup(Game.zone_map, _describe_node, Vector2(196, 70), 108.0, _floor_label)
	view.node_chosen.connect(_on_node_chosen)
	map_slot.add_child(view)
	_scroll_to.call_deferred(view)
	backpack_panel = BackpackPanel.add_to(self)
	backpack_panel.changed.connect(_update_info)
	PauseMenu.add_to(self)
	Game.save_run("zone_map")                # ponto de retomada do Continuar
	_update_info()
	if not Game.floor_area.is_empty():       # recompensas/compras no chão: lembra de guardar
		backpack_panel.open()


func _update_info() -> void:
	var zone := Game.current_zone()
	var where := MapView.elements_text(zone.elements, false)
	var theme := ZoneThemes.display(zone)
	if theme != "":
		where = "%s (%s)" % [theme, where]
	info.text = tr("ui.map.zone_info") % [
		Game.zone_number(), Game.ZONES_PER_RUN, where,
		Game.player_hp, Game.max_hp(), Game.gold()]
	# dificuldade: quanto os inimigos desta zona são mais fortes que os do nível 1 (com o tema)
	var power := Encounters.scale("fight", zone.level)    # ("scale" já é uma propriedade do Control)
	var mult := ZoneThemes.difficulty(zone)
	info.text += "\n" + tr("ui.map.level_info") % [zone.level, roundi((power.hp * mult - 1) * 100),
		roundi((power.damage * mult - 1) * 100)]
	var on_attack := ZoneThemes.on_attack(zone)
	if not on_attack.is_empty():
		info.text += " · " + tr("ui.map.zone_on_attack") % ", ".join(on_attack.keys().map(
			func(id): return "%s %d" % [Status.display(id), on_attack[id]]))


## Espera o layout terminar e rola até os nós que dá para escolher.
func _scroll_to(view: MapView) -> void:
	await get_tree().process_frame
	map_slot.scroll_vertical = int(view.focus_y() - map_slot.size.y / 2.0)


## Nó do mapa da zona: ícone do tipo, inimigos com a cor do elemento de cada um
## e, na faixa de cima, as cores dos elementos que vão aparecer.
func _describe_node(node: Dictionary) -> Dictionary:
	var lines := []
	var colors := []
	if node.kind != "fight":
		var label: String = tr("ui.map." + node.kind)
		if node.kind == "shop":
			label = tr("ui.map.shop_" + node.get("shop_type", "mixed"))
		lines.append("[b][color=#%s]%s[/color][/b]" % [KIND_COLORS.get(node.kind, "ffffff"), label])
	for id in node.encounter.get("enemies", []):
		var element: String = Registry.get_def("enemies", id).get("element", "")
		lines.append("[color=#%s]%s[/color]" % [
			Elements.color(element).to_html(false), Registry.display_name("enemies", id)])
		if not Elements.color(element) in colors:
			colors.append(Elements.color(element))
	return {"icon": node.kind, "text": "\n".join(lines), "colors": colors}


## Régua da esquerda: número do andar ("Fim" no último).
func _floor_label(layer: int) -> Array:
	var text := tr("ui.map.floor_end") if layer == Game.ZONE_FLOORS - 1 else tr("ui.map.floor") % (layer + 1)
	return [text, Color(0.6, 0.6, 0.68)]


func _on_node_chosen(node: Dictionary) -> void:
	# luta sem deck mínimo: abre a mochila em vez de andar
	if node.kind in Encounters.KINDS and Deck.build(Game.backpack).size() < MIN_DECK:
		info.text = tr("ui.map.need_deck") % MIN_DECK
		backpack_panel.open()
		return
	if Game.choose_node(node):
		Sound.play("map_choose")
		get_tree().change_scene_to_file(SCENES.get(node.kind, SCENES.fight))
