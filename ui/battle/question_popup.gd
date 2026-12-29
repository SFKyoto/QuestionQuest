class_name QuestionPopup
extends Control
## Popup modal da pergunta. Uso:
##   popup.open(card, question)
##   var correct: bool = await popup.answered

signal answered(correct: bool)

var _pt_opened := 0                            # PLAYTEST

var _header: Label
var _question: Label
var _options: VBoxContainer
var _feedback: Label
var _continue: Button
var _correct := false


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
	var shift := QuestionBank.shift(card, question)      # fora do tier da carta: bônus ou penalidade
	if shift != 0:
		_header.text += " " + tr("ui.question.shift") % roundi(Battle.TIER_SHIFT_BONUS * shift * 100)
	var seen := QuestionStats.seen(question)
	_header.text += " · " + (tr("ui.question.new") if seen == 0 else
		tr("ui.question.history") % [QuestionStats.correct(question), seen])
	_header.add_theme_color_override("font_color", Elements.color(element))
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


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_B:
		get_viewport().set_input_as_handled()


func _on_option(index: int, question: Dictionary, chosen: Button) -> void:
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
