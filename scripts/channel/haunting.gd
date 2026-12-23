class_name Haunting
extends Node
## Следы и память о маршрутах. Режиссёр по-прежнему отвечает за предупреждение и саму погоню.

const VOICE_COLOR := Color(0.69, 0.72, 0.84)
var ambush := false
var running_direction := -1.0
var _main: Main
var _seen := {}
var _runs := {}
var _last_segment := -1
var _rest := 0.0
var _pace := 0.0
var _prints: Array[Node3D] = []
var _echo_prints: Array[Node3D] = []
var _step := 0
var _chair: Tween
var _passenger: Double
var _echo: Tween
var _voice := AudioStreamPlayer.new()


func setup(main: Main) -> void:
	_main = main
	_voice.bus = "Voice"
	add_child(_voice)
	main.player.footstep.connect(_track)


func reset(retry: bool) -> void:
	ambush = false
	_seen.clear()
	if not retry:
		_runs.clear()
	_last_segment = -1
	_rest = 0.0
	_voice.stop()
	if _echo:
		_echo.kill()
	if _chair:
		_chair.kill()
	_main.post.chair.rotation.y = 0.0
	if is_instance_valid(_passenger):
		_passenger.queue_free()
	for mark in _echo_prints:
		mark.hide()
	for mark in _prints:
		mark.hide()
	_step = 0


func _track() -> void:
	var p := _main.player
	if _main.busy or _main._smoke or p.climbing or p.hiding or p.riding or not p.is_on_floor():
		return
	var pos := p.global_position
	if absf(pos.y - Level.FLOOR_Y) < 0.32 and absf(pos.x - Level.TUN_CX) < 1.86 and pos.z < -65:
		_remember(pos, p.velocity.z)
	if int(Settings.get_value("quality")) == 0 or pos.y > Level.FLOOR_Y + 1 or p.get_floor_normal().y < 0.98:
		return
	# Ограниченный буфер. У подошвы и каблука разный силуэт.
	var mark: Node3D
	if _prints.size() < 24:
		mark = Node3D.new()
		add_child(mark)
		var rubber := ProcTex.flat(Color("161a1b"), 0.26)
		Geo.box(mark, Vector3(0, 0, -0.047), Vector3(0.103, 0.004, 0.153), rubber, false)
		Geo.box(mark, Vector3(0, 0, 0.088), Vector3(0.088, 0.004, 0.076), rubber, false)
		_prints.append(mark)
	else:
		mark = _prints[_step % 24]
	mark.show()
	mark.global_position = pos + Vector3.UP * 0.011 + p.basis.x * (0.092 if _step % 2 == 0 else -0.092)
	mark.rotation.y = p.rotation.y
	# Обратный след появляется позади на прямом участке, не в стенах штолен.
	if Game.day >= 3 and _step % 36 < 9 and absf(pos.x - Level.TUN_CX) < 0.79 and pos.z < -74 and absf(p.basis.z.z) > 0.92:
		var second: Node3D
		if _echo_prints.size() < 9:
			second = mark.duplicate() as Node3D
			add_child(second)
			_echo_prints.append(second)
		else:
			second = _echo_prints[_step % 9]
		second.show()
		second.global_position = mark.global_position + p.basis.z * 1.68 + p.basis.x * 0.46
		second.rotation.y = mark.rotation.y + PI
		if _step % 36 == 4:
			Game.play_at(ShiftScore.effect("water1"), second.global_position, -7)
	_step += 1


func _remember(pos: Vector3, speed: float) -> void:
	if Game.day not in [3, 4, 5] or absf(speed) < 3.3:
		return
	var segment := floori(-pos.z / 14.0)
	if segment == _last_segment:
		return
	_last_segment = segment
	var key := Vector2i(segment, signi(int(speed)))
	_runs[key] = int(_runs.get(key, 0)) + 1
	if _runs[key] < 2 or _seen.has("ambush") or _main.stalker.visible or _main.story_quiet():
		return
	_seen.ambush = true
	ambush = true
	running_direction = signf(speed)
	Game.say(tr("Он уже бежит впереди. Он знает, где я побегу."), Game.WHISPER, 3.8)


func _roll(key: String, chance: float) -> bool:
	if _seen.has(key):
		return false
	_seen[key] = true
	if randf() > chance:
		return false
	_rest = 8.0
	return true


