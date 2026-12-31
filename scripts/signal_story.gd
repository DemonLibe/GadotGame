class_name SignalStory
extends Node3D
## Одна смена — один узел. Все паузы и отклики принадлежат ему и не переживают повтор.
enum Phase { IDLE, LISTENING, CHOICE, DONE }

var main: Main
var key: SignalKey
var door: HomeDoor
var phase := Phase.IDLE
var _quiet := 0.0
var _arrived := false
var _still := 0.0
var _near_door := 0.0
var _light_state := -1
var _tea_seen := false
var _echoes := 0
var _return_echo := 0
var _figure: Double
var _seen_at_sensor := false
var _figure_time := 0.0
var _landing: Landing
var _floors: Array[Node3D] = []
var _floor_index := 0
var _briefing_pending := false
var _diesel: Tween


func _ready() -> void:
	add_to_group("day_objects")
	match Game.day:
		1:
			key = SignalKey.new()
			add_child(key)
			key.recorded.connect(_first_answer)
		3, 4:
			if Game.day == 3:
				main.generator.switched_off.connect(_engine_echo)
				main.generator.switched_on.connect(_stop_echo)
			else:
				_briefing_pending = true
			var lower := main.level.lower
			var mount := lower.wall_mount(lower.goal, 0.0)
			# В редком зале с четырьмя выходами дверь стоит наискось между колонной и стеной.
			if mount.origin == Vector3.ZERO:
				mount = Transform3D(Basis(Vector3.UP, PI / 4.0), lower.center(lower.goal) + Vector3(-1.22, 0, -1.22))
			_install(mount)
			if Game.day == 4:
				door.prompt = tr("На месте глазка изнутри приклеена жвачка")
				if Game.answered_door:
					door.approach()
		5, 7:
			var mount := Transform3D(Basis(Vector3.UP, PI / 2.0),
				Vector3(Level.LEFT_X + 0.08, Level.FLOOR_Y, Level.GRATE_Z - 28.0))
			_install(mount)
			var arrow := Geo.label(self, Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.032, Level.GRATE_Z - 23.0),
				"←   48", 0, 76, Color(0.79, 0.72, 0.52), false, 0.005)
			arrow.rotation.x = -PI / 2.0
			arrow.font = HudWidgets.hand()
			if Game.day == 7:
				_build_indicators()
		6:
			_install(Transform3D(Basis(Vector3.UP, PI),
				Vector3(Level.SHAFT_X - 2.0, Level.ROOM_Y, Level.SHAFT_Z + 3.34)))
			door.prompt = tr("Сначала снять трубку")
	if Game.day == 1 and "knock" in Game.completed:
		key.restore()
	if (Game.day == 2 and "sensor" in Game.completed) or (Game.day == 3 and "door" in Game.completed) or (Game.day == 4 and "token" in Game.completed):
		phase = Phase.DONE
		if door:
			door.prompt = ""
	Game.tasks_changed.connect(_after_task)


func _install(mount: Transform3D) -> void:
	door = HomeDoor.new()
	door.transform = mount
	door.prompt = tr("E — приложить ухо к двери")
	add_child(door)
	door.used.connect(_listen)


func is_quiet() -> bool:
	return _quiet > 0.0 or _still > 0.0


func _hush(seconds: float) -> void:
	_quiet = maxf(_quiet, seconds)
	main.ambience.silence(_quiet)


## Внутриигровое время, включая паузы. Не записываем микрофон и не используем системные часы.
func play_pattern(at: Vector3, volume := 0.0, on_door := false) -> Tween:
	var seq := create_tween()
	for i in 3:
		if i > 0:
			seq.tween_interval(Game.knock[i - 1])
		if on_door:
			seq.tween_callback(door.tap)
		else:
			seq.tween_callback(Game.play_at.bind(Sfx.door_tap(), at, volume))
	return seq


func _stop_echo() -> void:
	if _diesel and _diesel.is_valid():
		_diesel.kill()


func _engine_echo() -> void:
	if is_queued_for_deletion() or not Game.has_open_task("engine_echo"):
		return
	_stop_echo()
	_diesel = create_tween()
	_diesel.tween_interval(.85)
	_diesel.tween_callback(func():
		if main.generator.running or not Game.has_open_task("engine_echo"):
			return
		var at := main.generator.global_position + Vector3.UP
		_diesel = play_pattern(at, -5.0)
		_diesel.tween_interval(.7)
		_diesel.tween_callback(func():
			if not main.generator.running and main.player.global_position.distance_to(at) < 6.5:
				Game.play_at(Sfx.door_tap(true), at - Vector3.RIGHT * 3, -3.0)
				Game.report("engine_echo")
				Game.write_foreign(tr("Двигатель остановлен. Второй механик продолжает работу."))))


