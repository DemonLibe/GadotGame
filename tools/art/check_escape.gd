extends SceneTree
## Проверяем реакцию на свет, урон и выход из погони. Только в пустом профиле.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _run() -> void:
	var game = root.get_node("Game")
	var meta = root.get_node("Meta")
	if FileAccess.file_exists(game.SAVE_PATH) or FileAccess.file_exists(meta.SAVE_PATH):
		push_error("Для проверки нужен пустой профиль")
		quit(1)
		return
	# Снабжение доступно перед спуском. Доход от текущей смены доступен со следующей.
	meta.new_run()
	for day in range(1,8):
		meta.new_shift(day)
		var sent: int = meta.save_for_operation(meta.money)
		print("TRANSFER ", day, " ", sent, " / ", meta.savings)
		game.build_tasks(day)
		for task in game.tasks:
			game.report(task.kind,task.target)
		if day < 7:
			meta.pay_once("shift",meta.shift_pay(day),"")
			var balance: int = meta.money
			meta.pay_once("shift",meta.shift_pay(day),"")
			_check(meta.money == balance,"Повторная оплата")
	_check(meta.operation_paid(), "Невозможно накопить без покупок")
	game.reset_story()
	game.pending_day = 5
	game.active_run = true
	game.network_seed = 57318
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.1).timeout
	var p = m.player
	var l = m.level
	m.radio.interact(p)
	m.generator.run()
	game.report("generator")
	p.position = Vector3(l.TUN_CX,l.FLOOR_Y+.05,l.GRATE_Z+2.55)
	p.rotation = Vector3.ZERO
	await create_timer(.65).timeout
	Input.action_press("move_forward")
	for i in 1200:
		await physics_frame
		if m.collapsing:
			break
	Input.action_release("move_forward")
	_check(m.collapsing and m.stalker.is_chasing(),"Нет погони после решётки")
	_check(m.stalker._anchors.size() == 2, "Отсутствует каска или ремни")
	p.flashlight_on = true
	await create_timer(6.2).timeout
	for index in m.stalker._anchors:
		var anchor = m.stalker._anchors[index]
		_check(anchor.transform.is_equal_approx(anchor.get_parent().get_bone_global_pose(index)), "Нарушена привязка к скелету")
	_check(m.stalker._flash_delay > 0 and p.health == 100,"Луч не остановил погоню")
	p.flashlight_on = false
	await create_timer(10.0).timeout
	_check(p.health < 100 and p.health > 0,"Ожидание без последствий")
	print("HEALTH ", p.health)
	p.position = Vector3(l.TUN_CX,l.FLOOR_Y+.05,-45)
	await create_timer(.5).timeout
	_check(not m.stalker.visible and not m.stalker.is_chasing(),"Не отпускает на станции")
	m.dispatcher.stop()
	m.queue_free()
	await process_frame
	print("ESCAPE FAILED" if failed else "ESCAPE OK")
	await load("res://scripts/main.gd")._quit_after_audio(self, 1 if failed else 0)
