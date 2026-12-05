extends SceneTree
## Rasteriza SVGs em PNG (usado por tools/art/make_item_icons.py; o Godot faz o SVG sem
## precisar de biblioteca extra no Python).
## Uso: godot --headless -s res://tools/art/rasterize_svg.gd -- <lista.txt> <tamanho>
##   lista.txt: uma linha por arquivo, "entrada.svg|saida.png"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var size := float(args[1])
	for line in FileAccess.get_file_as_string(args[0]).split("\n", false):
		var parts := line.strip_edges().split("|")
		var svg := FileAccess.get_file_as_string(parts[0])
		var img := Image.new()
		var err := img.load_svg_from_string(svg, size / 512.0)     # game-icons: viewBox 512
		if err != OK:
			printerr("falhou: ", parts[0])
			continue
		img.save_png(parts[1])
	quit()
