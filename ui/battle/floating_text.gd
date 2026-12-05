class_name FloatingText
extends Label
## Número que sobe e some (dano, cura, bloqueio). Uso:
##   FloatingText.spawn(alvo, "-7", Color.RED)
## Fica por cima de tudo (top_level), então não é cortado pelo container do alvo.


static func spawn(target: Control, text: String, color: Color, index := 0) -> void:
	var label := FloatingText.new()
	label.text = text
	label.top_level = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	target.add_child(label)
	# vários números ao mesmo tempo: um embaixo do outro, centralizados no alvo
	label.reset_size()
	var start := target.global_position + Vector2((target.size.x - label.size.x) / 2.0,
		target.size.y * 0.5 + index * 30)
	label.global_position = start
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position:y", start.y - 60, 1.0).set_ease(Tween.EASE_OUT) \
		.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(0.5)
	tween.chain().tween_callback(label.queue_free)
