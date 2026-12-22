extends SceneTree
## Пятый канал. Запускать с временным XDG_DATA_HOME.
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


func _press(id: String, x: float, z: float) -> void:
	if not main.room.points.has(id):
		_check(false, "Нет точки " + id)
		return
	player.position = Vector3(x, 0.02, z)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	var vector: Vector3 = main.room.points[id].position - player.position - Vector3.UP * player.head.position.y
	player.debug_look(atan2(vector.y, Vector2(vector.x, vector.z).length()), atan2(-vector.x, -vector.z))
	for frame in 6:
		await process_frame
	_check(player._target == main.room.points[id], "Недоступно " + id)
	await _key("interact")
	print("USE ", main.place, " ", id)


func _run() -> void:
	var game = root.get_node("Game")
	game.save_day(4)
	var before := FileAccess.get_file_as_bytes(game.SAVE_PATH)
	var previously_found: bool = game.tape_found
	game.trace_channel(true)
	if game.tape_found != previously_found:
		push_error("Гибель открыла пятую камеру")
		quit(1)
		return
	game.trace_channel()
	main = load("res://scenes/archive.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	player = main.player
	await create_timer(0.7).timeout
	await _key("ui_cancel")
	_check(paused, "Пауза")
	await _key("ui_cancel")
	_check(not paused, "Снять паузу")
	player.hold("radio")
	await _key("inspect")
	_check(player.hands.inspecting and player.input_locked, "Осмотр предмета")
	player.hands.turn(Vector2(17, 8))
	await _key("ui_cancel")
	_check(not player.input_locked and not paused, "Выход из осмотра")
	await _key("inspect")
	player.input_locked = true
	_check(not player.hands.inspecting and player.input_locked, "Сюжетная блокировка при осмотре")
	player.input_locked = false
	await _press("door", 0, -13.1)
	_check(not main.busy, "Открыта запертая дверь")
	await _press("power", 1.48, -4.78)
	await _press("door", 0, -13.1)
	await create_timer(1.7).timeout
	await _press("list", -0.6, -0.79)
	await _press("mask", 0.6, -0.79)
	await _press("door", 0, -5.24)
	await create_timer(1.7).timeout
	_check(main.mask_on and main._visor.visible, "Маска")
	player.hold("map")
	_check(player.held() != "map", "В архиве оказалась карта основной смены")
	player.hold("radio")
	player.use_item()
	_check(main._caption_time > 0, "Рация в затопленном зале")
	Input.action_press("run")
	Input.action_press("move_forward")
	await create_timer(2.1).timeout
	Input.action_release("move_forward")
	Input.action_release("run")
	_check(main._drag > 0.0, "Тень не реагирует на бег")
	await create_timer(1.5).timeout
	_check(main._drag <= 0.0 and main._wake == 0.0, "Не отпускает тень")
	await _press("pump", -2.44, 2.1)
	await create_timer(4.5).timeout
	await _press("door", 0, -10.28)
	await create_timer(1.7).timeout
	_check(player.duct, "Воздуховод")
	await _press("stop", 0, 0.97)
	await create_timer(1.6).timeout
	Input.action_press("move_forward")
	await create_timer(3.0).timeout
	Input.action_release("move_forward")
	_check(player.position.z < -1.6, "Проход мимо вентилятора")
	await _press("hatch", 0, -6.14)
	await create_timer(11.45).timeout
	_check(main.place == 4 and not main.mask_on and not player.duct, "Станция")
	player.rotation.y = PI
	Input.action_press("move_forward")
	await create_timer(3.5).timeout
	Input.action_release("move_forward")
	await create_timer(0.7).timeout
	_check(main.place == 5, "Посадка в вагон")
	_check(main.room.flat.empty_bed.visible and not main.room.flat.bed.visible, "На кровати уже спят")
	await _press("knock", 0, -3.22)
	player.position = Vector3(0.7, 0.02, 2.7)
	await create_timer(main._pattern_time + 8.4).timeout
	_check(main.ending == "", "Ожидание вдали от двери")
	player.position = Vector3(0, 0.02, -3.22)
	await create_timer(main._pattern_time + 8.4).timeout
	_check(main.room.flat.bed.visible and not main.room.flat.empty_bed.visible, "Маша не вернулась")
	_check(main.ending == "home", "Первая развязка")
	main.queue_free()
	await process_frame
	await process_frame
	main = load("res://scenes/archive.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	player = main.player
	main._load_place(5)
	await _press("knock", 0, -3.22)
	await create_timer(main._pattern_time + 0.35).timeout
	await _press("knock", 0, -3.22)
	_check(main.ending == "relief", "Вторая развязка")
	_check(before == FileAccess.get_file_as_bytes(game.SAVE_PATH), "Изменилось сохранение")
	main.queue_free()
	for i in 26:
		await process_frame
		OS.delay_msec(15)
	print("CHANNEL FAILED" if failed else "CHANNEL OK")
	quit(1 if failed else 0)