func _first_answer() -> void:
	main.dispatcher.stop()
	main.dispatcher.line_occupied = true
	_hush(5.5 + Game.knock.x + Game.knock.y)
	var seq := create_tween()
	if Game.home_signal:
		# Вызов пришёл другим ритмом. С той стороны отвечают точно как дома.
		seq.tween_interval(.83)
		for i in 3:
			if i:
				seq.tween_interval(Game.knock[i - 1])
			seq.tween_callback(Game.play_at.bind(Sfx.door_tap(),SignalKey.POSITION + Vector3(0,0,-1),-2.0))
	seq.tween_interval(1.25)
	seq.tween_callback(key.answer)
	seq.tween_interval(0.36)
	seq.tween_callback(func():
		main.level.flicker_lamp_near(SignalKey.POSITION, 1.1))
	seq.tween_interval(1.7)
	seq.tween_callback(func(): Game.play_at(Sfx.step(), SignalKey.POSITION + Vector3(2, -1, -6), -1.0))

	seq.tween_callback(main.dispatcher.release_line)
	seq.tween_interval(3.0)
	seq.tween_callback(func():
		if main.busy or main.dispatcher.speaking:
			return
		Game.write_foreign(tr("Пост 08. В описи четыре камеры. Пятая смотрит домой."))
		Game.save_day(Game.day))


func _after_task() -> void:
	if main.busy or is_queued_for_deletion() or phase != Phase.IDLE:
		return
	match Game.day:
		2:
			if Game.tasks_progress("sensor") == 0:
				return
			phase = Phase.DONE
			_hush(9.0)
			var at := Vector3(Level.TUN_CX, Level.FLOOR_Y, Main.DOUBLE_Z)
			main.level.dark_wave(main.player.global_position, -1.0)
			var seq := play_pattern(at + Vector3.UP)
			seq.tween_callback(_show_double.bind(at))
			# Запись идёт задом наперёд по репликам. Ответ раньше вопроса.
			seq.tween_callback(func():
				if not main.busy and not main.dispatcher.speaking:
					main.dispatcher.speak(["d_early","p_late"]))
			seq.tween_interval(0.7)
			seq.tween_callback(func(): Game.write_foreign(tr("03:40. Ключ вернул. Второго оставил на посту.")))
		4:
			if Game.tasks_progress("token") == 0:
				return
			phase = Phase.DONE
			_hush(7.5)
			door.approach()
			var seq := play_pattern(Vector3.ZERO, 0.0, true)
			seq.tween_interval(1.8)
			if Game.answered_door:
				seq.tween_callback(door.tap.bind(true))
				seq.tween_callback(func(): Game.write_foreign(tr("Спасибо. Теперь я и с этой стороны умею.")))
			else:
				seq.tween_callback(func(): Game.say(tr("С той стороны ждут четвёртого удара. Вчера я так и не ответил.")))
		6:
			if Game.tasks_progress("phone") > 0:
				door.prompt = tr("E — заглянуть в глазок")
				Game.say_once("flat", tr("На месте выхода из дежурки наша дверь. Даже зарубки на косяке. Пять лет, шесть, семь."))


func _show_double(at: Vector3) -> void:
	if main.busy or main.collapsing:
		return
	# Стоит неподвижно, даже если его обойти. Гаснет, когда отведёшь взгляд.
	_figure = Double.new()
	_figure.position = at
	add_child(_figure)
	var target := main.player.global_position
	target.y = at.y
	if at.distance_squared_to(target) > 0.01:
		_figure.look_at(target)
	Game.play_at(Sfx.click(), at + Vector3.UP, -1.0)
	if Game.day == 2:
		# У датчика игрок смотрит на стену. Даём ему дочитать экран и
		# повернуться на щелчок. Взгляд остаётся под его управлением.
		_figure_time = 6.0
		_seen_at_sensor = false
		return
	var seq := create_tween()
	seq.tween_interval(2.4)
	seq.tween_callback(func():
		if not main.player.is_looking_at(at + Vector3.UP * 1.5, 0.72):
			_remove_double())
	seq.tween_interval(2.3)
	seq.tween_callback(_remove_double)


func _remove_double() -> void:
	if is_instance_valid(_figure):
		Game.play_at(Sfx.click(), _figure.global_position + Vector3.UP, -3.0)
		_figure.queue_free()
		_figure = null


