extends SceneTree
## Запуск только с отдельным XDG_DATA_HOME. Тест меняет оба файла профиля.
var failed := false
var delayed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _run() -> void:
	var game = root.get_node("Game")
	var meta = root.get_node("Meta")
	if FileAccess.file_exists(game.SAVE_PATH) or FileAccess.file_exists(meta.SAVE_PATH):
		push_error("Для проверки нужен пустой профиль")
		quit(1)
		return
	game.pending_day = 1
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._smoke = true
	await create_timer(5.5).timeout
	var player = main.player
	var key = main.signal_story.key
	key.interact(player)
	key._gap = 0.3
	key.interact(player)
	key._gap = 0.72
	key.interact(player)
	var original_seed = main._net_seed
	game.knock = game.DEFAULT_KNOCK
	_check(game.load_day() == 1 and game.active_run, "Продолжение первой смены")
	_check(game.knock.is_equal_approx(Vector2(0.3, 0.72)), "Сохранение ритма")
	_check(original_seed == game.network_seed, "Сохранение сети")
	main.after_in_shift(0.2, func(): delayed += 1)
	var before = game.shift_seconds
	paused = true
	await create_timer(0.5).timeout
	_check(delayed == 0 and before == game.shift_seconds, "Пауза")
	paused = false
	await create_timer(0.4).timeout
	_check(delayed == 1, "Отложенное событие")
	game.report("generator")
	var first = meta.money
	meta.earn(2500, "test")
	_check(meta.save_for_operation(1000) == 1000, "Перевод")
	main.after_in_shift(0.4, func(): delayed += 1)
	main.start_day(1, true)
	await create_timer(5.5).timeout
	_check(delayed == 1, "Событие из прошлой смены")
	game.report("generator")
	_check(meta.money == first + 1500 and meta.can_send() == 0, "Повторная выплата или перевод")
	var profile = ConfigFile.new()
	_check(profile.load(meta.SAVE_PATH) == OK and profile.get_value("meta", "paid").has("generator")
			and profile.get_value("meta", "sent") == 1000, "Учёт выплат на диске")
	game.build_tasks(2)
	game.extra_task = "cable"
	main.start_day(2)
	await create_timer(5.5).timeout
	_check(meta.can_send() == 1000, "Лимит следующей смены")
	var seed2 = main._net_seed
	game.extra_task = ""
	game.load_day()
	game.build_tasks(2)
	_check(game.network_seed == seed2 and game.extra_task == "cable", "Одна сеть и одно поручение")
	var cable
	for node in get_nodes_in_group("day_objects"):
		if node.get("kind") == "cable":
			cable = node
			break
	_check(cable != null, "Нет кабеля")
	if cable:
		_check(cable.global_position.z >= -180.0, "Кабель слишком далеко")
		main.generator.run()
		var health = player.health
		for i in 60:
			cable.hold_interact(player, 1.0 / 60.0)
		_check(player.health == health - 15.0, "Урон зависит от частоты кадров")
		cable.hold_cancel()
		main.generator.stall()
		cable.hold_interact(player, 3.2)
		_check(cable.done and not game.has_open_task("cable"), "Ремонт после отключения")
		_check(not main.hud._map._show_mark([cable.position, "", "cable"]), "Метка выполненной задачи")
	player.global_position = Vector3(0, -15, -45)
	player.air = 50
	main._update_air(1)
	_check(player.air > 50, "Станция без питания")
	player.global_position.z = -145
	main.collapsing = true
	main._update_air(2)
	_check(player.air > 62, "Сквозняк при обвале")
	main.collapsing = false
	var pickup = main._lower_pickup("key", 2, player.global_position, "", "test_key")
	pickup.interact(player)
	player.keys.clear()
	_check(main._lower_pickup("key", 2, player.global_position, "", "test_key") != null, "Потерян ключ")
	main.phone.channel_call()
	main.phone.silence_for_door()
	_check(main.phone._calls.size() == 1 and main.phone._ring_again > 0, "Пропал звонок у глазка")
	main.start_day(3)
	await create_timer(5.5).timeout
	var lower = main.level.lower
	var route = lower._path(lower.ENTRY, lower.goal)
	_check(route == lower.rail_route, "Колея ушла с пути до платформы")
	var posts := get_nodes_in_group("old_recorders")
	_check(posts.size() == 3, "Пропали самописцы")
	for post in posts:
		var cell = lower.cell_of(post.global_position)
		_check(route.has(cell) and not lower.locked.has(cell), "Самописец в запертой комнате")
		var n: int = game.diary.size()
		post.interact(player)
		post.interact(player)
		_check(post.printed and game.diary.size() == n+1, "Запись исчезла или продублировалась")
	_check(route.size() > 2 and lower.known_way_back(lower.goal).is_empty(), "Раскрыт неизвестный путь")
	for cell in route:
		lower.visit(lower.center(cell))
	_check(lower.known_way_back(lower.goal).size() == route.size(), "Обратный путь к пролому")
	var ear: Vector3 = lower.center(route[0])
	var sound: Vector3 = lower.center(route[1])
	_check(main.level.noise_distance(ear, sound, 7.0) <= 7.0, "Шагов не слышно в проходе")
	lower._unlink(route[0], route[1])
	_check(main.level.noise_distance(ear, sound, 7.0) > 7.0, "Шаги прошли сквозь завал")
	_check(lower.known_way_back(lower.goal).is_empty(), "Маршрут через обвал")
	game.answered_door = true
	main._finish("test")
	game.knock = game.DEFAULT_KNOCK
	game.answered_door = false
	game.load_day()
	_check(game.answered_door and game.knock.is_equal_approx(Vector2(0.3, 0.72)), "Память архива после финала")
	_check(not game.active_run, "Завершённое прохождение")
	main.queue_free()
	for i in 26:
		await process_frame
		OS.delay_msec(15)
	print("REGRESSIONS FAILED" if failed else "REGRESSIONS OK")
	quit(1 if failed else 0)
