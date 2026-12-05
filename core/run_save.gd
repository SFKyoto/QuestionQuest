class_name RunSave
extends RefCounted
## A run em andamento, em user://run.save (formato binário do Godot: guarda Vector2i
## e números sem virar texto). Quem monta e lê os dados é o Game (to_save / from_save);
## aqui só se grava, lê e apaga o arquivo.
##
## Como o perfil, nunca grava nos testes (teste.tscn, -s) nem com Profile.persist = false.

const PATH := "user://run.save"


static func exists() -> bool:
	return FileAccess.file_exists(PATH)


## Grava num arquivo temporário e troca: se o jogo fechar no meio, o save antigo continua inteiro.
static func save(data: Dictionary) -> void:
	if not Profile._writes():
		return
	var tmp := PATH + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("não deu para salvar a run: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_var(data)
	file.close()
	if exists():
		DirAccess.remove_absolute(PATH)
	DirAccess.rename_absolute(tmp, PATH)


static func load_data() -> Dictionary:
	if not exists():
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return {}
	var data = file.get_var(false)           # false: nunca cria objetos vindos do arquivo
	return data if data is Dictionary else {}


static func delete() -> void:
	if Profile._writes() and exists():
		DirAccess.remove_absolute(PATH)
