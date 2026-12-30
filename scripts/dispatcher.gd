class_name Dispatcher
extends Node
## Голос диспетчера по рации. Реплики лежат в res://voice/lines.json, озвучка —
## в res://voice/<id>.ogg (её генерирует workflow «Voice»: нейросетевой русский голос
## и эффект рации). Если файла нет — синтез речи системы или браузера.
## Субтитры идут по длине каждой реплики.

## Смена закрыта после доклада.
signal shift_closed
## В финале обходчик всё-таки доложил, где он.
signal collapse_reported

const COLOR := Color(0.65, 0.85, 1.0)
const LINES_PATH := "res://voice/lines.json"

var _lines := {}      # id → {speaker, text}
var _briefings := {}  # "день" → [id]
var _calls := {}      # "день" → [[id]]
var _closings := {}   # "день" → [id]
var _report_id := ""
var _hints := {}      # поручение → id подсказки; "lie" → [id] (с четвёртой смены голос иногда врёт)
var _collapse: Array = []
var _collapse_reply: Array = []
var _collapse_i := 0
const CHANNELS := [8, 47, 48]
var channel := 8
var _false_calls := 0
var collapse_mode := false  # тоннель рушится: диспетчер требует доклада
var _voice := ""
var _closing := false
var _last: Array = []
var _wait_timer := Timer.new()
var _static: AudioStreamPlayer
var _speech: AudioStreamPlayer
var speaking := false
var _token := 0
var _story_briefing_token := -1
var _shift_two_recording_heard := false
var line_occupied := false
var phone: WallPhone
var _pending_report := false
var lower: LowerLine  # в старой линии рация молчит
var player: Node3D  # где обходчик: глубже RELAY_DEEP_Z без ретрансляторов связи нет
## Без ретрансляторов (если они — поручение смены) рация не берёт глубже этого пикета.
const RELAY_DEEP_Z := -150.0


func _ready() -> void:
	_wait_timer.one_shot = true
	add_child(_wait_timer)
	_static = AudioStreamPlayer.new()
	_static.stream = Sfx.radio()
	_static.volume_db = -16.0
	_static.bus = "Voice"
	add_child(_static)
	_speech = AudioStreamPlayer.new()
	_speech.bus = "Voice"
	add_child(_speech)
	_load_lines()


func _load_lines() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning(tr("Не удалось прочитать ") + LINES_PATH)
		return
	_lines = data["lines"]
	_briefings = data["briefings"]
	_calls = data["calls"]
	_closings = data["closings"]
	_report_id = data["report"]
	_hints = data.get("hints", {})
	_collapse = data.get("collapse", [])
	_collapse_reply = data.get("collapse_reply", [])


## ЛКМ с рацией в руке: доклад, если всё сделано, иначе — подсказка диспетчера.
func tune() -> void:
	channel = CHANNELS[(CHANNELS.find(channel) + 1) % CHANNELS.size()]
	if not speaking and not (phone and phone.busy()):
		_static.play()
	Game.say(channel_label(), Game.SYSTEM, 2.4)


func channel_label() -> String:
	match channel:
		47: return tr("47 · резерв · подсказка за 3% заряда")
		48: return tr("48 · исходящий вызов из кв. 48")
	return tr("08 · диспетчер · T — сменить канал")


