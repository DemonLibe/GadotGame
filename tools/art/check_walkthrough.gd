extends SceneTree
## Смена 08 от депо до квартиры. Координаты нужны только для наведения и выбора направления.
## Не меняем позицию игрока, не загружаем комнаты, не выставляем сюжетные флаги.
var scene
var p
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	if not failed:
		push_error("%s / room %d / %s" % [reason,scene.place,p.position])
		failed = true
		quit(1)


func _walk(x: float, z: float) -> void:
	var target := Vector3(x,0,z)
	var offset: Vector3 = target - p.position
	if offset.length() < .18:
		return
	p.debug_look(0,angle_difference(p.rotation.y,atan2(-offset.x,-offset.z)))
	Input.action_press("move_forward")
	for tick in 610:
		await physics_frame
		offset = target - p.position
		if Vector2(offset.x,offset.z).length() < .21:
			break
	Input.action_release("move_forward")
	await create_timer(.24).timeout
	if p.position.distance_to(target) > .34:
		_fail("Blocked walking to " + str(target))


func _press(action: String) -> void:
	for down in [true,false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _use(id: String) -> void:
	if not scene.room.points.has(id):
		_fail("No " + id)
		return
	var point = scene.room.points[id]
	var ray: Vector3 = point.global_position - p.head.global_position
	p.debug_look(atan2(ray.y,Vector2(ray.x,ray.z).length()), angle_difference(p.rotation.y,atan2(-ray.x,-ray.z)))
	await create_timer(.24).timeout
	if p._target != point:
		_fail("Cannot reach " + id)
		return
	print("WALK ",scene.place, " ", id, " ",p.position)
	await _press("interact")


func _arrive(index: int) -> void:
	for i in 600:
		if not scene.busy and scene.place == index:
			await create_timer(.72).timeout
			return
		await process_frame
	_fail("Did not reach room " + str(index))


func _run() -> void:
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	for walk in [false,true]:
		for ending in ["released","home","relief"]:
			await _route(ending,walk)
			if scene.ending != ending or scene._walked != walk or not game.read_episode().is_empty() or FileAccess.file_exists(game.SAVE_PATH):
				_fail("Expected " + ending + " ending and no active saves")
				return
			print("END ",scene.ending," ", "footway" if walk else "pump")
			scene.queue_free()
			await process_frame
			await process_frame
	print("WALKTHROUGH OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,0)


func _route(ending: String, walk: bool) -> void:
	scene = load("res://scenes/archive.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	p = scene.player
	await _arrive(0)
	await _walk(1.47,-4.76)
	await _use("power")
	for i in 3:
		await _use("glass")
	await _walk(0,-5.22)
	await _walk(0,-13.1)
	await _use("door")
	await _arrive(1)
	await _walk(0,-.8)
	await _use("list")
	await _use("mask")
	await _walk(2.06,-.9)
	await _walk(2.06,-4.2)
	await _walk(0,-5.24)
	await _use("door")
	await _arrive(6)
	await _walk(0,-.9)
	await _walk(-1.38,-.9)
	await _use("main")
	if walk or ending == "released":
		await _walk(.09,-.9)
		await _use("lamp")
		await _walk(1.12,-.9)
		await _use("film")
		await _walk(0,-.94)
		await _use("lamp")
	if walk:
		await _footway()
	else:
		await _pump_room()
	await _arrive(4)
	await create_timer(11.5).timeout
	p.debug_look(0,angle_difference(p.rotation.y,PI))
	Input.action_press("move_forward")
	for tick in 310:
		await physics_frame
		if scene.busy or scene.place != 4:
			break
	Input.action_release("move_forward")
	await _arrive(7)
	await _walk(.1,-4.84)
	await _use("stamp" if ending == "released" else "tear")
	await _arrive(8)
	await _walk(-.11,0)
	await _use("post")
	await _walk(0,-3.84)
	await _use("door")
	await _arrive(5)
	await _walk(0,.35)
	await _walk(0,-3.22)
	await _use("knock")
	if ending == "relief":
		await create_timer(scene._pattern_time+.36).timeout
		await _use("knock")
		await create_timer(1.4).timeout
	else:
		await create_timer(scene._pattern_time+9.0).timeout


func _pump_room() -> void:
	await _walk(-.68,-.9)
	await _use("gate")
	await _walk(2.78,-.9)
	await _walk(2.78,-4.42)
	await _walk(0,-4.5)
	await _use("door")
	await _arrive(2)
	await _walk(0,2.1)
	await _walk(-2.44,2.1)
	await _use("pump")
	await create_timer(4.5).timeout
	await _walk(0,2.1)
	await _walk(0,-10.28)
	await _use("door")
	await _arrive(3)
	await _walk(0,.97)
	await _use("stop")
	await create_timer(1.6).timeout
	await _walk(0,-6.14)
	await _use("hatch")


func _footway() -> void:
	await create_timer(scene._speaking+.3).timeout
	await _use("tape")
	await create_timer(scene._speaking+.3).timeout
	await _walk(-1.38,-.9)
	await _use("main")
	await _walk(2.78,-.9)
	await _walk(2.78,-4.42)
	await _use("walk")
	await _arrive(9)
	for z in [6.8,0.0,-6.8]:
		await _walk(0,z)
		if z == 0.0 and p.flashlight_on:
			await _press("flashlight")
		await create_timer(4.2).timeout
	await _walk(0,-10.2)
	await _use("door")
