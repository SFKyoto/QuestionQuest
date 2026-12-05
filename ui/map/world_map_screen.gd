extends Control
## Mapa global: escolher a próxima zona. Cada zona mostra o par de elementos
## e como termina (semiboss + tesouro ou chefe).

@onready var info: Label = %Info
@onready var map_slot: ScrollContainer = %MapSlot


var backpack_panel: BackpackPanel


func _ready() -> void:
	Sound.music("menu")
	var view := MapView.new().setup(Game.world, _describe_zone, Vector2(72, 84), 104.0, _level_label)
	view.node_chosen.connect(_on_zone_chosen)
	map_slot.add_child(view)
	_scroll_to.call_deferred(view)
	backpack_panel = BackpackPanel.add_to(self)
	backpack_panel.changed.connect(_update_info)
	PauseMenu.add_to(self)
	Game.save_run("world_map")               # ponto de retomada do Continuar
	_update_info()
	if not Game.floor_area.is_empty():       # recompensas no chão: lembra de guardar
		backpack_panel.open()


func _update_info() -> void:
	info.text = tr("ui.map.status") % [Game.player_hp, Game.max_hp(), Game.gold(),
		Game.world.path.size(), Game.ZONES_PER_RUN]


## Espera o layout terminar e rola até as zonas que dá para escolher.
func _scroll_to(view: MapView) -> void:
	await get_tree().process_frame
	map_slot.scroll_vertical = int(view.focus_y() - map_slot.size.y / 2.0)


## Nó de zona: par de elementos, como ela termina e a barra de dificuldade (nível).
func _describe_zone(zone: Dictionary) -> Dictionary:
	var end_color := "ff5a5a" if zone.end == "boss" else "ff9a3d"   # chefe / miniboss
	var theme := ZoneThemes.display(zone)                 # tema/subtema de zona (Normal: vazio)
	var lines := [MapView.elements_text(zone.elements)]
	var fixed: String = zone.get(zone.end + "_enemy", "")
	var end_text: String = tr("ui.map.end_" + zone.end)
	if fixed != "":                                       # chefe/semiboss fixo do subtema
		end_text = "%s: %s" % [tr("ui.map.end_" + zone.end + "_short"), Registry.display_name("enemies", fixed)]
	lines.append("[color=#%s]%s[/color]" % [end_color, end_text])
	var mult := ZoneThemes.difficulty(zone)
	if not is_equal_approx(mult, 1.0):
		lines.append(tr("ui.map.zone_difficulty") % roundi((mult - 1.0) * 100))
	var on_attack := ZoneThemes.on_attack(zone)
	if not on_attack.is_empty():
		lines.append(tr("ui.map.zone_on_attack") % ", ".join(on_attack.keys().map(
			func(id): return "%s %d" % [Status.display(id), on_attack[id]])))
	# só o símbolo do tema e os pontos dos elementos; o resto vai para a dica
	return {
		"icon": "zone",
		"compact": true,
		"image": ZoneThemes.icon(zone),
		"ring": ZoneThemes.color(zone),
		"tooltip": {"title": tr("ui.map.zone") % (zone.layer + 1) + ("  ·  " + theme if theme != "" else ""),
			"color": ZoneThemes.color(zone), "subtitle": tr("ui.map.level") % zone.level, "lines": lines},
		"text": "",
		"colors": zone.elements.map(func(e): return Elements.color(e)),
		"level": zone.level,
		"max_level": Game.ZONES_PER_RUN,
	}


## Régua da esquerda: "Nível N", do verde (fácil) ao vermelho (difícil).
func _level_label(layer: int) -> Array:
	return [tr("ui.map.level") % (layer + 1), MapNodeButton.difficulty_color(layer + 1, Game.ZONES_PER_RUN)]


func _on_zone_chosen(zone: Dictionary) -> void:
	if Game.choose_zone(zone):
		Sound.play("map_choose")
		get_tree().change_scene_to_file("res://ui/map/zone_map_screen.tscn")
