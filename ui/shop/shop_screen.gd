extends Control
## Loja no estilo Backpack Hero: a mochila aberta com o estoque flutuando, preso no
## lugar, com o preço de cada item (BackpackPanel.enable_offers("shop")).
##   comprar: arrastar da loja para a mochila (paga ao soltar; solto fora, volta) ou botão direito
##   vender: soltar um item seu na loja
##   serviços (botões ao lado): curativo, aumentar a mochila, tirar gema do socket
## "Sair da loja" (ou fechar a mochila) volta ao mapa. As regras ficam em Game e Shop.

var _panel: BackpackPanel


func _ready() -> void:
	Sound.music("menu")
	$Margin.visible = false                  # a lista antiga fica só como fundo da cena
	_panel = BackpackPanel.add_to(self)
	_panel.enable_offers("shop", tr("ui.shop.title_" + Game.shop_type()))
	_panel.set_close_text(tr("ui.shop.leave"))
	_panel.set_note(tr("ui.shop.how"))
	_panel.changed.connect(_refresh_services)
	_panel.closed.connect(func(): get_tree().change_scene_to_file("res://ui/map/zone_map_screen.tscn"))
	_panel.open()
	PauseMenu.add_to(self)
	Game.save_run()                          # o estoque sorteado agora fica no save (não dá para sortear de novo)
	_refresh_services()


## Botões de serviço, refeitos a cada mudança (o ouro e as gemas mudam).
func _refresh_services() -> void:
	var box := _panel.shop_services
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	box.add_child(_service(tr("ui.shop.heal") % [Shop.HEAL_AMOUNT, Shop.HEAL_PRICE],
		Game.gold() < Shop.HEAL_PRICE or Game.player_hp >= Game.max_hp(), func(): Game.buy_heal()))
	var price := Game.expansion_price()
	if price < 0:
		box.add_child(_service(tr("ui.shop.expand_max") % [Game.backpack.size.x, Game.backpack.size.y], true, func(): pass))
	else:
		var to := Game.backpack.size + Game.next_expansion()
		box.add_child(_service(tr("ui.shop.expand") % [to.x, to.y, price], Game.gold() < price, func():
			Game.buy_expansion()))
	var gem_price := Shop.gem_remove_price(Game.shop_type())
	for pair in Game.socketed_gems():
		box.add_child(_service(tr("ui.shop.remove_gem") % [pair.gem.display_name(), pair.item.display_name(), gem_price],
			Game.gold() < gem_price, func(): Game.shop_remove_gem(pair.item, pair.gem)))


func _service(text: String, disabled: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size = Vector2(288, 32)
	button.tooltip_text = text
	button.pressed.connect(func():
		action.call()
		_panel.open()                          # redesenha (mochila maior, ouro, gemas)
		_refresh_services())
	return button
