class_name WallPhone
extends StaticBody3D
## Телефон на стене комнаты с люком. Линия давно мёртвая — но он всё равно звонит.
## В трубке — Маша. Повесил трубку — звонит снова.

const MASHA := Color(0.95, 0.76, 0.8)

var _calls: Array = []  # очередь звонков: [id озвучки или "", субтитр]
var dispatcher: Dispatcher
var _ringing := false
var _conversation := 0.0
var _ring_again := 0.0
var _ring: AudioStreamPlayer3D
var _voice: AudioStreamPlayer


func _ready() -> void:
	var bakelite := ProcTex.flat(Color(0.08, 0.07, 0.06), 0.35, 0.1)
	Geo.box(self, Vector3(0, 0, 0.05), Vector3(0.2, 0.26, 0.1), bakelite, false)
	Geo.cylinder(self, Vector3(0, 0.0, 0.105), 0.06, 0.01, ProcTex.flat(Color(0.8, 0.78, 0.7), 0.6), Basis(Vector3.RIGHT, PI / 2))
	Geo.capsule(self, Vector3(0, 0.17, 0.08), 0.03, 0.26, bakelite, Basis(Vector3.FORWARD, PI / 2))
	Geo.cylinder(self, Vector3(0.08, -0.25, 0.04), 0.008, 0.3, bakelite)
	Geo.collider_box(self, Vector3(0.3, 0.45, 0.2), Vector3(0, 0, 0.08))
	_ring = AudioStreamPlayer3D.new()
	_ring.stream = Sfx.phone(true)
	_ring.unit_size = 6.0
	_ring.volume_db = -5.0
	add_child(_ring)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)


## Начать звонить; calls — очередь разговоров, по одному на каждое снятие трубки.
func ring(calls: Array) -> void:
	var extra := _calls.filter(func(c): return c[0] == "m_eight")
	_calls = calls.duplicate()
	_calls.append_array(extra)
	if not _ringing:
		_start()


## Обычный сюжетный звонок всегда идёт первым и сохраняет задание.
func channel_call() -> void:
	_calls.append(["m_eight",tr("Пап, я выключила телевизор. Теперь он меня не видит. У тебя в журнале появилась восьмая смена?")])
	if not _ringing and _ring_again <= 0.0:
		_start()


func silence_for_door() -> void:
	var pending := _calls.filter(func(c): return c[0] == "m_eight")
	stop()
	if not pending.is_empty():
		_calls = pending
		_ring_again = 18.0


func stop() -> void:
	_conversation = 0.0
	_ring_again = 0.0
	_calls.clear()
	_ringing = false
	_ring.stop()
	_voice.stop()


func is_ringing() -> bool:
	return _ringing


func busy() -> bool:
	return _ringing or in_call()


func in_call() -> bool:
	return _conversation > 0.0 or _voice.playing


# Ожидающий звонок можно отложить. Снятую трубку слушаем до конца.
func defer_ring() -> void:
	if _ringing:
		_ring.stop()
		_ringing = false
		_ring_again = .45


func _start() -> void:
	if in_call() or (dispatcher and dispatcher.speaking):
		_ring_again = .45
		return
	_ring_again = 0.0
	_ringing = true
	_ring.play()


func get_prompt(_player) -> String:
	return tr("E — снять трубку") if _ringing else tr("Телефон. Гудка нет")


func interact(_player) -> void:
	if not _ringing:
		if in_call() or _ring_again > 0:
			return
		Game.say_once("phone_dead", tr("Гудка нет. Линию отключили, говорят, ещё в двухтысячном."), Game.THOUGHT, 3.5)
		return
	_ringing = false
	_ring.stop()
	Game.play_ui(Sfx.click(), -6.0)
	var call: Array = _calls.pop_front()
	if call[0] != "m_eight":
		Game.report("phone")
	else:
		Game.say(tr("В главном меню появилась смена 8. Запись хранится отдельно."),Game.SYSTEM,4.3)
	var duration := play_voice(call[0], float(call[2]) if call.size() > 2 else 1.0)
	if duration == 0.0:
		Game.play_ui(Sfx.whisper(), -10.0)
	_conversation = (duration if duration > 0.0 else 2.5) + .35
	var text := str(call[1])
	Game.say(text, MASHA, maxf(duration, clampf(text.length() * 0.065, 6.0, 9.0)))
	if Game.day == 6 and Game.line_cut and call[0] == "m_call":
		Game.say(tr("В трубке слышно, как я выдёргиваю провод. Ещё раз. И ещё."),Game.THOUGHT)
	if Game.day in [2, 4, 6] and call[0] != "m_eight":
		if Meta.savings > 0:
			Game.say_once("transfer",tr("Машиным почерком на квитанции — «Пап, я тоже добавила». Под скрепкой десять рублей."),Game.THOUGHT)
		else:
			Game.say_once("transfer",tr("На полях счёта Маша рисует календарь. Каждый день на одну клеточку меньше."),Game.THOUGHT)
	if not _calls.is_empty():
		_ring_again = maxf(9.0, duration + 1.0)


func play_voice(id: String, pitch := 1.0) -> float:
	var path := Game.voice_path(id)
	if id.is_empty() or not ResourceLoader.exists(path):
		return 0.0
	_voice.stream = load(path)
	_voice.volume_db = Game.voice_gain(path)
	_voice.pitch_scale = pitch
	_voice.play()
	return _voice.stream.get_length() / pitch


func _process(delta: float) -> void:
	_conversation = maxf(0.0, _conversation - delta)
	if _ring_again > 0.0:
		_ring_again -= delta
		if _ring_again <= 0.0 and not _calls.is_empty():
			_start()
