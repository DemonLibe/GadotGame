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
			if not task.get("optional",false):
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
	# Даже если ползун вышел из бокового хода, он должен убежать от гнезда.
	var crawler = m.spawn_crawler(Vector3(l.TUN_CX,l.FLOOR_Y,l.GRATE_Z+7.0))
	crawler.state = "chase"
	await create_timer(.65).timeout
	_check(crawler.state == "retreat" and crawler.position.z > l.GRATE_Z+7.0, "Ползун не испугался решётки")
	Input.action_press("move_forward")
	for i in 1200:
		await physics_frame
		if m.collapsing:
			break
	Input.action_release("move_forward")
	_check(m.collapsing and m.stalker.is_chasing(),"Нет погони после решётки")
	_check(m.stalker._anchors.size() == 2, "Отсутствует каска или ремни")
	# После skeleton_updated Godot отменяет временный наклон SkeletonModifier3D.
	# Проверяем обе привязки в каждом кадре итоговой позы, в том числе в наклоне.
	var rig = m.stalker._pose.get_skeleton()
	var report := {"frames":0, "leaning":0, "detached":0}
	var verify_gear := func():
		report.frames += 1
		if m.stalker._pose.bend > .01:
			report.leaning += 1
		for index in m.stalker._anchors:
			var anchor = m.stalker._anchors[index]
			if anchor.get_parent() != rig or not anchor.transform.is_equal_approx(rig.get_bone_global_pose(index)):
				report.detached += 1
	rig.skeleton_updated.connect(verify_gear)
	p.flashlight_on = true
	await create_timer(6.2).timeout
	rig.skeleton_updated.disconnect(verify_gear)
	print("GEAR ", report)
	_check(report.frames > 0 and report.leaning > 0, "Нет кадров с наклоном корпуса")
	_check(report.detached == 0, "Нарушена привязка к скелету")
	_check(m.stalker._flash_delay > 0 and p.health == 100,"Луч не остановил погоню")
	p.flashlight_on = false
	for i in 120:
		if p.health < 100:
			break
		await create_timer(.1).timeout
	_check(p.health == 58 and m.stalker._recoil > 0,"Первый удар преследователя")
	print("HEALTH ", p.health)
	p.rotation.y = PI
	Input.action_press("run")
	Input.action_press("move_forward")
	await create_timer(2.2).timeout
	Input.action_release("move_forward")
	Input.action_release("run")
	var gap: float = p.global_position.distance_to(m.stalker.global_position)
	print("SPRINT ", gap)
	_check(gap > 10.0 and p.health == 58, "Нет времени оторваться после удара")
	p.velocity = Vector3.ZERO
	p.position = Vector3(l.TUN_CX,l.FLOOR_Y+.05,-45)
	await create_timer(.5).timeout
	_check(not m.stalker.visible and not m.stalker.is_chasing(),"Не отпускает на станции")
	_check(not m.hatch.is_open and m._post.jack.live, "Люк открылся без доклада")
	m.dispatcher.radio_pressed(5)
	var at: Vector3 = m._post.jack.global_position
	p.position = Vector3(.86,l.FLOOR_Y+.02,-45.58)
	p.rotation = Vector3.ZERO
	var v: Vector3 = at - p.position - Vector3.UP*p.head.position.y
	p.debug_look(atan2(v.y,Vector2(v.x,v.z).length()),atan2(-v.x,-v.z))
	await create_timer(1.35).timeout
	_check(m.hatch.is_open and m._post._replied and m.collapsing, "Нет окна для отключения поста")
	_check(p._target == m._post.jack,"Луч не попадает в штекер")
	var action := InputEventAction.new()
	action.action = "interact"
	action.pressed = true
	Input.parse_input_event(action)
	await process_frame
	await process_frame
	action = action.duplicate()
	action.pressed = false
	Input.parse_input_event(action)
	await create_timer(1.1).timeout
	_check(game.line_cut and not m._reported and not m.hatch.is_open and not m._post.worker.visible, "Не отозван доклад")
	m.dispatcher.radio_pressed(5)
	_check(not m._reported, "Рация работает без кабеля")
	p.position = Vector3(l.SHAFT_X,l.FLOOR_Y+.05,l.SHAFT_Z-.78)
	m.ladder.interact(p)
	Input.action_press("move_forward")
	await create_timer(10.2).timeout
	Input.action_release("move_forward")
	_check(m.hatch.is_open and not p.climbing and p.position.y >= l.ROOM_Y-.1 and not m.collapsing, "Не выбраться из шахты")
	await create_timer(16.0).timeout
	_check(game.day == 6 and m.phone.is_ringing() and m.phone._calls[0][0] == "m_call", "Нет нового звонка")
	game.line_cut = false
	_check(game.load_day() == 6 and game.line_cut, "Кабель забыт после загрузки")
	m.dispatcher.stop()
	m.queue_free()
	await process_frame
	print("ESCAPE FAILED" if failed else "ESCAPE OK")
	await load("res://scripts/main.gd")._quit_after_audio(self, 1 if failed else 0)
