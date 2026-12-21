extends SceneTree
## Проверка обстановки из корня проекта. Запускать с временным каталогом данных (см. README).

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, error: String) -> void:
	if not condition:
		failed = true
		push_error(error)


func _clearance(level) -> void:
	var pieces := get_nodes_in_group("tunnel_litter")
	_check(not pieces.is_empty(), "В штольнях нет обломков")
	var closest := INF
	var farthest := 0.0
	for item: MeshInstance3D in pieces:
		var bounds := item.get_aabb()
		var base := (item.global_transform * bounds).position.y
		_check(absf(base - level.FLOOR_Y - 0.003) < level.BRANCH_DROP + 0.001, "Высота обломка %s" % base)
		for j in 8:
			var point := item.global_transform * bounds.get_endpoint(j)
			var dist: float = level._nearest_segment(point)["dist"]
			closest = minf(closest, dist)
			farthest = maxf(farthest, dist)
	print("Сеть ", level.net_seed, ", объектов ", pieces.size(), ", от оси ", closest, " … ", farthest)
	_check(closest >= 0.96, "Перекрыта середина пути")
	_check(farthest <= 1.73, "Обломок выходит за стенку тоннеля")


func _run() -> void:
	root.get_node("Game").pending_day = 1
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._smoke = true
	await create_timer(5.5).timeout
	_clearance(main.level)
	var player = main.player
	player.input_locked = false
	await _check_post(main)
	player.global_position = Vector3(-1.05, main.level.FLOOR_Y + 0.1, -34)
	player.rotation = Vector3.ZERO
	player.debug_look(0.0, 0.0)
	Input.action_press("move_forward")
	for tick in 360:
		await physics_frame
		if player.global_position.z < -44.4:
			break
	Input.action_release("move_forward")
	_check(player.global_position.z < -44.4, "Проход к дизелю перекрыт %s" % player.global_position)
	await _aim(player, main.generator.to_global(Vector3(0, 0.57, 0.51)), main.generator)
	player.rotation = Vector3.ZERO
	player.debug_look(0.0, 0.0)
	Input.action_press("move_forward")
	for tick in 160:
		await physics_frame
		if player.global_position.z < -48.4:
			break
	Input.action_release("move_forward")
	_check(player.global_position.z < -48.4, "Проход к ключу перекрыт %s" % player.global_position)
	var key = main.signal_story.key
	await _aim(player, key.global_position + Vector3.BACK * 0.15, key)
	var room: Dictionary = main.level.rooms[main.level.story_rooms[0]]
	var note = null
	for obj in get_nodes_in_group("day_objects"):
		if obj.get("note_id") == "n1":
			note = obj
			break
	_check(note != null, "Нет записки первой смены")
	if note:
		player.global_position = room.center + room.basis * Vector3(0, 0.1, 1.55)
		for tick in 8:
			await physics_frame
		await _aim(player, note.global_position + Vector3.UP * 0.04, note)
	main.queue_free()
	# Даже при фиксированном FPS аудиопоток освобождается в реальном времени.
	for tick in 12:
		await process_frame
		OS.delay_msec(15)
	if not failed:
		print("ART OK")
	quit(1 if failed else 0)


func _aim(player, at: Vector3, expected) -> void:
	player.rotation = Vector3.ZERO
	var to_target: Vector3 = at - player.camera.global_position
	player.debug_look(atan2(to_target.y, Vector2(to_target.x, to_target.z).length()), atan2(-to_target.x, -to_target.z))
	for tick in 6:
		await physics_frame
	print("Позиция ", player.global_position, ", цель ", player._target)
	_check(player._target == expected, "Объект недоступен с прохода %s" % expected)


func _check_post(main) -> void:
	var player = main.player
	var origin := Vector3(main.level.SHAFT_X, main.level.ROOM_Y, main.level.SHAFT_Z)
	var post = main.level.get_node("DutyPost")
	player.rotation = Vector3.ZERO
	player.debug_look(0.0, 0.0)
	Input.action_press("move_forward")
	for tick in 160:
		await physics_frame
		if player.global_position.z < origin.z - 1.15:
			break
	Input.action_release("move_forward")
	# После отпускания клавиши игрок ещё тормозит, а голова покачивается.
	for tick in 20:
		await physics_frame
	_check(player.global_position.z < origin.z - 1.15, "Закрыт проход от входа к столу")
	await _aim(player, main.radio.global_position + Vector3.UP * 0.10, main.radio)
	await _aim(player, main.journal.global_position + Vector3.UP * 0.80, main.journal)
	player.global_position = origin + Vector3(1.95, 0.06, 0.86)
	await _aim(player, main.phone.global_position, main.phone)
	var letter = null
	for obj in get_nodes_in_group("day_objects"):
		if obj.get("note_id") == "masha":
			letter = obj
			break
	_check(letter != null, "Письмо не появилось")
	if letter:
		player.global_position = origin + Vector3(-1.94, 0.06, 0.34)
		await _aim(player, letter.global_position + Vector3.UP * 0.04, letter)
	player.global_position = origin + Vector3(0, 0.06, 1.69)
	await _aim(player, origin + Vector3(0, 0.063, 0.47), main.hatch)
	var closed: Color = post._lid.emission
	var stopped: Color = post._power.emission
	main.hatch.set_open(true)
	main.generator.run()
	await process_frame
	await process_frame
	_check(post._lid.emission != closed, "Не сработал индикатор люка")
	_check(post._power.emission != stopped, "Не сработал индикатор питания")
	main.hatch.set_open(false)
	main.generator.stall()
	await process_frame
	await process_frame
	_check(post._lid.emission == closed and post._power.emission == stopped, "Показания пульта не сбрасываются")
	print("POST ", "FAIL" if failed else "OK")
