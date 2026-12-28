extends SceneTree
## Запись камеры, соседний поезд и выход из игры на середине седьмой смены.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
	else:
		print(label, " OK")


func _load_shift(day: int):
	root.get_node("Game").pending_day = day
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene._smoke = true
	await create_timer(5.8).timeout
	return scene


func _verify_arrival(m, floor_number: int) -> void:
	var p = m.player
	var stop: Vector3 = m.signal_story.lift_stop(floor_number)
	_check(m.signal_story._floor_index == floor_number and p.position.distance_to(stop) < .3, "Reload %d" % floor_number)
	var context := "floor=%d seed=%d pos=%s hp=%s locked=%s" % [floor_number, m._net_seed, p.position, p.health, p.input_locked]
	_check(p.is_on_floor(), "Safe footing " + context)
	_check(p.health == 100, "Full health " + context)
	_check(not p.input_locked and not p.arriving, "Controls ready " + context)
	# На дистанции 13 м паук успевал увидеть свет и укусить ещё под заставкой.
	_check(not m._safe_from_lift(stop + Vector3.BACK * 13.0) and m._safe_from_lift(stop + Vector3.BACK * 40.0), "Enemy clearance %d" % floor_number)
	Input.action_press("move_forward")
	await create_timer(.72).timeout
	Input.action_release("move_forward")
	_check(p.position.z < stop.z - 1, "Can walk away %d" % floor_number)


func _run() -> void:
	var g = root.get_node("Game")
	if FileAccess.file_exists(g.SAVE_PATH) or FileAccess.file_exists(root.get_node("Meta").SAVE_PATH):
		quit(1)
		return
	g.reset_story()
	g.active_run = true
	g.network_seed = 57318
	var m = await _load_shift(1)
	var camera = m.surveillance
	var p = m.player
	p.position = Vector3(-1.63,25.05,-33.63)
	await create_timer(.55).timeout
	var end: Vector3 = p.position
	camera.open(3)
	_check(camera._replay.visible and camera._replay.position.distance_to(end) > 1, "Delayed feed")
	await create_timer(3.5).timeout
	_check(camera._replay.position.distance_to(end) < .15 and camera._replay.reach > 0, "Last frame")
	camera.close()
	_check(not camera._replay.visible and p.camera.current, "Return to first person")
	p.position = Vector3(-.78,-14.96,-36)
	await create_timer(4.6).timeout
	_check(m.siding._motor.playing and m.siding._light.visible and m.siding.vibration > 0, "Passing lights")
	m.ambience.silence(2)
	await create_timer(.3).timeout
	_check(not m.siding._motor.playing and not m.siding._light.visible and p.rail_shake == 0, "Quiet")
	m.start_day(7)
	await create_timer(5.9).timeout
	camera.open(3)
	_check(camera._ghost.visible and not camera._replay.visible, "Later shift feed")
	camera.close()
	g.answered_door = true
	var network: int = g.network_seed
	for n in [1,2]:
		p.position = m.signal_story.lift_stop(n) + Vector3.FORWARD
		await create_timer(.29).timeout
		_check(g.lift_floor == n,"Lift %d" % n)
		if n == 1:
			m.start_day(7,true)
			# Нарочно обходим радиус очистки. Укус под заставкой недопустим
			# даже при появлении врага прямо у ботинок.
			var spider = m.spawn_biter(p.position + Vector3.FORWARD*.65)
			spider._chasing = true
			spider._think = 2.0
			await create_timer(.4).timeout
			_check(p.input_locked and p.health==100 and spider._cooldown==0, "Arrival protection")
			spider.queue_free()
			await create_timer(5.4).timeout
			await _verify_arrival(m,n)
	m.queue_free()
	await process_frame
	await process_frame
	g.reset_story()
	_check(g.lift_floor == 0, "New game")
	var day: int = g.load_day()
	_check(day == 7 and g.lift_floor == 2 and g.network_seed == network and g.answered_door, "Read checkpoint")
	m = await _load_shift(day)
	p = m.player
	await _verify_arrival(m,2)
	for n in [3,4]:
		p.position = m.signal_story.lift_stop(n) + Vector3.FORWARD
		await create_timer(.29).timeout
		_check(g.lift_floor == n,"Lift %d" % n)
		m.start_day(7,true)
		await create_timer(5.8).timeout
		await _verify_arrival(m,n)
	g.save_day(1,false)
	_check(g.lift_floor == 0, "Ended run")
	m.queue_free()
	await process_frame
	print("LIFT FAILED" if failed else "LIFT OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))