func _listen() -> void:
	if main.busy or phase == Phase.DONE:
		return
	if Game.day == 3 and phase == Phase.CHOICE:
		_decide(true)
		return
	if Game.day == 7:
		Game.say_once("sit",tr("В больнице я сидел на полу. Она узнала меня по развязанному шнурку."),Game.THOUGHT,5.2)
		return
	if phase != Phase.IDLE or Game.day not in [3, 6] or Game.has_open_task("phone"):
		return
	phase = Phase.LISTENING
	_hush(8.0)
	door.prompt = tr("С той стороны…")
	door.approach()
	if Game.day == 6:
		main.player.input_locked = true
		main.hud.set_ingame(false)
		main.phone.silence_for_door()
		main.hud.clear_messages()
		_landing = Landing.new()
		add_child(_landing)
		var peek := create_tween()
		peek.tween_interval(1.1)
		for i in 3:
			if i > 0:
				peek.tween_interval(Game.knock[i - 1])
			peek.tween_callback(_landing.beat)
		peek.tween_interval(1.6)
		peek.tween_callback(_peephole)
		return
	main.player.at_door = true
	var seq := play_pattern(Vector3.ZERO, 0.0, true)
	seq.tween_interval(0.65)
	if Game.day == 3:
		seq.tween_callback(door.wet_steps)
		seq.tween_callback(func():
			phase = Phase.CHOICE
			door.prompt = tr("E — постучать в ответ"))


func _decide(answer: bool) -> void:
	phase = Phase.DONE
	Game.answered_door = answer
	Game.save_day(Game.day)
	Game.report("door")
	if not Game.tape_found:
		Game.write_foreign(tr("Пост 08 · На пульте появилась запись 05. Время совпадает со стуком у двери № 48."))
	door.prompt = ""
	if answer:
		door.tap(true)
		Game.play_at(Sfx.unlock(), door.global_position + Vector3.UP, -2.0)
		Game.write_foreign(tr("Открыл. Коврик вытряхнул. Тебе оставить ужин?"))
		Game.add_fear(12.0)
	else:
		door.release()
		Game.say(tr("Ушёл, не ответив. До самого поворота слышал, как он пробует ручку."))


func _peephole() -> void:
	main.player.camera.make_current()
	_landing.queue_free()
	main.hud.set_ingame(true)
	main.player.input_locked = false
	phase = Phase.DONE
	door.prompt = ""
	Game.report("threshold")
	main.player.flicker(0.35)
	if Game.answered_door:
		_show_double(Vector3(Level.SHAFT_X + 2.05, Level.ROOM_Y, Level.SHAFT_Z - 0.15))
		Game.write_foreign(tr("Я вытер ноги. Как ты просил."))
	else:
		door.release()
		Game.say(tr("В глазке спина в моей куртке. Он стоит вплотную к двери. Затылком ко мне."))
	var duration := main.phone.play_voice("m_home_wait")
	Game.say(tr("Он научился стучать. А ждать так и не научился."), WallPhone.MASHA, maxf(4.0, duration))


