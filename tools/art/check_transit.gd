extends SceneTree
## Дежурка → вестибюль → вагон → лестница. Временный каталог сохранений обязателен.
var failed := false
var main
var player


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error("%s / %s" % [message, player.global_position])


func _key(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func _walk(at: Vector3, yaw: float, z_end: float, timeout_ticks: int) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.debug_look(0, yaw)
	Input.action_press("move_forward")
	for tick in timeout_ticks:
		await physics_frame
		if (player.global_position.z - z_end) * signf(z_end - at.z) >= 0:
			break
	Input.action_release("move_forward")
	for tick in 17:
		await physics_frame
	print("WALK ", at, " → ", player.global_position)


func _run() -> void:
	root.get_node("Game").pending_day = 1
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._smoke = true
	await create_timer(5.5).timeout
	player = main.player
	var panel = main.surveillance
	var hall = main.concourse
	var train = hall.train
	player.global_position = Vector3(-1.85, 25.06, -33.5)
	player.rotation = Vector3.ZERO
	player.debug_look(-0.15, 0)
	for frame in 6:
		await process_frame
	_check(player._target != null and player._target.get("channel") != null, "Пульт недоступен")
	await _key("interact")
	_check(panel.active and player.input_locked, "Пульт не открыт")
	var game = root.get_node("Game")
	for channel in 4:
		_check(panel.channel == channel and root.get_camera_3d() == panel._camera, "Камера %d" % channel)
		await _key("flashlight")
		_check(not panel._light_on(), "Выключатель")
		await _key("flashlight")
		_check(panel._light_on(), "Повторное включение")
		_check(panel._replay.visible == (channel == 3) and not panel._ghost.visible, "Силуэт на неверном канале")
		await _key("move_right")
	_check(panel.channel == 0 and not panel.apartment, "До двери № 48 доступны четыре камеры")
	await _key("crank")
	_check(panel.channel == 0 and train.phase == train.Phase.WAITING, "Ранний вызов поезда")
	await _key("interact")
	await _walk(Vector3(-1, -14.93, -33.44), PI, -29, 125)
	_check(player.position.z < -30 and hall._shutter.visible, "Закрытый вход до пятой смены")
	game.day = 4
	hall.reset()
	_check(not hall.accessible, "Раннее открытие вестибюля")
	panel.open(0)
	await _key("move_left")
	_check(panel.channel == 4 and panel.apartment.visible and panel._cut > 0, "Запись у двери № 48")
	await _key("crank")
	_check(panel.channel == 4, "Вызов поезда с канала 05")
	await _key("move_right")
	_check(not game.tape_found, "Мгновенное переключение открыло архив")
	await _key("move_left")
	await create_timer(7.5).timeout
	_check(not panel.active and main.phone.is_ringing() and root.get_node("Game").tape_found, "Звонок после отключения камеры 05")
	_check(main.phone._calls.back()[0] == "m_eight", "Потерян звонок Маши")
	main.phone.stop()
	game.day = 5
	hall.reset()
	_check(hall.accessible and not hall._shutter.visible, "Зелёный сигнал пятой смены")
	panel.open(0)
	await _key("crank")
	_check(panel.channel == 2 and train.phase == train.Phase.BRAKING, "Вызов")
	await _key("interact")
	_check(not panel.active and not player.input_locked and root.get_camera_3d() == player.camera, "Выход по E")
	player.global_position = Vector3(-3.2, 25.06, -32.2)
	player.rotation = Vector3.ZERO
	player.debug_look(-0.41, PI / 2)
	for frame in 6:
		await process_frame
	_check(player._target != null and player._target.get("channel") != null, "Монитор недоступен")
	await _key("interact")
	_check(panel.active and panel.channel == 2, "Монитор")
	if not panel.active:
		panel.open(2)
	await _key("ui_cancel")
	_check(not panel.active and main.state=="playing", "Выход по Esc")
	_check(not train._gates[0].disabled, "До остановки доступ на путь должен быть закрыт")
	await _walk(Vector3(-1.0, -14.93, -33.44), PI, -20.4, 410)
	_check(player.global_position.z > -20.6, "Проход в вестибюль")
	await _walk(Vector3(-0.6, -14.96, -20.26), PI, -4.76, 460)
	_check(player.global_position.z > -5 and absf(player.global_position.y + 20.6)<0.13, "Спуск при выключенном дизеле")
	await create_timer(1.7).timeout
	_check(train.phase == train.Phase.BOARDING, "Открытие дверей")
	await _walk(Vector3(2, -20.54, -4.24), PI, -0.36, 180)
	_check(train._boarded and player.global_position.z > -0.5, "Посадка")
	await create_timer(4.0).timeout
	_check(train._heads.any(func(face):return absf(face.rotation.y) > 0.4), "Пассажиры не следят за игроком")
	_check(train.phase == train.Phase.BOARDING and train._knocks == 0, "Стоянка и стук")
	await _walk(player.global_position, 0, -4.63, 170)
	_check(player.global_position.z < -4, "Выход из вагона")
	main.generator.run()
	player.global_position = Vector3(-2.6, -19.91, -8.56)
	await create_timer(2).timeout
	print("BELT ", player.global_position)
	_check(main.generator._rpm > 60 and main.generator._fan.rotation.z != 0, "Дизель")
	var leaf = main.doors[0]
	leaf.set_open(true)
	leaf.slam()
	leaf.take_handle()
	leaf.drag(175)
	leaf.release_handle(player)
	_check(leaf.is_open and not leaf.grabbed and not leaf.jammed, "Петли двери")
	var original: Vector3 = hall._belts[0].constant_linear_velocity
	hall.reverse_left = 0.26
	await create_timer(0.1).timeout
	_check(original.dot(hall._belts[0].constant_linear_velocity)<0, "Реверс эскалатора")
	await create_timer(0.33).timeout
	_check(original.is_equal_approx(hall._belts[0].constant_linear_velocity), "Возврат эскалатора")
	_check(player.global_position.z < -9.56, "Лента не везёт вверх")
	await _walk(player.global_position, 0, -21.47, 440)
	_check(player.global_position.z < -21 and absf(player.global_position.y + 15)<0.13, "Подъём")
	_check(train.phase in [train.Phase.CLOSING, train.Phase.LEAVING], "Отправление")
	train.tick(10, player)
	_check(train.phase == train.Phase.GONE, "Перегон не освободился")
	hall.reset()
	_check(train.phase == train.Phase.WAITING and not train._gates[1].disabled, "Сброс рейса")
	root.get_node("Game").day = 5
	player.global_position=Vector3(-1, -20.56, -4)
	train.tick(0.1, player)
	_check(train.phase == train.Phase.BRAKING, "Автоматический рейс")
	var events = main.haunting
	events._ask_time()
	events._spin_chair()
	events._parallel(player.global_position)
	await create_timer(1.7).timeout
	_check(main.post.chair.rotation.y > 1.0, "Кресло не сдвинулось")
	main.stalker.hide_now()
	for z in [-84, -99, -84]:
		events._remember(Vector3(1.2, -15, z), -4.1)
	_check(events.ambush and events.running_direction < 0, "Повтор маршрута")
	events.reset(false)
	_check(not events.ambush and events._runs.is_empty(), "Сброс маршрута")
	main.queue_free()
	for tick in 24:
		await process_frame
		OS.delay_msec(15)
	if not failed:
		print("TRANSIT OK")
	quit(1 if failed else 0)
