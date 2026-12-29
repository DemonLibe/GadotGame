extends SceneTree
## До смены и после неё. Запускать с временным XDG_DATA_HOME.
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
	print("USE ", id)


func _run() -> void:
	var game = root.get_node("Game")
	if FileAccess.file_exists(game.SAVE_PATH) or FileAccess.file_exists(root.get_node("Meta").SAVE_PATH):
		push_error("Для проверки нужен пустой профиль")
		quit(1)
		return
	game.reset_story()
	main = load("res://scenes/before.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	player = main.player
	await create_timer(.8).timeout
	await _press("bed", -.67, .64)
	_check(not main._supper, "Тарелку ещё не взяли")
	await _press("dinner", 1.65, 1.26)
	await _press("bed", -.67, .64)
	_check(main._supper, "Ужин")
	await _press("exit", 0, -3.2)
	await create_timer(.18).timeout
	await _press("exit", 0, -3.2)
	await create_timer(.86).timeout
	await _press("exit", 0, -3.2)
	var left: float = main._reply_left
	_check(main._call is AudioStreamPlayer3D and main._call.panning_strength > 0, "Голос не у кровати")
	await create_timer(maxf(2.7,left+.48)).timeout
	_check(main._ready_to_leave and game.home_signal and game.knock.y > game.knock.x, "Домашний стук")
	var rhythm: Vector2 = game.knock
	var key = load("res://scripts/props/signal_key.gd").new()
	main.add_child(key)
	for i in 3:
		key.interact(player)
		await create_timer(.23).timeout
	_check(game.knock == rhythm, "Ключ затёр домашний стук")
	main.queue_free()
	await process_frame
	game.answered_door = true
	for item in ["report", "seal", "train", "home"]:
		main = load("res://scripts/channel/curtain.gd").new()
		main.branch = item
		main.position.y = 200
		root.add_child(main)
		current_scene = main
		player = main.player
		await create_timer(2.3).timeout
		match item:
			"report":
				await _press("shoulder", -.3, .71)
			"seal":
				await _press("key", 0, -.26)
			"train":
				await _press("book", 0, 2.45)
				await _press("stop", .09, -4.81)
			"home":
				_check(main.flat.worker.visible, "Не появился гость")
				await _press("pencil", 0, -2.01)
				await _press("bed", -.74, .6)
		_check(main._done, "Исход " + item)
		await create_timer(4.5).timeout
		if item == "home":
			_check(is_instance_valid(main._lace) and main._lace.tied and main._lace._camera.current,"Шнурок")
		main.queue_free()
		await process_frame
	load("res://scripts/ext_models.gd").clear_templates()
	for i in 24:
		await process_frame
		OS.delay_msec(15)
	print("CURTAIN FAILED" if failed else "CURTAIN OK")
	await load("res://scripts/main.gd")._quit_after_audio(self, 1 if failed else 0)
