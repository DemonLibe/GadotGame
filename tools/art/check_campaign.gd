extends SceneTree
## Новая игра с чистым профилем. Направляем камеру, идём и нажимаем клавиши.
## Смену, инвентарь, положение игрока и результаты поручений меняет сама игра.
var game
var p
var m
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	if not failed:
		failed = true
		push_error("%s / day %d / %s" % [reason,game.day,p.position if is_instance_valid(p) else Vector3.ZERO])
		quit(1)


func _press(action: String, hold := .1) -> void:
	for down in [true,false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await create_timer(hold if down else .1).timeout


func _look(ray: Vector3) -> void:
	var pitch := atan2(ray.y,Vector2(ray.x,ray.z).length())
	p.debug_look(pitch,angle_difference(p.rotation.y,atan2(-ray.x,-ray.z)))


func _walk(x: float, z: float) -> void:
	var to := Vector3(x,p.position.y,z)
	var dir: Vector3 = to - p.position
	if dir.length() < .18:
		return
	_look(dir)
	Input.action_press("move_forward")
	for tick in int(180+dir.length()*35):
		await physics_frame
		# У паутины останавливаемся, пока горелка не освободит проход.
		if p.held() == "burner" and is_instance_valid(p._target) and p._target.has_method("burn"):
			Input.action_release("move_forward")
			Input.action_press("burn")
		else:
			if Input.is_action_pressed("burn"):
				Input.action_release("burn")
			if not Input.is_action_pressed("move_forward"):
				Input.action_press("move_forward")
		dir = to - p.position
		if Vector2(dir.x,dir.z).length() < .21:
			break
		if tick % 30 == 29:
			_look(Vector3(dir.x,0,dir.z))
		if tick % 120 == 119 and p.velocity.length() < .1 and not Input.is_action_pressed("burn"):
			var hit = p.get_last_slide_collision()
			print("STOP ",p.position," ",hit.get_collider().get_path() if hit else "-", " ",p._target)
		if paused:
			_fail("Auto pause")
			return
	Input.action_release("burn")
	Input.action_release("move_forward")
	await create_timer(.24).timeout
	if p.position.distance_to(to) > .36:
		_fail("Blocked walking to " + str(to))
		await process_frame


func _use(node, point: Vector3, key: String, hold := .1) -> void:
	_look(point-p.head.global_position)
	await create_timer(.28).timeout
	if p._target != node:
		_fail("Cannot reach %s at %s, pointing at %s" % [key,point,p._target])
		await process_frame
		return
	print("USE ", game.day, " ",key, " ",p.position)
	await _press("interact",hold)


func _scene(id: String) -> void:
	for i in 300:
		await process_frame
		if current_scene and current_scene.scene_file_path.ends_with("/"+id+".tscn"):
			await create_timer(.77).timeout
			return
	_fail("Scene " + id + " did not start")
	await process_frame


func _point(id: String) -> void:
	var point = current_scene.room.points[id]
	await _use(point,point.global_position,id)


func _run() -> void:
	game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _scene("main_menu")
	await _press("ui_accept")
	await _scene("before")
	p = current_scene.player
	await _walk(1.65,1.26)
	await _point("dinner")
	await _walk(-.68,.64)
	await _point("bed")
	await _walk(-1.2,.47)
	await _point("drawing")
	await _walk(0,.35)
	await _walk(0,-3.2)
	for i in 3:
		await _point("exit")
		if i == 1:
			await create_timer(.45).timeout
	await create_timer(5.9).timeout
	var rhythm: Vector2 = game.knock
	await _point("exit")
	await _scene("main")
	m = current_scene
	p = m.player
	await _arrival(1)
	await _walk(.33,-32.09)
	await _use(m.post.sheet,m.post.sheet.global_position,"sheet")
	await create_timer(1.5).timeout
	await _walk(.14,-30.46)
	await _walk(-1.6,-30.46)
	await _use(m.hatch,Vector3(-1.6,25,-31.74),"locked",1.48)
	if m.hatch.is_open or p.climbing or m.hatch._opening.collision_layer != 0:
		_fail("Opened hatch without radio")
		return
	await _walk(.14,-30.46)
	await _station()
	await _walk(-1.59,-48.42)
	var key = m.signal_story.key
	for i in 3:
		await _use(key,key.global_position,"signal")
	if not game.all_done() or not game.took_sheet or not game.home_signal or game.path_marks!=1 or not game.knock.is_equal_approx(rhythm):
		_fail("First shift progress lost")
		return
	await _report()
	await _arrival(2)
	var save := ConfigFile.new()
	if save.load(game.SAVE_PATH) != OK or save.get_value("progress","day") != 2 or not save.get_value("progress","knock").is_equal_approx(rhythm) or save.get_value("progress","path_marks") != 1 or not m.post.sheet._blue[0].visible:
		_fail("Second shift lost rhythm or drawing")
		return
	await _station()
	await _tunnel()
	print("CAMPAIGN OK")
	m.queue_free()
	await load("res://scripts/main.gd")._quit_after_audio(self,0)


func _arrival(day: int) -> void:
	for i in 1350:
		await process_frame
		if game.day == day and not m.busy and not p.input_locked:
			print("SHIFT ",day," ",p.position," seed ",game.network_seed," job ",game.extra_task)
			return
	_fail("Shift %d did not start" % day)
	await process_frame


func _station() -> void:
	if m.hatch.is_open or m.hatch._opening.collision_layer != 0:
		_fail("Open on arrival")
		await process_frame
	await _walk(.34,-32.46)
	await _use(m.radio,m.radio.global_position+Vector3.UP*.15,"radio")
	await _walk(.14,-30.46)
	await _walk(-1.6,-30.46)
	await _use(m.hatch,Vector3(-1.6,25,-31.74),"hatch",1.48)
	await create_timer(1).timeout
	if not m.hatch.is_open or p._target != m.hatch or p.climbing:
		_fail("Opening is unreachable with unchanged aim")
		await process_frame
	await _press("interact")
	if not p.climbing or not m.hud._prompt_row.visible or not "Shift" in m.hud._prompt.text:
		_fail("No ladder controls")
		await process_frame
	var start := Engine.get_physics_frames()
	var slide := 0.0
	Input.action_press("run")
	Input.action_press("move_back")
	for tick in 2100:
		await physics_frame
		slide = maxf(slide,p.ladder_slide)
		if not p.climbing:
			break
	var duration := float(Engine.get_physics_frames()-start) / Engine.physics_ticks_per_second
	print("DESCENT ",game.day," ",duration,"s, slide ",slide)
	if (game.day == 1 and (duration < 21 or slide > 0)) or (game.day == 2 and (duration > 16 or slide < 1)):
		_fail("Unexpected descent speed")
		await process_frame
	Input.action_release("run")
	Input.action_release("move_back")
	await create_timer(.35).timeout
	if game.day == 2 and not m.director._flags.has("shaft"):
		_fail("Missed steps above the player")
		await process_frame
	if absf(p.position.y+15) > .22 or not p.has_radio or p.ladder_slide > 0:
		_fail("Descent")
		await process_frame
	await _walk(-1.12,-44.45)
	await _use(m.generator,m.generator.global_position+Vector3.UP*.66,"generator",2.84)
	if not m.generator.running and m.generator._fails:
		await _use(m.generator,m.generator.global_position+Vector3.UP*.66,"restart",1.57)
	if not m.generator.running:
		_fail("No power")
		await process_frame
	if game.day == 1:
		await _press("interact",2.84)
		if m.generator.running:
			_fail("Generator restarted on the same press")
			await process_frame
		await _press("interact",1.65)
		if not m.generator.running:
			_fail("Cannot restart after release")
			await process_frame


func _report() -> void:
	for i in 1100:
		await process_frame
		if not m.dispatcher.speaking and not m.dispatcher.line_occupied and not m.story_quiet():
			break
	await _press("slot_4")
	await _press("burn")
	print("REPORT ",game.day," ",p.held())


func _tunnel() -> void:
	var sensor
	for device in get_nodes_in_group("day_objects"):
		if device.get("kind") == "sensor":
			sensor = device
			break
	var trace := get_first_node_in_group("track_trace") as Node3D
	if not sensor or not trace or not game.has_open_task("sensor") or not game.has_open_task("inspect:end"):
		_fail("Missing second shift tasks")
		await process_frame
	if p.held() != "burner":
		await _press("slot_1")
	await _walk(.34,-48.3)
	await _walk(1.2,-52)
	await _walk(1.2,sensor.position.z)
	await _use(sensor,sensor.global_position,"sensor",2.16)
	await _walk(1.2,-172.2)
	await _walk(2.4,-173.8)
	await _walk(2.4,-178.2)
	await _walk(1.2,-179.8)
	await _walk(1.25,trace.position.z)
	await _use(trace,trace.global_position+Vector3.UP*.88,"trace",1.38)
	await create_timer(1.4).timeout
	if game.has_open_task("sensor") or game.has_open_task("inspect:end") or not trace._steps[2].visible:
		_fail("No returning footprints")
		await process_frame
