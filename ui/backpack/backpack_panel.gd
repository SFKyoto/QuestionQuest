class_name BackpackPanel
extends Control
## Popup da mochila, no estilo Backpack Hero: a lista de cartas do deck à esquerda, a
## mochila (grade) no meio e, à direita, o chão (itens soltos flutuando) e, se houver,
## as OFERTAS: a loja ou a escolha de recompensa. Qualquer tela ganha o popup (e um
## botão "Mochila") com:
##   BackpackPanel.add_to(self)          # editável
##   BackpackPanel.add_to(self, true)    # só consulta (batalha)
##
## Controles: arrastar, ou clicar para pegar e clicar para soltar · R: girar
## botão direito: manda o item para o outro lado (mochila <-> chão)
## na mochila, soltar sobre outro item troca de lugar; no chão, o item fica onde cair
## gema na mão: solte sobre um item com socket livre · moedas: soltar sobre moedas junta a pilha
## B ou Esc: fechar.
##
## Ofertas (enable_offers): ficam PRESAS no lugar delas (Item.home_pos). Só saem dali
## para a mochila; soltas em qualquer outro lugar, voltam voando.
##   loja ("shop"): preço sobre cada item; paga ao entrar na mochila; botão direito
##     compra e guarda; soltar um item SEU na loja vende.
##   escolha ("reward"): pegue até `picks` opções; a escolha só fecha com confirmação
##     (a tela usa before_close para o botão "Confirmar" não sair sem querer).

signal changed     # algo mudou de lugar (a tela pode atualizar o que mostra)
signal closed

const SCENE := "res://ui/backpack/backpack_panel.tscn"
const CELL := 64
const FLOAT_CELL := 48             # chão e ofertas: área livre, itens um pouco menores
const DECK_WIDTH := 190
const PICK_COLOR := Color(0.8, 0.55, 1.0)   # contorno dos itens que dá para escolher (gemas)

var read_only := false
var held: Item = null              # item "na mão"
var grab_cell := Vector2i.ZERO     # casa do formato por onde o item foi pego (na mochila)
var grab_offset := Vector2(0.5, 0.5)  # ponto exato do item que segue o mouse, em casas
## Chamado antes de fechar; se devolver true, o painel continua aberto (ex.: confirmar).
var before_close := Callable()

var _source                        # Backpack ou FloorArea de onde o item da mão saiu
var _source_pos                    # Vector2i (mochila) ou Vector2 (chão)
var _had_held := false           # havia item na mão na última mudança (som de soltar)
var _source_shape := {}          # Item.orientation() de antes de pegar
var _press_point := Vector2.ZERO
var _dragging := false

var bag_view: GridView
var floor_view: FloorView
var offer_view: FloorView = null   # loja ou escolha (enable_offers)
var offer_mode := ""               # "", "shop" ou "reward"
var shop_services := VBoxContainer.new()   # botões de serviço da loja (a tela preenche)
var tooltip: ItemTooltip

@onready var header: Label = %Header
@onready var bag_slot: Control = %BagSlot
@onready var floor_slot: Control = %FloorSlot
@onready var deck_label: Label = %DeckLabel
@onready var hint: Label = %Hint
@onready var close_button: Button = %CloseButton
@onready var ghost: Control = %Ghost
var _note := Label.new()           # aviso opcional acima das colunas (ex.: recompensa)
var _deck_title := Label.new()
var _deck_list := RichTextLabel.new()
var _offer_title := Label.new()
var _gem_pick := Callable()        # escolhendo de qual item tirar uma gema: Callable(item, gem)
var _note_before_pick := ""
var _gem_menu := PopupMenu.new()   # qual gema, quando o item tem mais de uma


## Cria o popup e o botão que abre ele no canto superior direito da tela.
static func add_to(screen: Control, only_view := false) -> BackpackPanel:
	var panel: BackpackPanel = load(SCENE).instantiate()
	panel.read_only = only_view
	var button := Button.new()
	button.text = TranslationServer.translate("ui.backpack.open")
	# preso no canto superior direito, crescendo para a esquerda
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.offset_left = -196
	button.offset_right = -16
	button.offset_top = 16
	button.offset_bottom = 52
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	screen.add_child(button)
	button.pressed.connect(panel.open)
	screen.add_child(panel)                  # último filho = desenhado por cima de tudo
	return panel


