extends SceneTree
## Use a fresh profile. Tests death, disk resume, HUD and leaning.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, what: String) -> void:
	if not condition:
		push_error(what)
		failed = true


func _run() -> void:
	var game = root.get_node("Game")
	if FileAccess.file_exists(game.SAVE_PATH):
		quit(1)
		return
	game.pending_day = 1
	var scene = load("res://scenes/main.tscn")
	var m = scene.instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6).timeout
	m.radio.interact(m.player)
	m.generator.run()
	game.report("generator")
	for i in 3:
		m.signal_story.key.interact(m.player)
	_check(game.all_done() and game.first_open_task() == "" and game.remaining_text() == "", "Extra work blocked report")
	_check(m.dispatcher.line_occupied, "Interrupted fourth tap")
	var required := 0
	for task in game.tasks:
		if not task.get("optional",false):
			required += 1
	_check(required == 4, "Too many required actions")
	m.dispatcher.radio_pressed(1)
	_check(game.has_open_task("return"), "Talked over the knock")
	await create_timer(3.75).timeout
	_check(not game.has_open_task("return") and not m.dispatcher.line_occupied, "Queued report lost")
	_check(m.signal_story.key._lamps[3].emission_energy_multiplier > 1, "Missing answer")
	game.report("webs")
	var network = game.network_seed
	m.start_day(1, true)
	await create_timer(5.8).timeout
	_check(not m.dispatcher.line_occupied and game.all_done(), "Blocked after retry")
	_check(m.generator.running and m.player.has_radio, "Retry equipment")
	_check(m.signal_story.key._count == 3 and not game.has_open_task("knock"), "Key")
	_check(game.has_open_task("webs") and game.tasks_progress("webs") == 0, "Partial work")
	m.queue_free()
	await process_frame
	await process_frame
	game.reset_story()
	game.pending_day = game.load_day()
	m = scene.instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6).timeout
	_check(m.generator.running and m.player.has_radio and game.network_seed == network, "Disk resume")
	_check(m.hud._slip.visible, "Sheet at start")
	await create_timer(5).timeout
	_check(not m.hud._slip.visible, "Sheet should close")
	Input.action_press("tasks")
	Input.action_press("lean_left")
	await create_timer(0.35).timeout
	_check(m.hud._slip.visible and m.player.head.position.x < -0.15, "Tab / Z")
	Input.action_release("tasks")
	Input.action_release("lean_left")
	await create_timer(0.35).timeout
	_check(is_zero_approx(m.player.head.position.x), "Release lean")
	m.start_day(2)
	await create_timer(5.5).timeout
	_check(not m.generator.running and game.has_open_task("generator") and game.completed.is_empty(), "Shift change")
	game.reset_story()
	game.save_day(1)
	game.load_day()
	_check(game.completed.is_empty(), "Fresh run")
	m.queue_free()
	for i in 45:
		await process_frame
		OS.delay_msec(15)
	print("WORK FAILED" if failed else "WORK OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,1 if failed else 0)
