extends Control
## Escolha da build inicial (builds.json), antes da run. Builds bloqueadas aparecem
## esmaecidas com o que falta para liberar (Profile). Clicar seleciona; "Começar" inicia.

const CARD_HEIGHT := 330.0
const GAP := 14

var _card_w := 240.0

var _selected := ""
var _pact := {}
var _cards := {}               # id -> PanelContainer
var _pact_button: Button
var _pact_panel: PactPanel
var _start: Button


func _ready() -> void:
	Sound.music("menu")
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	var title := Label.new()
	title.text = tr("ui.builds.title")
	title.add_theme_font_size_override("font_size", 32)
	root.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	scroll.add_child(row)
	var builds := Registry.all("builds")
	# os cards dividem a largura da tela (sem rolar, enquanto couberem)
	_card_w = clampf((get_viewport_rect().size.x - 64.0 - GAP * (builds.size() - 1)) / maxi(builds.size(), 1), 200.0, 280.0)
	for b in builds:
		row.add_child(_card(b))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	root.add_child(buttons)
	var back := Button.new()
	back.text = tr("ui.builds.back")
	back.custom_minimum_size = Vector2(160, 48)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn"))
	buttons.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	_pact_button = Button.new()
	_pact_button.custom_minimum_size = Vector2(180, 48)
	_pact_button.pressed.connect(func(): _pact_panel.open(_pact))
	buttons.add_child(_pact_button)
	_start = Button.new()
	_start.text = tr("ui.builds.start")
	_start.custom_minimum_size = Vector2(220, 48)
	_start.pressed.connect(_on_start)
	buttons.add_child(_start)

	_pact_panel = PactPanel.new()
	_pact_panel.changed.connect(func(p):
		_pact = p
		_update_pact_button())
	add_child(_pact_panel)
	_update_pact_button()

	var first := Game.default_build()
	_select(first.get("id", ""))


## Texto de um requisito: "Derrote Vilgax 1 vez (0/1)". Ordem: "text" do JSON;
## "kills:<inimigo>"; contador por elemento ("dot:wood"); contador simples (ui.unlock.<nome>).
static func unlock_text(c: Dictionary) -> String:
	var progress := " (%d/%d)" % [c.have, c.at_least]
	if c.has("text"):
		return TranslationServer.translate(c.text) + progress
	var base: String = c.stat.get_slice(":", 0)
	var rest: String = c.stat.substr(base.length() + 1)
	var tr_ := func(k): return TranslationServer.translate(k)
	if base == "kills":
		return tr_.call("ui.unlock.kills") % [Registry.display_name("enemies", rest), c.at_least] + progress
	if rest != "":
		var element: String = tr_.call("ui.stats.fusions") if rest == "fusion" else Elements.display(rest)
		return tr_.call("ui.unlock." + base + "_el") % [c.at_least, element] + progress
	return tr_.call("ui.unlock." + base) % c.at_least + progress


func _card(b: Dictionary) -> Control:
	var unlocked := Profile.is_unlocked(b)
	var color := Color.from_string(b.get("color", "#cfd3dc"), Color.WHITE)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(_card_w, CARD_HEIGHT)
	panel.modulate = Color.WHITE if unlocked else Color(1, 1, 1, 0.45)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var title_label := Label.new()
	title_label.text = Registry.display_name("builds", b.id)
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", color)
	box.add_child(title_label)
	var desc := Label.new()
	desc.text = Registry.text("builds", b.id, ".desc", "")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(_card_w - 40, 0)
	box.add_child(desc)

	var items := Label.new()
	var names: Array = b.get("items", []).map(func(id): return "• " + Registry.display_name("items", id))
	items.text = tr("ui.builds.items") + "\n" + "\n".join(names)
	items.add_theme_font_size_override("font_size", 14)
	box.add_child(items)
	if b.has("relic"):
		var relic := Label.new()
		relic.text = tr("ui.builds.relic") % Registry.display_name("items", b.relic)
		relic.add_theme_font_size_override("font_size", 14)
		relic.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
		box.add_child(relic)

	if not unlocked:
		var conds := Profile.conditions(b)
		var lines := [tr("ui.builds.locked") + (" " + tr("ui.unlock.any") if conds.any(func(c): return c.any) else "")]
		for c in conds:
			lines.append(("✔ " if c.done else "• ") + unlock_text(c))
		var lock := Label.new()
		lock.text = "\n".join(lines)
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
		box.add_child(lock)
	else:
		panel.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_select(b.id))
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cards[b.id] = panel
	return panel


func _select(id: String) -> void:
	_selected = id
	for bid in _cards:
		var style := PixelArt.box(Color(0.13, 0.13, 0.17),
			Color(1, 0.85, 0.4) if bid == id else Color(0.35, 0.35, 0.42), 3 if bid == id else 1, 8, 12)
		_cards[bid].add_theme_stylebox_override("panel", style)
	_start.disabled = id == ""


func _update_pact_button() -> void:
	var heat := Pact.total_heat(_pact)
	_pact_button.text = tr("ui.pact.button") % heat
	if heat > 0:
		_pact_button.add_theme_stylebox_override("normal", PixelArt.box(Color(0.24, 0.10, 0.11), Color("e05a5a"), 2, 6, 8))
		_pact_button.add_theme_stylebox_override("hover", PixelArt.box(Color(0.32, 0.13, 0.14), Color("ff8080"), 2, 6, 8))
		_pact_button.add_theme_color_override("font_color", Color("ffb3a7"))
	else:
		_pact_button.remove_theme_stylebox_override("normal")
		_pact_button.remove_theme_stylebox_override("hover")
		_pact_button.remove_theme_color_override("font_color")


func _on_start() -> void:
	Profile.add("runs_started")
	Game.new_run(_selected, _pact)
	get_tree().change_scene_to_file("res://ui/map/world_map_screen.tscn")