func _process(delta: float) -> void:
	_pace -= delta
	_rest -= delta
	if _pace > 0.0 or _main.busy or _main.collapsing or _main._smoke or _main.state != "playing" or Game.ended:
		return
	_pace = 0.21
	var p := _main.player
	if _main.surveillance.active:
		if _main.surveillance.channel == 3 and _roll("chair", 0.76):
			_spin_chair()
		return
	if _main.story_quiet() or _rest > 0 or p.input_locked or p.climbing:
		return
	var pos := p.global_position
	var hall := _main.concourse
	var local := hall.to_local(pos)
	if _main.stalker.visible and _main.stalker.mode == "hunt":
		_sabotage()
		return
	if p.riding and p.riding.speed < -4.0 and Game.day in [3, 4, 5] and not _main.stalker.visible:
		var behind := Vector3(Level.TUN_CX, Level.FLOOR_Y, pos.z + 13.0)
		if _main.level.is_walkable(behind) and _roll("rail", 1.0):
			Game.play_at(ShiftScore.effect("joint"), behind, 2.0)
			_main.stalker.hunt(behind, Game.day)
			Game.say_once("rail_hunt", tr("На стыках слышу четыре удара колёс. Между ними кто-то бежит."))
			return
	if local.z > -18.3 and local.z < -8.5 and absf(local.x) < 2.0 and hall._moving and _roll("belt", 0.51):
		hall.reverse_left = 3.6
		Game.play_at(Sfx.scrape(), pos, -3.0)
		p.flicker(0.28)
	elif local.z > -7.5 and local.z < -1.5 and absf(local.y + Concourse.DROP) < 0.52:
		if hall.train.phase in [NightTrain.Phase.BRAKING, NightTrain.Phase.CLOSING] and _roll("window", 0.82):
			Game.play_at(Sfx.door_tap(true), hall.train._cars.to_global(Vector3(1, 1.4, -1.47)), 1)
		elif hall.train.phase == NightTrain.Phase.WAITING and _roll("time", 0.65):
			_ask_time()
	elif absf(pos.y - Level.FLOOR_Y) < 1.0 and pos.z < -73 and not _main.level.lower.contains(pos):
		if _roll("steps", 0.73):
			_parallel(pos)
		elif p.has_radio and pos.z < -93 and _roll("echo", 0.62):
			Game.play_ui(Sfx.radio(), -10)
			_speak("p_echo", tr("Диспетчер, я вернулся. Кто там остался за меня?"))


func _speak(id: String, line: String) -> void:
	if _main.dispatcher.speaking or _main.phone._voice.playing or _voice.playing:
		return
	_voice.stream = load("res://voice/%s.ogg" % id)
	_voice.play()
	Game.say(line, VOICE_COLOR, _voice.stream.get_length() + 0.55)


func _spin_chair() -> void:
	_main.surveillance._ghost.hide()
	var chair := _main.post.chair
	Game.play_at(Sfx.creak(), chair.global_position, -3)
	_chair = create_tween().set_trans(Tween.TRANS_SINE)
	_chair.tween_property(chair, "rotation:y", 2.4, 1.46)
	_chair.tween_interval(3.0)
	_chair.tween_property(chair, "rotation:y", 0.0, 1.13)


func _ask_time() -> void:
	_passenger = Double.new()
	_passenger.headlamp_on = false
	_main.concourse.add_child(_passenger)
	_passenger.position = Vector3(1.95, -Concourse.DROP, -4.47)
	_passenger.look_at(Vector3(_main.player.position.x, _passenger.global_position.y, _main.player.position.z))
	_speak("p_time", tr("Извините, который час? Я всё боюсь пропустить свою остановку."))
	_passenger.create_tween().tween_interval(5.2).finished.connect(_passenger.queue_free)


func _parallel(pos: Vector3) -> void:
	_echo = create_tween()
	for i in 12:
		var foot := pos + Vector3(5.4, 0.23, 6.6 - i * 1.41)
		_echo.tween_callback(Game.play_at.bind(Sfx.step(), foot, -4.0))
		_echo.tween_interval(0.24)


func _sabotage() -> void:
	var hunter := _main.stalker.global_position
	if _main.generator.running and hunter.distance_to(_main.generator.global_position) < 6.5 and _roll("engine", 0.68):
		_main.generator.stall()
		Game.play_at(Sfx.sparks(), _main.generator.global_position, -3)
		return
	if _seen.has("door"):
		return
	for door in _main.doors:
		if door.global_position.distance_to(hunter) > 4.0 or door.global_position.distance_to(_main.player.global_position) < 1.45:
			continue
		if door.jammed:
			door.interact(null)
		elif door.is_open:
			door.slam()
		else:
			continue
		_seen.door = true
		return
