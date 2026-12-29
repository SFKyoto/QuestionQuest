extends Control
## Estatísticas (item do TODO): duas abas.
##   Esta run  -> Game.run_stats e o andamento (na pausa) ou a run salva (no menu principal)
##   Jogador   -> Profile: runs, vitórias, lutas e os mesmos números somados de todas as runs
## Em cada aba: resumo e uma tabela por elemento (cartas, perguntas, acertos, dano, por turno).
## Os contadores vêm da Battle (Game.count); ver Game.run_stats para as chaves.
##
## Também abre DENTRO da pausa (embedded = true): "Voltar" e Esc só fecham (sinal closed).

signal closed

var embedded := false

var _tabs := TabContainer.new()


func _ready() -> void:
	if not embedded:
		Sound.music("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.09, 0.94) if embedded else Color(0, 0, 0, 0)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = tr("ui.stats.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	column.add_child(title)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tabs)
	var back := Button.new()
	back.text = tr("ui.stats.back")
	back.custom_minimum_size = Vector2(240, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_go_back)
	column.add_child(back)

	var run := _run_source()
	if not run.is_empty():
		_add_tab(tr("ui.stats.tab_run"), _run_rows(run), run.stats)
	_add_tab(tr("ui.stats.tab_player"), _player_rows(), Profile.all_stats())
	back.grab_focus()


## De onde vem a aba da run: a run em andamento (pausa) ou a run salva (menu). {} = sem run.
func _run_source() -> Dictionary:
	if embedded:
		return {"stats": Game.run_stats, "build": Game.build_id, "fights": Game.fights_won,
			"zone": Game.zone_number(), "floor": Game.floor_number() if Game.zone_map else 0,
			"heat": Game.heat()}
	var saved := RunSave.load_data()
	if saved.is_empty():
		return {}
	var path: Array = saved.get("world", {}).get("path", [])
	var zone_path: Array = saved.get("zone_map", {}).get("path", [])
	var saved_pact: Variant = saved.get("pact", {})
	var heat := Pact.total_heat(saved_pact) if saved_pact is Dictionary else 0
	return {"stats": saved.get("stats", {}), "build": saved.get("build_id", ""),
		"fights": int(saved.get("fights_won", 0)), "zone": path.size(), "floor": zone_path.size(),
		"heat": heat}


func _run_rows(run: Dictionary) -> Array:
	var build: String = Registry.display_name("builds", run.build) if run.build != "" else "-"
	var where: String = tr("ui.stats.where") % [run.zone, Game.ZONES_PER_RUN, run.floor, Game.ZONE_FLOORS]
	var rows := [[tr("ui.stats.build"), build], [tr("ui.stats.reached"), where],
		[tr("ui.stats.fights"), str(run.fights)]]
	if int(run.get("heat", 0)) > 0:
		rows.append([tr("ui.stats.heat"), "☠ %d" % int(run.heat)])
	return rows


func _player_rows() -> Array:
	var p := Profile.all_stats()
	var get_n := func(k): return str(int(p.get(k, 0)))
	var best_heat := int(p.get("best_heat", 0))
	return [
		[tr("ui.stats.runs_started"), get_n.call("runs_started")],
		[tr("ui.stats.runs_finished"), get_n.call("runs")],
		[tr("ui.stats.wins"), get_n.call("wins")],
		[tr("ui.stats.best_zone"), get_n.call("best_zone")],
		[tr("ui.stats.best_heat"), "☠ %d" % best_heat if best_heat > 0 else "-"],
		[tr("ui.stats.fights"), get_n.call("fights")],
		[tr("ui.stats.elites"), get_n.call("elites")],
		[tr("ui.stats.minibosses"), get_n.call("minibosses")],
		[tr("ui.stats.bosses"), get_n.call("bosses")],
	]


## Uma aba: as linhas próprias, o resumo de combate e a tabela por elemento.
func _add_tab(title: String, rows: Array, stats: Dictionary) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var n := func(k: String) -> int: return int(stats.get(k, 0))
	var questions: int = n.call("questions")
	var dot: int = n.call("dot")
	rows = rows + [
		[tr("ui.stats.questions"), tr("ui.stats.answers") % [questions, n.call("correct"), _pct(n.call("correct"), questions)]],
		[tr("ui.stats.cards"), str(n.call("cards"))],
		[tr("ui.stats.damage_dealt"), tr("ui.stats.with_dot") % [n.call("damage_dealt"), dot]],
		[tr("ui.stats.damage_taken"), str(n.call("damage_taken"))],
		[tr("ui.stats.block"), tr("ui.stats.block_value") % [n.call("block_gained"), n.call("block_used")]],
	]
	var summary := GridContainer.new()
	summary.columns = 2
	summary.add_theme_constant_override("h_separation", 32)
	summary.add_theme_constant_override("v_separation", 6)
	for r in rows:
		summary.add_child(_label(r[0], Color(0.72, 0.72, 0.8)))
		summary.add_child(_label(r[1]))
	box.add_child(summary)
	box.add_child(_element_table(stats))


## Elemento | Cartas | Perguntas | Acertos | Dano (cartas) | Por turno. Fusões só têm "por turno".
func _element_table(stats: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 6)
	for key in ["element", "cards", "questions", "correct", "damage", "dot"]:
		grid.add_child(_label(tr("ui.stats.col_" + key), Color(0.72, 0.72, 0.8)))
	var n := func(k: String) -> int: return int(stats.get(k, 0))
	for e in Elements.ALL:
		var q: int = n.call("questions:" + e)
		grid.add_child(_label(Elements.display(e), Elements.color(e)))
		grid.add_child(_label(str(n.call("cards:" + e))))
		grid.add_child(_label(str(q)))
		grid.add_child(_label(_pct(n.call("correct:" + e), q)))
		grid.add_child(_label(str(n.call("damage_dealt:" + e))))
		grid.add_child(_label(str(n.call("dot:" + e))))
	grid.add_child(_label(tr("ui.stats.fusions"), Color(0.85, 0.7, 1.0)))
	for i in 4:
		grid.add_child(_label("-", Color(0.5, 0.5, 0.56)))
	grid.add_child(_label(str(n.call("dot:fusion"))))
	return grid


static func _pct(part: int, whole: int) -> String:
	return "-" if whole <= 0 else "%d%%" % roundi(100.0 * part / whole)


static func _label(text: String, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", 17)
	return l


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _go_back() -> void:
	if embedded:
		closed.emit()
		queue_free()
		return
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")
