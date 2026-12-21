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
