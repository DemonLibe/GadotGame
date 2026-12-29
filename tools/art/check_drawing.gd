extends SceneTree
## Рисунок в квартире и на посту. Проверяем прицел, ввод и загрузку смены.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _press() -> void:
	for pressed in [true,false]:
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _run() -> void:
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	game.reset_story()
	var intro = load("res://scenes/before.tscn").instantiate()
	root.add_child(intro)
	current_scene = intro
	await process_frame
	intro._use("dinner")
	intro._use("bed")
	var p = intro.player
	p.position = Vector3(-1.20,.04,.47)
	p.rotation = Vector3.ZERO
	var aim: Vector3 = intro.room.points.drawing.position - p.position - Vector3.UP*p.head.position.y
	p.debug_look(atan2(aim.y,Vector2(aim.x,aim.z).length()),atan2(-aim.x,-aim.z))
	await create_timer(.38).timeout
	_check(p._target == intro.room.points.drawing, "Drawing out of reach")
	await _press()
	_check(game.took_sheet and not intro.flat.divider.get_node("Steps").visible, "Missing drawing")
	for i in 3:
		intro._use("exit")
		await create_timer(.32).timeout
	game.took_sheet = false
	_check(game.load_day() == 1 and game.took_sheet and game.home_signal,"Drawing lost on leaving home")
	await create_timer(2.5).timeout
	intro.queue_free()
	await process_frame
	game.pending_day = 3
	game.active_run = true
	game.filed_by_hand = false
	game.path_marks = 3
	game.network_seed = 57318
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.6).timeout
	m.director.set_process(false)
	m.dispatcher.stop()
	var sheet = m.post.sheet
	p = m.player
	p.position = sheet.global_position + Vector3(-1.47,-1.47,.05)
	p.rotation.y = -PI/2
	p.debug_look(-.068,0)
	await create_timer(.38).timeout
	_check(p._target == sheet, "Sheet out of reach")
	_check(sheet._blue[1].visible and not sheet._red[2].visible, "Earlier steps missing")
	await _press()
	await create_timer(.4).timeout
	_check(sheet._blue[2].visible and not sheet._red[2].visible, "Masha didn't wait")
	var entries: int = game.diary.size()
	await _press()
	_check(game.diary.size() == entries and game.path_marks == 7, "Duplicate entry")
	await create_timer(2).timeout
	_check(sheet._red[2].visible and sheet._copy.visible, "Missing answer")
	game.path_marks = 0
	_check(game.load_day() == 3 and game.path_marks == 7, "Lost marks")
	game.filed_by_hand = true
	_check(not sheet._echo(), "Extra step despite signed report")
	var lines := {}
	for branch in ["report","seal","train","home"]:
		var line: String = m._ending_line(branch)
		_check(not line.is_empty() and not lines.has(line), "Missing ending cue " + branch)
		lines[line] = true
	game.reset_story()
	_check(game.path_marks == 0 and not game.took_sheet, "Drawing carried into new game")
	m.queue_free()
	if not failed:
		print("DRAWING OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))