func _ready() -> void:
	visible = false
	bag_view = GridView.new().setup(Game.backpack, self, CELL)
	floor_view = FloorView.new().setup(Game.floor_area, self, FLOAT_CELL)
	bag_slot.add_child(bag_view)
	floor_slot.add_child(floor_view)
	_watch(bag_view)
	_watch(floor_view)
	tooltip = ItemTooltip.new()
	add_child(tooltip)
	add_child(_gem_menu)
	_note.visible = false
	_note.add_theme_font_size_override("font_size", 16)
	_note.add_theme_color_override("font_color", FloorView.REWARD_COLOR)
	header.add_sibling(_note)
	close_button.pressed.connect(close)
	ghost.draw.connect(_draw_ghost)
	hint.text = tr("ui.backpack.read_only") if read_only else tr("ui.backpack.hint")
	# lista de cartas do deck numa coluna à esquerda (no lugar do resumo antigo)
	deck_label.get_parent().visible = false
	var columns := bag_slot.get_parent().get_parent()
	var deck_column := VBoxContainer.new()
	_deck_title.add_theme_font_size_override("font_size", 16)
	deck_column.add_child(_deck_title)
	_deck_list.bbcode_enabled = true
	_deck_list.scroll_active = true
	_deck_list.custom_minimum_size = Vector2(DECK_WIDTH, 320)
	_deck_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_list.add_theme_font_size_override("normal_font_size", 14)
	deck_column.add_child(_deck_list)
	columns.add_child(deck_column)
	columns.move_child(deck_column, 0)


func _watch(view: Control) -> void:
	view.pressed.connect(_on_pressed)
	view.hovered.connect(func(item):
		if visible and held == null:
			_show_tooltip(item))


## Ofertas presas embaixo do chão: mode "shop" (Game.shop_area) ou "reward" (Game.offer_area).
func enable_offers(mode: String, title: String) -> void:
	offer_mode = mode
	var column := floor_slot.get_parent()
	_offer_title.text = title
	_offer_title.add_theme_font_size_override("font_size", 18)
	offer_view = FloorView.new().setup(_offer_area(), self, FLOAT_CELL)
	offer_view.anchored = true
	if mode == "shop":
		offer_view.price_of = Game.shop_price
	_watch(offer_view)
	column.add_child(_offer_title)
	column.add_child(offer_view)
	shop_services.add_theme_constant_override("separation", 6)
	column.add_child(shop_services)


func _offer_area() -> FloorArea:
	return Game.shop_area() if offer_mode == "shop" else Game.offer_area


func open() -> void:
	bag_view.container = Game.backpack          # mochila e chão são trocados na run nova
	floor_view.container = Game.floor_area      # e o chão, quando o jogador anda
	if offer_view:
		offer_view.container = _offer_area()
	_preview_key = ""
	tooltip.hide_tooltip()
	visible = true
	_refresh()


func close() -> void:
	cancel_gem_pick()
	if held:
		_return_held()
	if before_close.is_valid() and before_close.call():
		_refresh()
		return
	tooltip.hide_tooltip()
	visible = false
	closed.emit()


## Aviso em destaque acima das colunas ("" esconde).
func set_note(text: String) -> void:
	_note.text = text
	_note.visible = text != ""


func set_close_text(text: String) -> void:
	close_button.text = text


# ---------------------------------------------------------------- escolher gema

## Abre a mochila esperando o jogador clicar num item com gema (mochila ou chão). Os
## itens com gema ganham contorno; com mais de uma, um menu pergunta qual. Ao escolher,
## chama on_gem(item, gem). Botão direito, Esc ou chamar de novo cancela.
func pick_socketed_gem(note: String, on_gem: Callable) -> void:
	if is_picking_gem():
		cancel_gem_pick()
		return
	if not visible:
		open()
	if held:
		_return_held()
	_note_before_pick = _note.text
	_gem_pick = on_gem
	set_note(note)
	_redraw()
	changed.emit()                             # a tela troca o botão para "Cancelar"


