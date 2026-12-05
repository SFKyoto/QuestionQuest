class_name QuestionStats
extends RefCounted
## Histórico de cada pergunta para ESTE jogador, guardado entre runs em user://stats.json:
##   {"version": 2, "questions": {id: {"hash": md5, "seen": n, "correct": n, "last": unix}}}
## Usos: QuestionBank.pick prefere as perguntas menos vistas, e a camada "pessoal" da
## dificuldade (QuestionBank.expected_accuracy) usa a taxa de acerto.
##
## O "hash" é do conteúdo (enunciado + opções + resposta). Se a pergunta for editada,
## o hash muda e o histórico antigo deixa de valer: a pergunta volta a ser "nova".

const PATH := "user://stats.json"
const VERSION := 2

## teste.gd desliga antes de simular, para as runs falsas não sujarem o arquivo do jogador.
## Desligado, o histórico fica só na memória e começa vazio.
static var persist := true

static var _questions := {}
static var _loaded := false
static var _hashes := {}       # id -> hash do conteúdo (cache; o conteúdo não muda durante o jogo)


## Quantas vezes a pergunta já apareceu (0 = nunca, ou foi editada desde então).
static func seen(q: Dictionary) -> int:
	return int(_entry(q).get("seen", 0))


static func correct(q: Dictionary) -> int:
	return int(_entry(q).get("correct", 0))


## Taxa de acerto de 0 a 1, ou -1 se a pergunta nunca apareceu.
static func accuracy(q: Dictionary) -> float:
	var n := seen(q)
	return float(correct(q)) / n if n > 0 else -1.0


## Chamado a cada resposta (Battle.play).
static func record(q: Dictionary, was_correct: bool) -> void:
	if q.get("id", "") == "":
		return
	var e := _entry(q).duplicate()
	if e.is_empty():
		e = {"hash": content_hash(q), "seen": 0, "correct": 0}
	e.seen = int(e.seen) + 1
	if was_correct:
		e.correct = int(e.correct) + 1
	e.last = int(Time.get_unix_time_from_system())
	_questions[q.id] = e
	save()


static func content_hash(q: Dictionary) -> String:
	if not _hashes.has(q.id):
		var text := JSON.stringify([str(q.get("question", "")), q.get("options", []).map(func(o): return str(o)),
			int(q.get("answer", 0))])
		_hashes[q.id] = text.md5_text()
	return _hashes[q.id]


static func save() -> void:
	if not persist:
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("QuestionStats: não deu para salvar %s (%s)" % [PATH, FileAccess.get_open_error()])
		return
	file.store_string(JSON.stringify({"version": VERSION, "questions": _questions}))


## Apaga o histórico (memória e arquivo).
static func reset() -> void:
	_questions = {}
	_loaded = true
	save()


## Registro da pergunta, ou {} se não houver ou se o conteúdo mudou.
static func _entry(q: Dictionary) -> Dictionary:
	_ensure_loaded()
	var e: Dictionary = _questions.get(q.get("id", ""), {})
	if e.is_empty():
		return {}
	if not e.has("hash"):
		e.hash = content_hash(q)   # registro da versão 1 (sem hash): assume o conteúdo atual
	if e.hash != content_hash(q):
		return {}
	return e


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_questions = {}
	if not persist or not FileAccess.file_exists(PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary and data.get("questions") is Dictionary:
		for id in data.questions:
			if data.questions[id] is Dictionary:
				_questions[id] = data.questions[id]
