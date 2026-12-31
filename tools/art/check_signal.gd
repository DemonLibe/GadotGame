extends SceneTree
## Temporary profile only. Run at 30 fixed frames per second.
var failed := false
var events := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	var game = root.get_node("Game")
	if FileAccess.file_exists(game.SAVE_PATH):
		push_error("Для проверки нужен пустой профиль")
		quit(1)
		return
	game.pending_day = 1
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._smoke = true
	await create_timer(5.5).timeout
	var p = main.player
	var dial = p.bearing
	var music = main.score
	_check(music.playing and music.bus == "Music", "Нет музыки")
	for i in music.mix.stream_count:
		var part = music.mix.get_sync_stream(i)
		_check(part.loop and absf(part.get_length() - (96.0 if i == 0 else 48.0)) < 0.1, "Длина партии или зацикливание")
	p.flashlight_on = false
	var power = p.battery
	Input.action_press("listen")
	await create_timer(0.65).timeout
	_check(dial.visible and p.listening and not dial.threat and p.battery < power, "Питание прибора")
	_check(dial.waypoint.distance_to(main.radio.global_position) < 1.8, "Цель в дежурке")
	var angle = dial.needle.rotation.z
	p.rotate_y(PI / 2)
	await create_timer(0.6).timeout
	_check(absf(angle_difference(angle, dial.needle.rotation.z)) > 1.3, "Стрелка не повернулась")
	paused = true
	power = p.battery
	await create_timer(0.4).timeout
	_check(p.battery == power, "Расход батареи на паузе")
	paused = false
	p.battery = 0.0
	await process_frame
	await process_frame
	_check(not p.listening, "Прибор без заряда")
	Input.action_release("listen")
	p.battery = 50
	p.start_climb(main.ladder)
	await create_timer(0.25).timeout
	var y = p.hands.left.position.y
	await create_timer(0.3).timeout
	_check(p.hands.left.visible and p.hands.right.visible and is_equal_approx(y, p.hands.left.position.y), "Руки в покое на лестнице")
	Input.action_press("move_back")
	await create_timer(0.33).timeout
	Input.action_release("move_back")
	_check(absf(y - p.hands.left.position.y) > 0.04, "Перехват перекладины")
	p.stop_climb(main.BOTTOM_SPAWN)
	game.build_tasks(3)
	game.extra_task = "valves"
	main.start_day(3)
	await create_timer(5.5).timeout
	_check(music.theme == 3 and music.mix.get_sync_stream(0).resource_path.ends_with("/night3.ogg"), "Тема смены")
	_check(main.generator.running and not game.has_open_task("generator") and game.has_open_task("engine_echo"), "Дизель третьей смены")
	p.position = main.generator.position + Vector3.RIGHT * 1.6
	p.canisters = 1
	main.generator.hold_interact(p, 2.0)
	main.generator.hold_cancel()
	_check(not main.generator.running and p.canisters == 1, "Нельзя заглушить дизель с канистрой")
	await create_timer(1.0).timeout
	main.generator.run()
	await create_timer(4.8).timeout
	_check(game.has_open_task("engine_echo"), "Запущенный дизель не прервал ответ")
	main.generator.hold_interact(p, 2.0)
	main.generator.hold_cancel()
	await create_timer(6.0).timeout
	_check(not game.has_open_task("engine_echo"), "Нет ответа из-за стены")
	main.generator.run()
	var valves = get_nodes_in_group("valves")
	_check(valves.size() == 3, "Не появились задвижки")
	for valve in valves:
		if valve.index == game.valve_order[0]:
			valve.hold_interact(p, 0.75)
			_check(absf(valve._wheel.rotation.z) > 1.4, "Маховик не повернулся")
			valve.hold_cancel()
			_check(is_zero_approx(valve._wheel.rotation.z), "Сброс задвижки")
	var trolley = main.trolley
	p.position = Vector3(1.2, -14.96, -187)
	p.debug_look(0, 0)
	p.flashlight_on = false
	main.stalker.hunt(p.position + Vector3(0, 0, -11), 5)
	Input.action_press("listen")
	await create_timer(0.56).timeout
	_check(dial.threat and dial.distance < 12 and dial._red.material_override == dial._alarm, "Тревога")
	_check(music._duck > 0, "Музыка мешает пеленгу")
	Input.action_release("listen")
	main.stalker.hide_now()
	await create_timer(0.4).timeout
	var radio = main.dispatcher
	radio.stop()
	radio.tune()
	var charge = p.battery
	radio.radio_pressed(3)
	_check(radio.channel == 47 and is_equal_approx(p.battery, charge - 3.0), "Резервная частота")
	radio.stop()
	radio.tune()
	radio.radio_pressed(3)
	_check(radio._false_calls == 1 and game.has_open_task("return"), "Подмена диспетчера")
	radio.tune()
	radio.stop()
	_check(radio.channel == 8, "Возврат к диспетчеру")
	main.stalker.hunt(p.position + Vector3.FORWARD * 13, 3)
	var sound = main.stalker.position + Vector3.FORWARD * 4
	main.stalker._on_noise(sound, 16)
	main.stalker._on_noise(p.position, 2)
	_check(main.stalker._goal.is_equal_approx(sound), "Громкий стук теряется за тихим шагом")
	main.stalker.hide_now()
	_check(not dial.visible, "Прибор не убран")
	trolley.interact(p)
	Input.action_press("move_forward")
	await create_timer(2.4).timeout
	Input.action_release("move_forward")
	_check(absf(trolley.speed) > 2.8 and trolley.position.z < trolley.HOME_Z - 1.0, "Дрезина не разогналась")
	_check(trolley._wheels.size() == 4 and absf(trolley._lever.rotation.x) > 0.001, "Привод")
	_check(p.hands.left.global_position.distance_to(trolley.hand_grip(true)) < 0.035, "Рука на рычаге")
	var wheel_basis = trolley._wheels[0].basis
	game.noise_made.connect(func(_pos, radius):
		if is_equal_approx(radius, 22.0):
			events += 1)
	p.stamina = 0.0
	Input.action_press("jump")
	await create_timer(0.8).timeout
	_check(trolley.braking and is_zero_approx(trolley.speed) and events == 1, "Экстренное торможение")
	_check(not trolley._wheels[0].basis.is_equal_approx(wheel_basis), "Колесо не вращается")
	_check(p.hands.left.global_position.distance_to(trolley.hand_grip(true)) < 0.035, "Рука на тормозе")
	Input.action_release("jump")
	trolley.interact(p)
	await create_timer(0.4).timeout
	_check(p.riding == null and not trolley.braking, "Сход с дрезины")
	main.ambience.silence(2.0)
	await create_timer(0.55).timeout
	_check(music.mix.get_sync_stream_volume(1) < -50, "Нет тишины")
	game.build_tasks(4)
	main.start_day(4)
	await create_timer(5.5).timeout
	_check(main.hatch.is_open and p.has_radio and game.task_target("radio") == 0, "Повторное получение рации")
	for kind in ["generator", "water"]:
		game.report(kind)
	p.position = main.BOTTOM_SPAWN
	var token = main._first_pickup("token")
	_check(token != null and dial._objective(p).distance_to(token.global_position) < 0.01, "Пеленг жетона")
	for task in game.tasks:
		if task.kind != "return":
			game.report(task.kind, task.target)
	p.position = main.level.lower.center(main.level.lower.goal)
	dial.sample(p)
	_check(not dial.local_action and dial.distance > 1, "Рация не работает в старой линии")
	p.position = main.BOTTOM_SPAWN
	dial.sample(p)
	_check(dial.local_action and is_zero_approx(dial.distance), "Можно доложить без подъёма")
	game.build_tasks(5)
	for task in game.tasks:
		if task.kind not in ["return", "generator"]:
			game.report(task.kind, task.target)
	_check(game.has_open_task("generator") and game.all_done(), "Дизель обязателен в пятой смене")
	game.build_tasks(3)
	game.checkpoint_day = 3
	game.completed.assign(["generator"])
	_check(game.restore_work(3, true) and game.has_open_task("engine_echo"), "Потеря старой контрольной точки")
	main.queue_free()
	for i in 48:
		await process_frame
		OS.delay_msec(15)
	print("SIGNAL FAILED" if failed else "SIGNAL OK")
	quit(1 if failed else 0)