func _process(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	if main.busy or main.state != "playing":
		return
	var p := main.player.global_position
	match Game.day:
		2:
			if is_instance_valid(_figure):
				_figure_time -= delta
				var watched := main.player.is_looking_at(_figure.global_position + Vector3.UP * 1.5, .76)
				if watched and not _seen_at_sensor:
					_seen_at_sensor = true
					_figure_time = 2.3
				if _figure_time <= 0 or (_seen_at_sensor and not watched) or p.distance_to(_figure.global_position) < 3.0:
					_remove_double()
		3:
			var left := p.distance_to(door.global_position) > 3.2
			if left or _quiet <= 0.0:
				main.player.at_door = false
			if phase == Phase.CHOICE and left:
				_decide(false)
		4:
			if _briefing_pending and not main.surveillance.active and not main.dispatcher.speaking \
					and (main.player.climbing or not main.phone.busy()):
				_briefing_pending = false
				main.dispatcher.briefing(4)
		6:
			if not _tea_seen and not main.phone._voice.playing and not main.surveillance.active and phase == Phase.IDLE:
				var cup := main.post.tea_position()
				if p.distance_squared_to(cup) < 4.0 and main.player.is_looking_at(cup,.87):
					_tea_seen = true
					main.haunting.speak("m_desk",tr("Пап, чай остынет. Ты вон там сидел. Спиной ко мне."))
		5:
			if main.collapsing:
				_escape(p)
		7:
			_pass_indicator(p)
			_last_door(p, delta)


func _escape(p: Vector3) -> void:
	if not _arrived:
		_arrived = true
		door.prompt = tr("Изнутри кто-то держит ручку")
		door.approach()
		play_pattern(Vector3.ZERO, 0.0, true)
		if Game.filed_by_hand:
			Game.write_foreign(tr("03:40. Зря ты зачеркнул. Я всё равно доложил за тебя."))
		else:
			Game.write_foreign(tr("Скажи ему, где ты. Он откроет с твоей стороны."))
	var fraction := (p.z - Level.GRATE_Z) / (Level.TUN_Z0 - Level.GRATE_Z)
	if _return_echo < 3 and fraction > [0.24, 0.53, 0.81][_return_echo]:
		_return_echo += 1
		_hush(5.0)
		var distance := 16.0 / _return_echo
		play_pattern(p + Vector3(0, 1.5, -distance))
		main.level.flicker_lamp_near(p + Vector3(0, 0, 4), 1.2)
		if _return_echo == 3:
			Game.write_foreign(tr("Я уже наверху. Подержать люк?"))


## Те же этажные табло, что в глазке. С каждым этажом квартира ближе.
## Место под табло всегда на основном пути. Сохраняется номер этажа, без произвольных координат.
static func lift_stop(floor_number: int) -> Vector3:
	return Vector3(Level.TUN_CX,Level.FLOOR_Y+.09,Level.TUN_Z0-floor_number*Level.FLOOR_DISTANCE+10.0)


func _build_indicators() -> void:
	_floor_index = Game.lift_floor
	var steel := ProcTex.flat(Color(0.13, 0.14, 0.14), 0.6, 0.4)
	var glass := ProcTex.flat(Color(0.03, 0.03, 0.025))
	for floor_number in range(1, 5):
		var board := Node3D.new()
		board.position = lift_stop(floor_number) + Vector3(0,2.51,-7)
		add_child(board)
		Geo.box(board, Vector3.ZERO, Vector3(0.78, 0.32, 0.15), steel, false)
		Geo.box(board, Vector3(0, 0, 0.08), Vector3(0.72, 0.26, 0.02), glass, false)
		for x in [-0.29, 0.29]:
			Geo.cylinder(board, Vector3(x, 0.46, 0), 0.012, 0.65, steel)
		var digits := Geo.label(board, Vector3(0, 0, 0.095), "↑  0%d" % floor_number, 0, 48, Color(1.0, 0.36, 0.08), false, 0.004)
		digits.font = HudWidgets.mono()
		_floors.append(board)


func _pass_indicator(p: Vector3) -> void:
	if _floor_index >= _floors.size() or absf(p.x - Level.TUN_CX) > Level.TUN_HW + 0.15:
		return
	var at := _floors[_floor_index].global_position
	if absf(p.y-Level.FLOOR_Y)>2.0 or p.z > at.z + 7.0:
		return
	_floor_index += 1
	if Game.active_run and _floor_index > Game.lift_floor:
		Game.lift_floor = _floor_index
		Game.save_day(Game.LAST_DAY)
	_hush(4.0)
	Game.play_at(Sfx.unlock(), at, -3.0)
	match _floor_index:
		1:
			Game.say(tr("Табло нашего лифта. Один этаж."))
		2:
			Game.play_at(Sfx.phone(), at + Vector3(2, -1, 0), -6.0)
		3:
			play_pattern(at + Vector3(0, -1, 6), -1.0)
		4:
			Game.say(tr("Четвёртый этаж. От лифта налево."))


func _last_door(p: Vector3, delta: float) -> void:
	if phase == Phase.DONE:
		return
	var dist := p.distance_to(door.global_position)
	if not _arrived and dist < 10.0:
		_arrived = true
		_hush(8.0)
		main.stalker.hide_now()
		door.approach()
		door.prompt = tr("E — прислушаться")
		door.slide_pencil()
		play_pattern(Vector3.ZERO, 0.0, true)
	if not _arrived:
		return
	var player := main.player
	var lit := player.has_light()
	if dist < 2.45:
		_near_door += delta
		var state := int(player.crouching) + 2 * int(lit)
		if _light_state != state:
			_light_state = state
			door.remember(player.crouching,not lit)
		if _near_door > 10.0 and lit:
			Game.say_once("glare", tr("В больнице из-под двери тоже било белым. Маша зажмурилась."),Game.THOUGHT,4.0)
		if _near_door > 16.0 and not player.crouching:
			Game.say_once("floor",tr("Вижу край её тапочки, только если опущусь к самому полу."),Game.THOUGHT)
	if dist > 2.45 or lit or not player.crouching or player.velocity.length_squared() > 0.04:
		if _still > 0.0:
			door.prompt = tr("E — прислушаться")
		_still = 0.0
		_echoes = 0
		return
	if _still == 0.0:
		door.prompt = "…"
		main.stalker.hide_now()
		_hush(9.0)
	_still += delta
	# Если на платформе ответили, двойник уже знает и четвёртый удар.
	var count := 4 if Game.answered_door else 3
	var times := [0.6, 0.6 + Game.knock.x, 0.6 + Game.knock.x + Game.knock.y, 1.6 + Game.knock.x + Game.knock.y]
	if _echoes < count and _still >= times[_echoes]:
		door.pulse_seam()
		Game.play_at(Sfx.door_tap(_echoes == 3), p + door.basis.z * (4.0 - _echoes) + Vector3.UP, -3.0 + _echoes)
		_echoes += 1
	if _still >= float(times[count - 1]) + 2.2:
		phase = Phase.DONE
		door.release()
		door.tap(true)
		main.ending_home()