func is_picking_gem() -> bool:
	return _gem_pick.is_valid()


func cancel_gem_pick() -> void:
	if not is_picking_gem():
		return
	_gem_pick = Callable()
	set_note(_note_before_pick)
	_redraw()
	changed.emit()


## O item entra na escolha de gema (as views desenham o contorno).
func is_gem_host(item: Item) -> bool:
	return is_picking_gem() and not item.gems.is_empty()


func _pick_gem_host(item: Item) -> void:
	var on_gem := _gem_pick
	cancel_gem_pick()
	if item.gems.size() == 1:
		on_gem.call(item, item.gems[0])
		return
	_gem_menu.clear()
	for i in item.gems.size():
		_gem_menu.add_item(item.gems[i].display_name(), i)
	for c in _gem_menu.id_pressed.get_connections():
		_gem_menu.id_pressed.disconnect(c.callable)
	_gem_menu.id_pressed.connect(func(i): on_gem.call(item, item.gems[i]), CONNECT_ONE_SHOT)
	_gem_menu.reset_size()
	_gem_menu.popup(Rect2i(Vector2i(get_global_mouse_position()), Vector2i.ZERO))


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_B:
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.keycode == KEY_ESCAPE and offer_mode == "":   # loja/recompensa: Esc é a pausa
		close()
		get_viewport().set_input_as_handled()
	elif visible and held and event.keycode == KEY_R and not held.is_gem():
		held.rotate()
		Sound.play("item_rotate")
		grab_cell = Vector2i.ZERO                # depois de girar, segura pelo canto
		grab_offset = Vector2(0.5, 0.5)
		_redraw()


## Soltar o botão depois de arrastar: larga onde o mouse estiver.
## Clique simples (soltar no mesmo lugar) mantém o item na mão para o modo clicar-e-clicar.
## Oferta solta fora de tudo volta voando para o lugar dela.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if is_picking_gem() and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel_gem_pick()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and held:
		_preview_held(event.global_position)
		_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if held and _dragging and event.global_position.distance_to(_press_point) > 6:
			var view := _view_at(event.global_position)
			if view:
				_drop(view, event.global_position)
			elif _is_offer(held):
				_fly_home(held)
				held = null
				_after_change()
		_dragging = false


func _on_pressed(view: Control, point: Vector2, button: int) -> void:
	if read_only:
		return
	if is_picking_gem():
		if button == MOUSE_BUTTON_RIGHT:
			cancel_gem_pick()
		elif button == MOUSE_BUTTON_LEFT:
			var item := _item_at(view, point) if view != offer_view else null
			if item and is_gem_host(item):
				_pick_gem_host(item)
			else:
				Sound.play("error")
		return
	if button == MOUSE_BUTTON_RIGHT:
		_send_to_other(view, point)
	elif button == MOUSE_BUTTON_LEFT:
		if held == null:
			if _pick_at(view, point):
				_press_point = point
				_dragging = true
		else:
			_drop(view, point)


# ---------------------------------------------------------------- pegar e soltar

func _item_at(view: Control, point: Vector2) -> Item:
	if view == bag_view:
		return Game.backpack.item_at(bag_view.cell_at_global(point))
	if view == offer_view:
		return _offer_area().item_at(offer_view.point_at_global(point))
	return Game.floor_area.item_at(floor_view.point_at_global(point))


## Oferta ainda não sua: item da loja não pago ou opção de escolha não confirmada.
func _is_offer(item: Item) -> bool:
	return item != null and offer_view != null and Game.is_offer(item)


