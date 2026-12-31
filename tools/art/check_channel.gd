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


func _key(action) -> void:
	var event
	if action is String:
		event = InputEventAction.new()
		event.action = action
	else:
		event = InputEventKey.new()
		event.keycode = action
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
	_check(player.batteries == 2 and is_equal_approx(player.DRAIN_PER_SEC * player.drain_mult * 1200, 100.0), "Запас фонаря при старте")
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
	var discharge := Sfx.sparks() as AudioStreamWAV
	_check(discharge.loop_mode == AudioStreamWAV.LOOP_DISABLED and discharge.get_length() < 0.5, "Разряд щитка зациклен или затянут")
	_check(Sfx.sparks_loop().loop_mode == AudioStreamWAV.LOOP_FORWARD, "Пропал постоянный треск кабеля под напряжением")
	_check(main._noise.stream == discharge and main._noise.bus == &"Ambience" and main._noise.volume_db <= -15, "Громкий разряд в депо")
	_check(not main.ready_to_leave, "Не введён стук в раннем эпизоде")
	await _press("glass",1.48,-4.78)
	await create_timer(.17).timeout
	await _press("glass",1.48,-4.78)
	await create_timer(.64).timeout
	await _press("glass",1.48,-4.78)
	_check(main.ready_to_leave and main._rhythm.y > main._rhythm.x, "Не записан ритм в депо")
	await _press("door", 0, -13.1)
	await _arrive()
	var first_line: String = main._caption.text
	await _press("list", -0.6, -0.79)
	await _press("mask", 0.6, -0.79)
	_check(main.mask_on and main._voice.stream.resource_path.ends_with("file_8.ogg"), "Маска перебила запись")
	_check(main._caption.text == first_line, "Субтитры опередили голос")
	await _press("door", 0, -5.24)
	await _key("ui_cancel")
	var left: float = main._speaking
	await create_timer(left + .4).timeout
	_check(paused and is_equal_approx(main._speaking, left) and not player.input_locked, "Переход продолжился в паузе")
	await _key("ui_cancel")
	await create_timer(3.0).timeout
	_check(main._voice.stream.resource_path.ends_with("m_air.ogg") and main._caption.text != first_line, "Пропущена реплика после записи")
	await _arrive()
	_check(main.mask_on and main._visor.visible, "Маска")
	_check(main.place == 6 and game.read_episode().place == 6, "Архив и контрольная точка")
	_check(main.room.counter.text == "0 4 6" and main._speaking == 0, "Сводка раскрыла итог до просмотра")
	await _press("reel", -.68, -.82)
	var desk = main.get_node_or_null("Casebook")
	_check(paused and desk and desk.memory and desk.memory.incident, "Плёнка у щита недоступна")
	await _key("ui_cancel")
	_check(paused and not game.opened_reels.has(8), "Прерванная плёнка раскрыла итог")
	await _key("ui_cancel")
	_check(not paused, "Пульт не отпускает игрока")
	await _press("film", 1.1, -0.75)
	_check(not main.photo, "Непроявленная карточка")
	await _press("main", -1.43, -0.75)
	await _press("lamp", 0.06, -0.75)
	_check(main.room.screen.visible and not main.ready_to_leave, "Проявитель")
	await _press("gate", -0.68, -0.75)
	_check(not main.ready_to_leave and not main.room.screen.visible, "Перегрузка")
	for i in 3:
		main._use("lamp")
		main._use("lamp")
	var discharges := 0
	for source in main.get_children():
		if (source is AudioStreamPlayer or source is AudioStreamPlayer3D) and source.stream == discharge:
			discharges += 1
	_check(discharges == 1 and main._noise.max_polyphony == 1 and main._noise.volume_db <= -15, "Треск рубильников накладывается")
	await _press("lamp", 0.06, -0.75)
	_check(main.ready_to_leave, "Питание шлюза")
	await create_timer(main._speaking+.2).timeout
	await _press("tape",0,-.96)
	_check(main._speaking>0 and main._voice.stream.resource_path.ends_with("p_report.ogg"),"Не слышен доклад")
	await create_timer(main._speaking+.2).timeout
	_check(main.room.counter.text == "0 4 7" and main.ready_to_leave, "Запись сбила шлюз")
	await _press("door", 0, -4.5)
	await _arrive()
	_check(main.place == 2, "Выход в насосную")
	_check(not main._noise.playing, "Помехи перешли из архива в насосную")
	player.hold("map")
	_check(player.held() != "map", "В архиве оказалась карта основной смены")
	player.hold("radio")
	player.use_item()
	_check(main._caption_time > 0, "Рация в затопленном зале")
	_check(main._noise.bus == &"Voice" and main._noise.volume_db <= -18, "Громкие помехи рации")
	player.battery = 62
	Input.action_press("crank")
	await create_timer(1.3).timeout
	Input.action_release("crank")
	_check(main._drag > 0.0 and player.battery < 60, "Бесплатная зарядка в воде")
	await create_timer(3.0).timeout
	Input.action_press("run")
	Input.action_press("move_forward")
	await create_timer(2.1).timeout
	Input.action_release("move_forward")
	Input.action_release("run")
	_check(main._drag > 0.0, "Тень не реагирует на бег")
	await _press("pump", -2.44, 2.1)
	_check(main.room.points.has("pump"), "Тень не держит игрока")
	await create_timer(3.0).timeout
	_check(main._drag <= 0.0 and main._wake == 0.0, "Не отпускает тень")
	await _press("pump", -2.44, 2.1)
	_check(main._noise.bus == &"Ambience" and main._noise.volume_db <= -15, "Громкое шипение насоса")
	await create_timer(4.5).timeout
	await _press("door", 0, -10.28)
	await _arrive()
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
	_check(main.place == 7, "Посадка в вагон")
	await _press("tear", -0.12, -4.84)
	await create_timer(1.43).timeout
	var rider = main.room.passengers[5]
	_check(rider.ticket_half.get_parent() == rider.sleeve and rider.sleeve.rotation.x < -.95, "Оборванный билет")
	await _arrive()
	_check(main.place == 8 and not main.stamped, "Лестничная площадка")
	_check(main.room._floor_display.text == "↑  04", "Начальный этаж")
	await create_timer(2.0).timeout
	_check(main.room._floor_display.text == "↑  08" and main.room.witness.visible, "Не изменился этаж")
	await _press("post", -0.11, 0)
	await _press("door", 0, -3.84)
	await _arrive()
	_check(main.place == 5, "Квартира")
	_check(main.room.flat.empty_bed.visible and not main.room.flat.bed.visible, "На кровати уже спят")
	await _press("knock", 0, -3.22)
	player.position = Vector3(0.7, 0.02, 2.7)
	await create_timer(main._pattern_time + 8.4).timeout
	_check(main.ending == "", "Ожидание вдали от двери")
	player.position = Vector3(0, 0.02, -3.22)
	await create_timer(main._pattern_time + 8.4).timeout
	_check(main.room.flat.bed.visible and not main.room.flat.empty_bed.visible, "Маша не вернулась")
	_check(main.ending == "home" and not main.room.flat.worker.visible, "Первая развязка")
	main.queue_free()
	await process_frame
	await process_frame
	# То же ожидание, но билет на двоих без фотографии приводит гостя.
	main = load("res://scenes/archive.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	player = main.player
	main.stamped = true
	main.photo = false
	main._signed = true
	main._cut = true
	main._load_place(6)
	await _key("diary")
	await _key(KEY_F2)
	_check(game.opened_reels.has(8) and not main.get_node("Casebook")._reveal.visible, "F2 не открыл акт")
	await _key("ui_cancel")
	await process_frame
	_check(main.room.total_known and not main._kit.visible, "Нет сводки после прочтения акта")
	_check(main.room.has_node("Report"), "Нет отметки в архиве")
	await create_timer(main._speaking+.2).timeout
	await _press("tape",0,-.96)
	_check(main.room._playback != null and main.room.breakers == 0, "Катушки или питание")
	await create_timer(main._speaking+.22).timeout
	_check(main.room.counter.text == "0 4 8" and main.room._dial.text == "03:40","Счётчик не вернулся")
	_check(main._noise.stream == discharge and main._noise.volume_db <= -18, "Помехи на оборванной записи")
	main._load_place(8)
	await _press("post", -.11, 0)
	await _press("door", 0, -3.84)
	await _arrive()
	await _press("knock", 0, -3.22)
	await create_timer(main._pattern_time + 8.4).timeout
	_check(main.ending == "home" and main.room.flat.worker.visible, "Второе место без снимка")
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
	_check(game.read_episode().is_empty(), "Сброс после финала")
	main.queue_free()
	await process_frame
	await process_frame
	main = load("res://scenes/archive.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	player = main.player
	main._load_place(6)
	await _press("main", -1.43, -0.75)
	await _press("lamp", 0.06, -0.75)
	await _press("film", 1.12, -0.75)
	_check(main.photo and not main.room.screen.visible, "Не забран снимок")
	_check(main._voice.stream.resource_path.ends_with("d_count.ogg"), "Снимок оборвал сводку")
	main._load_place(7)
	main._rhythm = Vector2(.76,.38)
	main._visitor = true
	main._cut = true
	main._signed = true
	main._prior = "home"
	await _press("stamp", 0.12, -4.84)
	await create_timer(.78).timeout
	_check(not main.room.passengers[0].visible and main.room.passengers[5].visible, "Место не освободилось")
	await _arrive()
	main.queue_free()
	await process_frame
	await process_frame
	# Нельзя затереть сохранение быстрым повторным нажатием Enter.
	var menu = load("res://scripts/menu.gd").new()
	root.add_child(menu)
	menu.show_main(4)
	await process_frame
	await process_frame
	menu._restart_archive()
	await process_frame
	await process_frame
	_check(root.gui_get_focus_owner() == menu._buttons.get_child(0) and menu._buttons.get_child(0).symbol == "back", "Фокус при перезапуске")
	await _key("ui_cancel")
	_check(menu._mode == "main" and game.read_episode().get("place") == 8, "Отмена перезапуска")
	for button in menu._buttons.get_children():
		if button.symbol == "archive":
			button.pressed.emit()
	_check(game.resume_archive, "Нет продолжения эпизода")
	menu.queue_free()
	await process_frame
	main = load("res://scenes/archive.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	player = main.player
	_check(main.place == 8 and main.photo and main.stamped, "Потерян билет при загрузке")
	_check(main._visitor and main._cut and main._signed and main._prior == "home" and main._rhythm.is_equal_approx(Vector2(.76,.38)), "Сбилась запись камеры")
	await _press("post", -0.11, 0)
	await _press("door", 0, -3.84)
	await _arrive()
	await _press("knock", 0, -3.22)
	await create_timer(main._pattern_time + 8.4).timeout
	_check(main.ending == "released", "Третья развязка")
	await create_timer(1.5).timeout
	_check(not player.input_locked and player.position.z > 3.0, "После возврата билета нельзя оглядеться")
	_check(before == FileAccess.get_file_as_bytes(game.SAVE_PATH), "Изменилось сохранение")
	main.queue_free()
	for i in 26:
		await process_frame
		OS.delay_msec(15)
	print("CHANNEL FAILED" if failed else "CHANNEL OK")
	quit(1 if failed else 0)


func _arrive() -> void:
	for i in 450:
		if not main.busy:
			return
		await process_frame
	_check(false, "Переход между комнатами")
