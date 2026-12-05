extends Control
## Recompensa da luta, no estilo Backpack Hero: as opções flutuam presas no lugar delas,
## ao lado da mochila. Arraste até `picks` para a mochila; tirar uma de lá (ou soltá-la
## fora) devolve para o lugar. Nada some até CONFIRMAR: o botão do painel primeiro
## confirma (as que sobraram somem) e só depois vira "Continuar".

var _panel: BackpackPanel


func _ready() -> void:
	Sound.music("menu")
	_panel = BackpackPanel.add_to(self)
	_panel.enable_offers("reward", tr("ui.reward.title"))
	_panel.before_close = func() -> bool:
		if Game.pending_reward.is_empty():
			return false                       # já confirmou: pode sair
		Game.confirm_rewards()
		Sound.play("reward_confirm")
		_update()
		return true                            # confirmou: fica aberto para ver o resultado
	_panel.changed.connect(_update)
	_panel.closed.connect(_finish)
	_panel.open()
	PauseMenu.add_to(self)
	_update()


func _update() -> void:
	var reward: Dictionary = Game.pending_reward
	if reward.is_empty():
		_panel.set_note(tr("ui.reward.done"))
		_panel.set_close_text(tr("ui.reward.continue"))
		return
	var taken: int = reward.get("taken", []).size()
	_panel.set_note(tr("ui.reward.pick") % [reward.picks, reward.options.size(), taken, reward.picks])
	_panel.set_close_text(tr("ui.reward.confirm") % [taken, reward.picks])


func _finish() -> void:
	Game.end_reward()
	var scene := "res://ui/map/zone_map_screen.tscn"
	if Game.next_after_node() == "world_map":
		scene = "res://ui/map/world_map_screen.tscn"
	get_tree().change_scene_to_file(scene)