func _pick_at(view: Control, point: Vector2) -> bool:
	var item := _item_at(view, point)
	if item == null:
		return false
	if view == offer_view:
		if offer_mode == "shop" and Game.gold() < Game.shop_price(item):
			_show_tooltip(item, tr("ui.shop.no_gold"))
			return false
		if offer_mode == "reward" and Game.picks_left() <= 0:
			_show_tooltip(item, tr("ui.reward.full"))
			return false
	_source_shape = item.orientation()
	if view == bag_view:
		grab_cell = bag_view.cell_at_global(point) - item.pos
		grab_offset = Vector2(grab_cell) + Vector2(0.5, 0.5)
		_source = Game.backpack
		_source_pos = item.pos
	else:
		var area_view: FloorView = view
		grab_offset = area_view.point_at_global(point) - item.floor_pos
		grab_cell = Vector2i(grab_offset.floor())
		_source = area_view.container
		_source_pos = item.floor_pos
	_source.remove(item)
	held = item
	Sound.play("item_pick")
	_show_tooltip(item)
	_after_change()
	return true


## Tenta largar o item da mão. Ordem: gema no socket, juntar pilha, e então
## na mochila: espaço livre ou troca com o único item que atrapalha;
## no chão: fica onde caiu (o chão não tem grade, sempre cabe).
## Oferta: só fica se entrar na mochila (aí paga/conta como escolha); senão volta voando.
func _drop(view: Control, point: Vector2) -> bool:
	if _is_offer(held):
		if view != bag_view:
			_fly_home(held)
			held = null
			_after_change()
			return true
	elif view == offer_view:
		return _drop_on_offers()
	if held.is_locked() and view != bag_view:
		Sound.play("error")
		_show_tooltip(held, tr("ui.item.locked_note"))
		return false
	var offered: Item = held if _is_offer(held) else null
	var target := _item_at(view, point)
	if held.is_gem() and target and not target.is_gem() and target.free_sockets() > 0:
		target.gems.append(held)
		held = null
	elif target and target.can_stack_with(held):
		Backpack.merge(held, target)
		if held.count <= 0:
			held = null
	elif view == floor_view:
		Game.floor_area.place(held, floor_view.point_at_global(point) - grab_offset)
		held = null
	else:
		var origin := bag_view.cell_at_global(point) - grab_cell
		if Game.backpack.place(held, origin):
			held = null
		else:
			var other := swap_target(Game.backpack, origin)
			if other == null:
				return false
			Game.backpack.remove(other)
			Game.backpack.place(held, origin)
			held = other                          # o item que estava ali vem para a mão
			grab_cell = Vector2i.ZERO
			grab_offset = Vector2(0.5, 0.5)
			_source = Game.backpack
			_source_pos = other.pos
			_source_shape = other.orientation()
	if offered and held != offered:
		_accept_offer(offered)
	_preview_key = ""
	_show_tooltip(held if held else _item_at(view, point))
	_after_change()
	return true


## A oferta entrou na mochila: na loja paga; na escolha conta como opção pega.
func _accept_offer(item: Item) -> void:
	if Game.is_reward_option(item):
		Game.take_option(item)
	elif Game.buy_item(item):
		Sound.play("buy")


## A oferta volta para o lugar dela, voando de onde estava.
func _fly_home(item: Item) -> void:
	var from := get_global_mouse_position() - grab_offset * FLOAT_CELL
	if item.home_orientation.is_empty():         # save antigo, sem o giro de origem
		item.set_orientation(_source_shape)
	if Game.is_reward_option(item):
		Game.return_option(item)
	else:
		Game.send_offer_home(_offer_area(), item)
	offer_view.fly(item, from)
	tooltip.hide_tooltip()


## Soltar um item SEU nas ofertas: na loja, vende; na escolha, não faz nada.
func _drop_on_offers() -> bool:
	if held.is_locked():
		Sound.play("error")
		_show_tooltip(held, tr("ui.item.locked_note"))
		return false
	if offer_mode != "shop" or not Game.sell_item(held):
		return false                              # continua na mão
	Sound.play("sell")
	held = null
	_preview_key = ""
	tooltip.hide_tooltip()
	_after_change()
	return true


