extends Control
## Loja no estilo Backpack Hero: a mochila aberta com o estoque flutuando, preso no
## lugar, com o preço de cada item (BackpackPanel.enable_offers("shop")).
##   comprar: arrastar da loja para a mochila (paga ao soltar; solto fora, volta) ou botão direito
##   vender: soltar um item seu na loja
##   serviços (botões ao lado): curativo, aumentar a mochila, tirar gema do socket (um botão
##     só: depois escolhe o item na mochila e, se ele tiver mais de uma, qual gema)
## "Sair da loja" (ou fechar a mochila) volta ao mapa. As regras ficam em Game e Shop.

var _panel: BackpackPanel
var _confirm_rob := ConfirmationDialog.new()


func _ready() -> void:
	if Game.is_shop_banned() and not Game.current_node().get("robbed", false):
		Game.start_shop_ambush()
		get_tree().change_scene_to_file("res://ui/battle/battle_screen.tscn")
		return
	Sound.music("menu")
	$Margin.visible = false                  # a lista antiga fica só como fundo da cena
	_panel = BackpackPanel.add_to(self)
	_panel.enable_offers("shop", tr("ui.shop.title_" + Game.shop_type()))
	_panel.set_close_text(tr("ui.shop.leave"))
	if Game.shop_services_blocked():
		_panel.set_note(tr("ui.shop.wanted_note") % roundi((Game.shop_price_mult() - 1.0) * 100))
	else:
		_panel.set_note(tr("ui.shop.how"))
	_panel.changed.connect(_refresh_services)
	_panel.closed.connect(func(): get_tree().change_scene_to_file("res://ui/map/zone_map_screen.tscn"))
	_panel.open()
	_confirm_rob.confirmed.connect(_do_rob)
	add_child(_confirm_rob)
	PauseMenu.add_to(self)
	Game.save_run()                          # o estoque sorteado agora fica no save (não dá para sortear de novo)
	_refresh_services()


## Botões de serviço, refeitos a cada mudança (o ouro e as gemas mudam).
func _refresh_services() -> void:
	var box := _panel.shop_services
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var blocked := Game.shop_services_blocked()
	var blocked_tip := tr("ui.shop.services_blocked") if blocked else ""
	box.add_child(_service(tr("ui.shop.heal") % [Shop.HEAL_AMOUNT, Shop.HEAL_PRICE],
		blocked or Game.gold() < Shop.HEAL_PRICE or Game.player_hp >= Game.max_hp(),
		func(): Game.buy_heal(), blocked_tip))
	var price := Game.expansion_price()
	if price < 0:
		box.add_child(_service(tr("ui.shop.expand_max") % [Game.backpack.size.x, Game.backpack.size.y],
			true, func(): pass, blocked_tip))
	else:
		var to := Game.backpack.size + Game.next_expansion()
		box.add_child(_service(tr("ui.shop.expand") % [to.x, to.y, price],
			blocked or Game.gold() < price, func(): Game.buy_expansion(), blocked_tip))
	var gem_price := Shop.gem_remove_price(Game.shop_type())
	var picking := _panel.is_picking_gem()
	var gem_text := tr("ui.gem.cancel_pick") if picking else tr("ui.shop.remove_gem") % gem_price
	box.add_child(_service(gem_text,
		blocked or (not picking and (Game.socketed_gems().is_empty() or Game.gold() < gem_price)),
		func(): _panel.pick_socketed_gem(tr("ui.gem.pick_note"), _remove_gem), blocked_tip))

	var has_stock := Game.shop_stock().any(func(e): return not e.sold)
	var has_deck := Deck.build(Game.backpack).size() >= 3
	var can_rob: bool = not Game.current_node().get("robbed", false) and has_stock and has_deck
	var rob_tip := tr("ui.shop.rob_need_deck") if (not has_deck and has_stock) else ""
	var rob_btn := Button.new()
	rob_btn.text = tr("ui.shop.rob_button")
	rob_btn.disabled = not can_rob
	rob_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	rob_btn.clip_text = true
	rob_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rob_btn.custom_minimum_size = Vector2(288, 32)
	rob_btn.tooltip_text = rob_tip if rob_tip != "" else rob_btn.text
	rob_btn.modulate = Color(1.0, 0.62, 0.62)
	rob_btn.pressed.connect(func():
		var confirm_key := "ui.shop.rob_confirm_ban" if Game.shops_robbed + 1 >= Game.SHOP_BAN_AT else "ui.shop.rob_confirm"
		_confirm_rob.dialog_text = tr(confirm_key)
		_confirm_rob.popup_centered())
	box.add_child(rob_btn)


func _do_rob() -> void:
	if Game.start_shop_robbery():
		get_tree().change_scene_to_file("res://ui/battle/battle_screen.tscn")


func _remove_gem(item: Item, gem: Item) -> void:
	if Game.shop_remove_gem(item, gem):
		Sound.play("buy")
	_panel.open()
	_refresh_services()


func _service(text: String, disabled: bool, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size = Vector2(288, 32)
	button.tooltip_text = tip if tip != "" else text
	button.pressed.connect(func():
		action.call()
		_panel.open()                          # redesenha (mochila maior, ouro, gemas)
		_refresh_services())
	return button
