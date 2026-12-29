extends SceneTree
## Два разных выхода из архива, проверка загадки и восстановления эпизода.
var scene
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _load() -> void:
	scene = load("res://scenes/archive.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(.8).timeout


func _use(key: String, x: float, z: float) -> void:
	var p = scene.player
	var target = scene.room.points[key]
	p.position = Vector3(x,.02,z)
	p.velocity = Vector3.ZERO
	p.rotation = Vector3.ZERO
	var aim: Vector3 = target.position - p.position - Vector3.UP * p.head.position.y
	p.debug_look(atan2(aim.y, Vector2(aim.x,aim.z).length()),atan2(-aim.x,-aim.z))
	await create_timer(.26).timeout
	_check(p._target == target, "Out of reach " + key)
	for press in [true,false]:
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = press
		Input.parse_input_event(event)
		await process_frame
		await process_frame
	print("USE ",key," ",scene.photo, " ",scene._heard_tape, " ",scene._speaking)


func _walk(z: float) -> void:
	var p = scene.player
	p.rotation = Vector3.ZERO
	p.debug_look(0,0)
	Input.action_press("move_forward")
	for tick in 320:
		await physics_frame
		if p.position.z <= z + .18:
			break
	Input.action_release("move_forward")
	await create_timer(.2).timeout
	_check(absf(p.position.z - z) < .5,"Blocked at %s on way to %s" % [p.position.z,z])


func _run() -> void:
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	game.reset_story()
	game.path_marks = 13
	game.knock = Vector2(.27,.79)
	game.save_day(4)
	var before := FileAccess.get_file_as_bytes(game.SAVE_PATH)
	await _load()
	scene.mask_on = true
	scene._load_place(6)
	await _use("walk",2.84,-4.41)
	_check(not scene.busy,"Shortcut without playback")
	await create_timer(scene._speaking+.3).timeout
	await _use("main",-1.42,-.8)
	await _use("lamp",.06,-.8)
	await _use("film",1.14,-.8)
	await create_timer(scene._speaking+.4).timeout
	await _use("tape",0,-.96)
	await create_timer(scene._speaking+.4).timeout
	_check(scene.photo and scene._heard_tape,"Tape or photo missing")
	await _use("walk",2.84,-4.41)
	_check(not scene.busy,"Powered side door")
	await _use("main",-1.42,-.8)
	await _use("lamp",.06,-.8)
	await _use("walk",2.84,-4.41)
	await create_timer(1.7).timeout
	if scene.place != 9:
		push_error("Missing footway")
		quit(1)
		return
	_check(not scene.mask_on and not scene._visor.visible, "Visor in dry passage")
	_check(game.read_episode().place == 9, "No checkpoint")
	scene.queue_free()
	await process_frame
	game.path_marks = 0
	game.resume_archive = true
	await _load()
	_check(scene.place == 9 and scene._marks == 13 and scene.photo and scene._walked and not scene.mask_on,"Reload lost route")
	var p = scene.player
	var room = scene.room
	await _walk(6.8)
	await create_timer(.68).timeout
	_check(room._beats > 0 and room.passed == 0,"No first signal")
	Input.action_press("move_back")
	await create_timer(.43).timeout
	Input.action_release("move_back")
	await create_timer(.23).timeout
	_check(room._beats == 0,"Moving during knock")
	await _walk(6.8)
	await create_timer(3.3).timeout
	_check(room.passed == 1, "First gate")
	p.flashlight_on = true
	await _walk(0)
	await create_timer(3.2).timeout
	_check(room.passed == 1, "Light ignored")
	p.flashlight_on = false
	await create_timer(3.3).timeout
	_check(room.passed == 2,"Dark gate")
	await _walk(-6.8)
	p.rotation.y = PI
	await create_timer(3.7).timeout
	_check(room.passed == 2,"Looking back was safe")
	p.rotation.y = 0
	await create_timer(4.0).timeout
	_check(scene.ready_to_leave and room.passed == 3, "Last gate")
	await _walk(-10.2)
	await _use("door",0,-10.2)
	await create_timer(1.7).timeout
	_check(scene.place == 4 and scene.photo and scene._walked,"Wrong platform or missing photo")
	_check(before == FileAccess.get_file_as_bytes(game.SAVE_PATH),"Changed main save")
	scene.queue_free()
	await process_frame
	print("FOOTWAY FAILED" if failed else "FOOTWAY OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))
