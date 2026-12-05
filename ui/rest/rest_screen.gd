extends Control
## Descanso: escolher UMA opção (curar, treinar ou tirar uma gema de um socket,
## que é destruída) e voltar ao mapa da zona. Tirar gema abre a mochila para escolher
## o item (e a gema, se ele tiver mais de uma).

@onready var info: Label = %Info
@onready var heal_button: Button = %HealButton
@onready var train_button: Button = %TrainButton


func _ready() -> void:
	Sound.music("menu")
	info.text = tr("ui.rest.info") % [Game.player_hp, Game.max_hp()]
	heal_button.text = tr("ui.rest.heal") % Game.rest_heal_amount()
	train_button.text = tr("ui.rest.train") % Game.REST_MAX_HP
	heal_button.pressed.connect(_choose.bind("heal"))
	train_button.pressed.connect(_choose.bind("train"))
	heal_button.grab_focus()
	var box := train_button.get_parent()
	var panel := BackpackPanel.add_to(self)
	if not Game.socketed_gems().is_empty():          # um botão só: o item (e a gema) se escolhe na mochila
		var button := Button.new()
		button.text = tr("ui.rest.remove_gem")
		button.pressed.connect(func():
			panel.pick_socketed_gem(tr("ui.gem.pick_note"), func(item: Item, gem: Item):
				Game.rest_remove_gem(item, gem)
				_leave()))
		box.add_child(button)
	PauseMenu.add_to(self)


func _choose(option: String) -> void:
	Game.rest(option)
	Sound.play("rest")
	_leave()


func _leave() -> void:
	get_tree().change_scene_to_file("res://ui/map/zone_map_screen.tscn")