## Se exatamente UM item atrapalha e, sem ele, o item da mão cabe: esse é o item da troca.
func swap_target(grid: Backpack, origin: Vector2i) -> Item:
	var blocking := []
	for offset in held.shape:
		var other := grid.item_at(origin + offset)
		if other and not other in blocking:
			blocking.append(other)
	if blocking.size() != 1:
		return null
	var other: Item = blocking[0]
	grid.remove(other)
	var ok := grid.fits(held, origin)
	grid.items.append(other)
	return other if ok else null


## Botão direito: o item vai para o outro lado (mochila <-> chão), se couber.
## Numa oferta: pega e guarda sozinho (loja: compra). Numa opção já na mochila: devolve.
func _send_to_other(view: Control, point: Vector2) -> void:
	if held and _is_offer(held):
		_fly_home(held)
		held = null
		_after_change()
		return
	var item := held if held else _item_at(view, point)
	if item == null:
		return
	if item.is_locked():
		Sound.play("error")
		_show_tooltip(item, tr("ui.item.locked_note"))
		return
	if view == offer_view and held == null:
		_take_offer_directly(item)
		return
	if held == null and _is_offer(item):         # opção pega, ainda não confirmada
		_source_shape = item.orientation()
		grab_offset = Vector2(0.5, 0.5)
		_fly_home(item)
		_after_change()
		return
	var from_bag: bool = (_source == Game.backpack) if held else (view == bag_view)
	if not held:
		(Game.backpack if from_bag else Game.floor_area).remove(item)
	if from_bag:
		Game.drop_to_floor(item)
	elif not Game.backpack.auto_place(item):
		if held:
			return                                  # não coube: continua na mão
		Game.floor_area.place(item, item.floor_pos) # não coube: volta para onde estava
		return
	held = null
	_after_change()
	_show_tooltip(_item_at(view, point))


func _take_offer_directly(item: Item) -> void:
	if offer_mode == "shop":
		if Game.gold() < Game.shop_price(item):
			_show_tooltip(item, tr("ui.shop.no_gold"))
			return
	elif Game.picks_left() <= 0:
		_show_tooltip(item, tr("ui.reward.full"))
		return
	_offer_area().remove(item)
	if not Game.backpack.auto_place(item):
		Game.send_offer_home(_offer_area(), item)
		_show_tooltip(item, tr("ui.reward.no_room"))
		return
	_accept_offer(item)
	_after_change()
	_show_tooltip(_item_at(offer_view, get_global_mouse_position()))


## Devolve o item da mão para onde ele estava (oferta: para o lugar dela).
func _return_held() -> void:
	if _is_offer(held) and _source != Game.backpack:
		_fly_home(held)
		held = null
		_after_change()
		return
	held.set_orientation(_source_shape)
	if _source == Game.backpack:
		if not Game.backpack.place(held, _source_pos):
			Game.drop_to_floor(held)
	elif _source == Game.floor_area:
		Game.floor_area.place(held, _source_pos)
	else:
		_source.place(held, _source_pos)
	held = null
	_after_change()


# ---------------------------------------------------------------- tooltip

## Tooltip de um item. Na mochila ela mostra os valores reais naquela posição
## (bônus dos vizinhos); no chão, os valores do item sozinho.
func _show_tooltip(item: Item, note := "") -> void:
	if item == null:
		tooltip.hide_tooltip()
		return
	var bag: Backpack = Game.backpack if item in Game.backpack.items else null
	if note == "" and offer_mode == "shop" and Game.shop_price(item) >= 0:
		note = tr("ui.shop.price") % Game.shop_price(item)
	elif note == "" and Game.is_reward_option(item) and not item in Game.backpack.items:
		note = tr("ui.reward.option")
	tooltip.show_data(item.tooltip(bag), note)


