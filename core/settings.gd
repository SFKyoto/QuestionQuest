extends Node

##   allocation:    elemento -> id do tópico (tema, subtema ou tema personalizado)
##   custom_themes: id -> {id, name, subthemes}
##   language:      locale escolhido ("pt_BR", "en"...); "" = idioma do sistema
##   pixel_art:     arte pixelada em tempo real na mochila/chão (PixelArt), pixel_size
##                  (2, 3 ou 4), pixel_palette (id em PixelArt.PALETTES; "" = sem paleta) e
##                  pixel_dither (trama de duas cores nos degradês; só com paleta)

const PATH := "user://settings.json"
## Nome de cada idioma escrito nele mesmo. Idioma fora da lista (de um mod, por
## exemplo) usa o nome que o Godot conhece.
const LANGUAGE_NAMES := {"pt_BR": "Português (Brasil)", "en": "English"}
const DEFAULT_ALLOCATION := {
	Elements.EARTH: "base:geography",
	Elements.FIRE: "base:science",
	Elements.METAL: "base:history",
	Elements.WOOD: "base:art",
	Elements.WATER: "base:entertainment",
}

var allocation := {}
var custom_themes := {}
var language := ""
var pixel_art := true
var pixel_size := 2
var pixel_dither := true
var pixel_palette := "dungeon"
var disabled_mods: Array = []   # ids de mods desativados no menu de mods (vale ao reiniciar)
var music_volume := 0.6         # 0..1 (Sound: bus "Music")
var sfx_volume := 0.8           # 0..1 (Sound: bus "SFX")


func _ready() -> void:
	load_settings()
	PixelArt.apply_theme.call_deferred(get_tree().root)


func load_settings() -> void:
	allocation = DEFAULT_ALLOCATION.duplicate()
	custom_themes = {}
	language = ""
	if not FileAccess.file_exists(PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary:
		return
	if data.get("pixel_art") is bool:
		pixel_art = data.pixel_art
	if data.get("pixel_dither") is bool:
		pixel_dither = data.pixel_dither
	if data.get("disabled_mods") is Array:
		disabled_mods = data.disabled_mods.filter(func(m): return m is String)
	for key in ["music_volume", "sfx_volume"]:
		if data.get(key) is float:
			set(key, clampf(data[key], 0.0, 1.0))
	if int(data.get("pixel_size", 0)) in PixelArt.SIZES:
		pixel_size = int(data.pixel_size)
	var saved_palette = data.get("pixel_palette", pixel_palette)
	if saved_palette is String and (saved_palette == "" or PixelArt.PALETTES.has(saved_palette)):
		pixel_palette = saved_palette
	var saved_language = data.get("language", "")
	if saved_language is String and saved_language in available_languages():
		language = saved_language
		TranslationServer.set_locale(language)
	for t in data.get("custom_themes", []):
		if t is Dictionary and t.get("id") is String:
			custom_themes[t.id] = t
	var saved = data.get("allocation", {})
	if saved is Dictionary:
		for element in saved:
			if Elements.is_valid(element):
				allocation[element] = saved[element]


func save_settings() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"allocation": allocation,
		"custom_themes": custom_themes.values(),
		"language": language,
		"pixel_art": pixel_art,
		"pixel_size": pixel_size,
		"pixel_palette": pixel_palette,
		"pixel_dither": pixel_dither,
		"disabled_mods": disabled_mods,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
	}, "\t"))


# ---------------------------------------------------------------- idioma

## Idiomas com tradução carregada (do projeto e dos mods), em ordem alfabética.
## Registry carrega antes de Settings (ordem dos autoloads), então os dos mods já estão aqui.
func available_languages() -> Array:
	var result := []
	for locale in TranslationServer.get_loaded_locales():
		if not locale in result:
			result.append(locale)
	result.sort()
	return result


func language_name(locale: String) -> String:
	return LANGUAGE_NAMES.get(locale, TranslationServer.get_locale_name(locale))


## Idioma da lista que mais combina com o atual (ex.: sistema em "pt_PT" -> "pt_BR").
func current_language() -> String:
	var current := TranslationServer.get_locale()
	var best := ""
	var best_score := 0
	for locale in available_languages():
		var score := TranslationServer.compare_locales(current, locale)
		if score > best_score:
			best = locale
			best_score = score
	return best


func set_language(locale: String) -> void:
	language = locale
	TranslationServer.set_locale(locale)
	save_settings()


func set_topic(element: String, topic_id: String) -> void:
	allocation[element] = topic_id
	save_settings()


func create_custom_theme(theme_name: String, subthemes: Array) -> String:
	var base := "custom:" + theme_name.strip_edges().to_lower().replace(" ", "_")
	var id := base
	var n := 2
	while custom_themes.has(id):
		id = "%s_%d" % [base, n]
		n += 1
	custom_themes[id] = {"id": id, "name": theme_name.strip_edges(), "subthemes": subthemes}
	save_settings()
	return id


func delete_custom_theme(id: String) -> void:
	custom_themes.erase(id)
	for element in allocation:
		if allocation[element] == id:
			allocation[element] = DEFAULT_ALLOCATION[element]
	save_settings()
