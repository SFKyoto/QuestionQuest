extends Node
## Autoload "Sound": música e efeitos. As telas só dizem QUAL evento ou trilha;
## os arquivos vêm de audio.json de cada pack (base e mods; o último pack vence por chave):
##   {"sfx": {evento: "audio/x.wav"}, "music": {trilha: ["audio/a.wav", "audio/b.wav"]}}
## Caminhos relativos à pasta do pack, como o "image" dos itens.
##
##   Sound.play("hit_enemy")       efeito (evento sem arquivo: silêncio)
##   Sound.music("battle")         troca a trilha; pedir a que já toca não reinicia
## Cada trilha é uma lista: toca a primeira e depois as outras, em ordem, e repete.
## Volumes (Settings.music_volume / sfx_volume, 0..1) vão nos buses "Music" e "SFX".
## Todo botão do jogo faz "ui_click" (node_added), menos os que pedem silêncio
## com set_meta("no_click", true).

const VOICES := 8                       # efeitos ao mesmo tempo

var _sfx := {}                          # evento -> caminho completo
var _music := {}                        # trilha -> [caminhos completos]
var _cache := {}                        # caminho -> AudioStream (ou null)
var _players: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music_player := AudioStreamPlayer.new()
var _track := ""                        # trilha tocando
var _track_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # a pausa não corta a música
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_music_player.bus = "Music"
	_music_player.finished.connect(_next_song)
	add_child(_music_player)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_load_tables()
	apply_volumes()
	get_tree().node_added.connect(_on_node_added)


## Lê audio.json de cada pack (Registry.packs, na ordem: o base primeiro, mods depois).
func _load_tables() -> void:
	for pack in Registry.packs:
		var path: String = pack.path + "audio.json"
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary:
			push_warning("%s: JSON inválido" % path)
			continue
		var sfx: Dictionary = data.get("sfx", {}) if data.get("sfx") is Dictionary else {}
		for key in sfx:
			_sfx[key] = pack.path + str(sfx[key])
		var music: Dictionary = data.get("music", {}) if data.get("music") is Dictionary else {}
		for key in music:
			var list: Array = music[key] if music[key] is Array else [music[key]]
			_music[key] = list.map(func(f): return pack.path + str(f))


func apply_volumes() -> void:
	_set_volume("Music", Settings.music_volume)
	_set_volume("SFX", Settings.sfx_volume)


static func _set_volume(bus: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i != -1:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(i, value <= 0.001)


## Toca um efeito. Variação leve de tom para repetições não soarem iguais.
func play(event: String, pitch_jitter := 0.05) -> void:
	var stream := _stream(_sfx.get(event, ""))
	if stream == null:
		return
	var p := _players[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	p.stream = stream
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


## Troca a trilha. A mesma que já toca continua de onde está.
func music(track: String) -> void:
	if track == _track:
		return
	_track = track
	_track_index = 0
	_play_track_song()


func stop_music() -> void:
	_track = ""
	_music_player.stop()


func _play_track_song() -> void:
	var list: Array = _music.get(_track, [])
	if list.is_empty():
		_music_player.stop()
		return
	var stream := _stream(list[_track_index % list.size()])
	if stream == null:
		_music_player.stop()
		return
	_music_player.stream = stream
	_music_player.play()


func _next_song() -> void:
	_track_index += 1
	_play_track_song()


## Carrega uma vez: res:// pelo importador; mods (user://) direto do arquivo.
func _stream(path: String) -> AudioStream:
	if path == "":
		return null
	if not _cache.has(path):
		var stream: AudioStream = null
		if path.begins_with("res://"):
			stream = load(path) as AudioStream if ResourceLoader.exists(path) else null
		elif path.get_extension().to_lower() == "wav":
			stream = AudioStreamWAV.load_from_file(path)
		elif path.get_extension().to_lower() == "ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		elif path.get_extension().to_lower() == "mp3":
			stream = AudioStreamMP3.load_from_file(path)
		if stream == null:
			push_warning("som não encontrado: %s" % path)
		_cache[path] = stream
	return _cache[path]


## Eventos e trilhas conhecidos (testes).
func events() -> Array:
	return _sfx.keys()


func tracks() -> Array:
	return _music.keys()


func path_of(event: String) -> String:
	return _sfx.get(event, "")


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node is MapNodeButton:
		node.pressed.connect(func():
			if not node.has_meta("no_click"):
				play("ui_click", 0.0))