## Segurando um item sobre a mochila: tooltip de como ele ficaria ali.
var _preview_key := ""
func _preview_held(global_point: Vector2) -> void:
	var cell := bag_view.cell_at_global(global_point)
	var key := "%s:%s:%s:%s" % [_view_at(global_point), bag_view.has_global_point(global_point), cell, held.shape]
	if key == _preview_key:
		return
	_preview_key = key
	var origin := cell - grab_cell
	if not bag_view.has_global_point(global_point):
		if _is_offer(held):
			tooltip.show_data(held.tooltip(null), tr("ui.offer.goes_back"))
		elif offer_mode == "shop" and offer_view.has_global_point(global_point):
			tooltip.show_data(held.tooltip(null), tr("ui.shop.sell_hint") % Shop.sell_price(held))
		else:
			tooltip.show_data(held.tooltip(null))
		return
	if Game.backpack.fits(held, origin):
		var old_pos := held.pos
		Game.backpack.place(held, origin)        # coloca de mentira só para calcular
		var data := held.tooltip(Game.backpack)
		Game.backpack.remove(held)
		held.pos = old_pos
		tooltip.show_data(data, tr("ui.backpack.preview"))
	else:
		tooltip.show_data(held.tooltip(null))


func _process(_delta: float) -> void:
	if not visible:
		if tooltip and tooltip.visible:
			tooltip.hide_tooltip()
		return
	if held == null and tooltip and tooltip.visible:
		var mouse := get_global_mouse_position()
		var view := _view_at(mouse)
		if view == null or _item_at(view, mouse) == null:
			tooltip.hide_tooltip()


func _view_at(global_point: Vector2) -> Control:
	for view in [bag_view, floor_view, offer_view]:
		if view and view.has_global_point(global_point):
			return view
	return null


# ---------------------------------------------------------------- tela

func _after_change() -> void:
	# só com a mão vazia: pegar um item e soltar no mesmo lugar não mexe na vida
	if held == null and _had_held:
		Sound.play("item_drop")
	_had_held = held != null
	if held == null:
		Game.sync_max_hp()
		Game.claim_rewards()                    # acerta as opções pegas com a mochila
	changed.emit()
	_refresh()


func _refresh() -> void:
	header.text = tr("ui.backpack.header") % [
		Game.player_hp, Game.max_hp(), Game.armor(), Game.max_combo(), Game.gold(),
		Game.zone_number(), Game.ZONES_PER_RUN, Game.floor_number(), Game.ZONE_FLOORS]
	_refresh_deck()
	bag_view.refresh_size()                     # a mochila pode crescer (loja)
	floor_view.refresh_size()
	if offer_view:
		offer_view.container = _offer_area()
		offer_view.refresh_size()
	_redraw()


## Lista das cartas do deck, agrupadas (nome ×N) na cor do elemento.
func _refresh_deck() -> void:
	var deck := Deck.build(Game.backpack)
	_deck_title.text = tr("ui.backpack.deck_title") % deck.size()
	var counts := {}
	var order := []
	for card in deck:
		if not counts.has(card.id):
			order.append(card)
		counts[card.id] = counts.get(card.id, 0) + 1
	order.sort_custom(func(a, b): return Elements.ALL.find(a.element) < Elements.ALL.find(b.element))
	var lines := []
	for card in order:
		var line := "[color=#%s]%s[/color]" % [Elements.color(card.element).to_html(false),
			Registry.display_name("cards", card.id)]
		if counts[card.id] > 1:
			line += " ×%d" % counts[card.id]
		lines.append(line)
	_deck_list.text = "\n".join(lines)


func _redraw() -> void:
	bag_view.queue_redraw()
	floor_view.queue_redraw()
	if offer_view:
		offer_view.queue_redraw()
	ghost.queue_redraw()


## O item da mão seguindo o mouse quando ele não está sobre a mochila nem o chão.
func _draw_ghost() -> void:
	var mouse := get_global_mouse_position()
	if held == null or _view_at(mouse) != null:
		return
	var at := ghost.get_local_mouse_position() - grab_offset * CELL
	ItemArt.draw(ghost, held, at, CELL, true, 0.8)
	ItemArt.draw_labels(ghost, held, at, CELL, 0.8)
