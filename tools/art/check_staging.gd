extends SceneTree
## Проверка визуального ритма в тишине и без путевого листа. Только в пустом профиле.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _run() -> void:
	var game = root.get_node("Game")
	if FileAccess.file_exists(game.SAVE_PATH) or FileAccess.file_exists(root.get_node("Meta").SAVE_PATH):
		quit(1)
		return
	var settings = root.get_node("Settings")
	settings.persist = false
	settings.set_value("immersive",true)
	game.pending_day = 7
	game.active_run = true
	game.network_seed = 57318
	game.knock = Vector2(.42,.82)
	game.answered_door = false
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.1).timeout
	AudioServer.set_bus_mute(0,true)
	m.hud.set_ingame(false)
	var story = m.signal_story
	var p = m.player
	var door = story.door
	p.position = door.global_position + door.basis.z*1.41 + Vector3.UP*.04
	p.rotation.y = PI/2
	p.flashlight_on = true
	await create_timer(.71).timeout
	_check(story._arrived and not door._shadows.visible,"Свет не скрывает следы у двери")
	Input.action_press("crouch")
	await create_timer(.95).timeout
	_check(story._still == 0.0, "Свет не мешает ожиданию")
	p.flashlight_on = false
	await create_timer(1.37).timeout
	_check(door._shadows.visible and story._echoes == 2, "Удары не совпали с ритмом")
	Input.action_release("crouch")
	await create_timer(.35).timeout
	_check(story._echoes == 0 and not m.curtain, "Ожидание не сброшено")
	Input.action_press("crouch")
	var seen := 0
	var last := 0
	for i in 200:
		await process_frame
		if story._echoes > last:
			last = story._echoes
			if door._seam.emission_energy_multiplier > 7.0:
				seen += 1
		if story.phase == story.Phase.DONE:
			break
	Input.action_release("crouch")
	_check(last == 3 and seen == 3, "Ответ не виден без звука")
	await create_timer(4.0).timeout
	_check(m.curtain != null and m.curtain.branch == "home" and not m.curtain.flat.worker.visible, "Чужой без четвёртого стука")
	if m.curtain:
		m.curtain._use("pencil")
		m.curtain._use("bed")
		await create_timer(5.4).timeout
		_check(game.ended and game.outcome == "home","Недоступен тихий финал")
	m.queue_free()
	await process_frame
	print("STAGING FAILED" if failed else "STAGING OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,1 if failed else 0)
