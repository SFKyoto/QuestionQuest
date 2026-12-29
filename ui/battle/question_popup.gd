class_name QuestionPopup
extends Control
## Popup modal da pergunta. Uso:
##   popup.open(card, question)
##   var correct: bool = await popup.answered

signal answered(correct: bool)

var _pt_opened := 0                            # PLAYTEST

var _header: Label
var _timer_box: HBoxContainer
var _timer_bar: ProgressBar
var _timer_label: Label
var _question: Label
var _options: VBoxContainer
var _feedback: Label
var _continue: Button
var _correct := false
var _answered := false
var _current_question := {}
var _time_limit := 0.0
var _time_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP        # bloqueia cliques no que está atrás
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", PixelArt.box(Color(0.12, 0.12, 0.16), Color(0.35, 0.35, 0.42), 3, 12, 24))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	_header = _label(box, 14)

	_timer_box = HBoxContainer.new()
	_timer_box.add_theme_constant_override("separation", 10)
	_timer_box.visible = false
	box.add_child(_timer_box)

	_timer_bar = ProgressBar.new()
	_timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_bar.custom_minimum_size = Vector2(0, 14)
	_timer_bar.show_percentage = false
	_timer_box.add_child(_timer_bar)

	_timer_label = Label.new()
	_timer_label.custom_minimum_size = Vector2(52, 0)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.add_theme_font_size_override("font_size", 14)
	_timer_box.add_child(_timer_label)

	_question = _label(box, 22)
	_options = VBoxContainer.new()
	box.add_child(_options)
	_feedback = _label(box, 18)
	_continue = Button.new()
	_continue.text = tr("ui.question.continue")
	_continue.pressed.connect(func():
		visible = false
		answered.emit(_correct))
	box.add_child(_continue)


## element = elemento da pergunta (carta multielemental: um dos dois; vazio = o da carta).
func open(card: Dictionary, question: Dictionary, element := "") -> void:
	move_to_front()
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner:
		focus_owner.release_focus()
	_pt_opened = Time.get_ticks_msec()             # PLAYTEST
	if element == "":
		element = card.element
	_header.text = "%s · %s · %s" % [
		Elements.display(element),
		QuestionBank.topic_name(Settings.allocation.get(element, "")),
		"★".repeat(QuestionBank.tier(question))]
	var shift := QuestionBank.shift(card, question, Pact.question_tier_bonus(Game.pact))      # fora do tier da carta: bônus ou penalidade
	if shift != 0:
		_header.text += " " + tr("ui.question.shift") % roundi(Battle.TIER_SHIFT_BONUS * shift * 100)
	var seen := QuestionStats.seen(question)
	_header.text += " · " + (tr("ui.question.new") if seen == 0 else
		tr("ui.question.history") % [QuestionStats.correct(question), seen])
	_header.add_theme_color_override("font_color", Elements.color(element))
	_current_question = question
	_answered = false
	_time_limit = Pact.question_time_limit(Game.pact)
	_time_left = _time_limit
	_timer_box.visible = _time_limit > 0.0
	if _timer_box.visible:
		_timer_bar.max_value = _time_limit
		_timer_bar.value = _time_left
		_update_timer_visual()
	_question.text = Registry.text("questions", question.id, "", question.question)
	_feedback.text = ""
	_continue.visible = false

	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	var order := range(question.options.size())
	order.shuffle()
	for i in order:
		var button := Button.new()
		button.text = Registry.text("questions", question.id, ".opt%d" % i, str(question.options[i]))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_on_option.bind(i, question, button))
		_options.add_child(button)
	visible = true


func _process(delta: float) -> void:
	if not visible or _answered or _time_limit <= 0.0:
		return
	_time_left = maxf(0.0, _time_left - delta)
	_timer_bar.value = _time_left
	_update_timer_visual()
	if _time_left <= 0.0:
		_on_timeout()


func _update_timer_visual() -> void:
	_timer_label.text = tr("ui.question.timer") % ceili(_time_left)
	var col := Color("7fe08a")
	if _time_left < 3.0:
		col = Color("ff5a5a")
	elif _time_left < 6.0:
		col = Color("ffbe4f")
	_timer_label.add_theme_color_override("font_color", col)
	_timer_bar.modulate = col


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_B:
		get_viewport().set_input_as_handled()


func _on_timeout() -> void:
	if _answered:
		return
	_answered = true
	Playtest.note_answer(Time.get_ticks_msec() - _pt_opened)   # PLAYTEST
	_correct = false
	for button in _options.get_children():
		button.disabled = true
	var right := int(_current_question.get("answer", 0))
	var opts: Array = _current_question.get("options", [])
	var right_text := Registry.text("questions", str(_current_question.get("id", "")), ".opt%d" % right,
		str(opts[right]) if right >= 0 and right < opts.size() else "")
	_feedback.text = tr("ui.question.timeout") % right_text
	_continue.visible = true
	_continue.grab_focus()


func _on_option(index: int, question: Dictionary, chosen: Button) -> void:
	if _answered:
		return
	_answered = true
	Playtest.note_answer(Time.get_ticks_msec() - _pt_opened)   # PLAYTEST: tempo até clicar
	var right := int(question.answer)
	_correct = index == right
	for button in _options.get_children():
		button.disabled = true
	chosen.modulate = Color(0.5, 1, 0.5) if _correct else Color(1, 0.5, 0.5)
	var right_text := Registry.text("questions", question.id, ".opt%d" % right, str(question.options[right]))
	_feedback.text = tr("ui.question.correct") if _correct else tr("ui.question.wrong") % right_text
	_continue.visible = true
	_continue.grab_focus()


func _label(box: Container, size: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	box.add_child(label)
	return label