func radio_pressed(day: int) -> void:
	if _closing:
		return
	if Game.line_cut and Game.has_open_task("escape"):
		return
	if line_occupied:
		if channel == 8 and Game.all_done() and Game.has_open_task("return"):
			_pending_report = true
		return
	if channel == 48:
		if speaking or _closing:
			return
		var calls: Array = _hints.get("lie", [])
		if not calls.is_empty():
			speak(["d_turnstile" if _false_calls == 0 else calls[(_false_calls - 1) % calls.size()]])
			_false_calls += 1
			Game.add_fear(4.0)
			Game.make_noise(player.global_position, 10.0)
			Game.write_foreign(tr("Приём. Восьмой на месте. А ты кто?"))
		return
	if channel == 47 and collapse_mode:
		if Game.filed_by_hand:
			Game.say(tr("47 · Нашёл доклад за вторую смену. Под ним зачёркнутое время. Кто тогда говорил?"), Game.WHISPER)
			return
		Game.say(tr("47 · Лестница свободна. На 08 уже передают твой голос."), Game.WHISPER)
		return
	if collapse_mode:
		collapse_mode = false
		collapse_reported.emit()
		speak(_collapse_reply)
		return
	if Game.has_open_task("escape"):
		return
	if player and lower and lower.contains(player.global_position):
		_static.play()
		Game.say(tr("Рация: только шипение — под кирпичным сводом не берёт."), Game.SYSTEM, 3.5)
		return
	if Game.has_open_task("relay") and player and player.global_position.z < Level.map_z(RELAY_DEEP_Z) and player.global_position.y < Level.FLOOR_Y + 5.0:
		_static.play()
		Game.say(tr("Рация: только шипение — глубже нужны ретрансляторы."), Game.SYSTEM, 3.5)
		return
	if _token == _story_briefing_token:
		return
	if channel == 47:
		if Game.all_done():
			Game.say(tr("Сдать смену можно в журнале наверху или по каналу 08.") if day == 2 else tr("Для доклада выбери канал 08 клавишей T."), Game.SYSTEM)
		elif player.battery >= 3.0:
			player.battery -= 3.0
			hint(day, true)
		else:
			Game.say(tr("Резервная частота требует 3% заряда. Крути R."), Game.SYSTEM)
		return
	if day == 2 and not _shift_two_recording_heard:
		briefing(day)
		return
	if Game.all_done() and Game.has_open_task("return"):
		report_shift(day)
		return
	hint(day)


## Подсказка по ближайшему невыполненному поручению. С четвёртой смены отвечает иногда не он.
func hint(day: int, clean := false) -> void:
	var kind := Game.first_open_task()
	if kind == "knock":
		Game.say(tr("Ключ «08» на станции у входа в тоннель. Нужно три отдельных нажатия E."), Game.SYSTEM, 5.0)
		return
	if kind == "inspect:nest":
		Game.say(tr("За открытой решёткой пройди ещё 25 метров. Дверь слева."), Game.SYSTEM)
		return
	if kind == "door":
		Game.say(tr("На старой платформе найдите дверь № 48. E — слушать."), Game.SYSTEM)
		return
	if kind in ["descend", "platform", "token"]:
		Game.say(tr("Пролом справа у ПК %d. На карте (5) отмечена старая платформа.") % Level.BREACH_PK, Game.SYSTEM, 5.0)
		return
	var lies: Array = _hints.get("lie", [])
	if not clean and day >= 4 and not lies.is_empty() and randf() < 0.35:
		var token := _token + 1
		await speak([lies.pick_random()])
		if token == _token:
			Game.say(tr("...Это был не его голос. Похож — но не его."), Game.THOUGHT, 3.5)
		return
	var id: String = _hints.get(kind, _hints.get("unknown", ""))
	if id != "":
		speak([id])


## В финале: «Доложи, где ты!» — по очереди.
func collapse_call() -> void:
	if _collapse.is_empty():
		return
	speak([_collapse[_collapse_i % _collapse.size()]])
	_collapse_i += 1


func briefing(day: int) -> void:
	var ids: Array = _briefings.get(str(day), [])
	if not ids.is_empty():
		_story_briefing_token = _token + 1
		speak(ids)


## Неожиданный вызов посреди смены. false — на этот день вызовов нет.
func random_call(day: int) -> bool:
	var calls: Array = _calls.get(str(day), [])
	if _closing or line_occupied or calls.is_empty() or speaking or (phone and phone.busy()):
		return false
	speak(calls.pick_random())
	return true


func closing_ids(day: int) -> Array:
	return _closings.get(str(day), [])


func is_reporting() -> bool:
	return _closing


## Доклад обходчика: все дела сделаны — диспетчер закрывает смену.
func report_shift(day: int) -> void:
	if _closing:
		return
	_closing = true
	stop()
	speaking = true
	if day == 2:
		Game.filed_by_hand = false
		Game.write_foreign(tr("03:40. Подпись совпала. Голос тоже."))
	Game.report("return")
	var token := _token
	await _wait_for_phone(token)
	if token != _token:
		return
	await _say_line(_report_id, token)
	if token != _token:
		return
	await _delay(0.6)
	if token != _token:
		return
	token += 1
	await _transmit(closing_ids(day))
	if token != _token:
		return
	await _delay(1.5)
	if token != _token:
		return
	_closing = false
	shift_closed.emit()


func release_line() -> void:
	line_occupied = false
	if _pending_report:
		_pending_report = false
		if Game.day == 1 and Game.all_done() and Game.has_open_task("return"):
			report_shift(1)


func reset_shift() -> void:
	line_occupied = false
	_pending_report = false
	channel = 8
	_false_calls = 0
	stop()
	_closing = false
	_last = []
	_collapse_i = 0
	_story_briefing_token = -1
	_shift_two_recording_heard = false


func repeat_last() -> void:
	if _last.is_empty():
		Game.say(tr("Рация молчит. Только шипение."), Game.SYSTEM, 2.5)
		_static.play()
		return
	speak(_last)


# Одна передача на весь канал. При отмене освобождаем ожидающую
# реплику сразу, даже когда сцена уходит до конца записи.
func _delay(seconds: float) -> void:
	_wait_timer.start(seconds)
	await _wait_timer.timeout


func stop() -> void:
	speaking = false
	_token += 1
	_speech.stop()
	_static.stop()
	if not _wait_timer.is_stopped():
		_wait_timer.stop()
		_wait_timer.timeout.emit()
	if _voice != "":
		DisplayServer.tts_stop()


## Проиграть реплики по порядку. Можно ждать через await — вернётся, когда всё сказано.
func speak(ids: Array) -> void:
	# Пока диспетчер принимает доклад, другой вызов не должен сбросить
	# номер реплики и оставить обходчика в уже сданной смене.
	if _closing:
		return
	await _transmit(ids)


func _wait_for_phone(token: int) -> void:
	if not phone:
		return
	phone.defer_ring()
	while token == _token and phone.in_call():
		await _delay(.1)


func _transmit(ids: Array) -> void:
	stop()
	speaking = true
	_last = ids
	var token := _token
	await _wait_for_phone(token)
	if token != _token:
		return
	_static.play()
	await _delay(0.35)
	if token != _token:
		return
	for id in ids:
		if token != _token:
			return
		await _say_line(id, token)
	if token == _token:
		speaking = false
		if token == _story_briefing_token:
			_story_briefing_token = -1
		_static.play()


func _say_line(id: String, token: int) -> void:
	var entry: Dictionary = _lines.get(id, {})
	if entry.is_empty():
		return
	var original := _text_of(id)
	var text := tr(original)
	var is_player: bool = entry.get("speaker", "") == "player"
	var is_recording: bool = entry.get("speaker", "") == "player_radio"
	var stream := _stream_for(id)
	var duration := clampf(text.length() * 0.07, 2.5, 8.0)
	if stream:
		_speech.stream = stream
		_speech.volume_db = Game.voice_gain(stream.resource_path)
		_speech.play()
		duration = stream.get_length() + 0.2
	elif _tts_ready():
		DisplayServer.tts_speak(text, _voice, 80, 0.85, 0.95, 0, true)
	if is_player:
		Game.write_diary(tr("Обходчик: ") + text)
		Game.say(tr("Обходчик: ") + text, COLOR, duration)
	elif is_recording:
		Game.say(tr("Запись, голос обходчика: ") + text, COLOR, duration)
	else:
		Game.say(tr("Диспетчер: ") + text, COLOR, duration)
	await _delay(duration)
	if is_recording and token == _token:
		_shift_two_recording_heard = true


func _text_of(id: String) -> String:
	var entry: Dictionary = _lines.get(id, {})
	return str(entry.get("text", ""))


func _stream_for(id: String) -> AudioStream:
	var path := Game.voice_path(id)
	if ResourceLoader.exists(path):
		return load(path)
	return null


## Голоса браузера загружаются не сразу — ищем русский голос при каждом обращении, пока не найдём.
func _tts_ready() -> bool:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	if _voice == "":
		var voices := DisplayServer.tts_get_voices_for_language(str(Settings.get_value("language")))
		if not voices.is_empty():
			_voice = voices[0]
	return _voice != ""
