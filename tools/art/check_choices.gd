extends SceneTree
## Новая подпись и слив в старой линии. Только в пустом профиле.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _run() -> void:
	var game = root.get_node("Game")
	if FileAccess.file_exists(game.SAVE_PATH) or FileAccess.file_exists(root.get_node("Meta").SAVE_PATH):
		quit(1)
		return
	game.pending_day = 2
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(5.6).timeout
	var p = m.player
	m.journal.interact(p)
	_check(not game.filed_by_hand, "Смена сдана до обхода")
	for task in game.tasks:
		if task.kind != "return":
			game.report(task.kind,task.target)
	m.journal.interact(p)
	await create_timer(7.5).timeout
	_check(game.day == 3 and game.filed_by_hand, "Не принята подпись в журнале")
	game.filed_by_hand = false
	_check(game.load_day() == 3 and game.filed_by_hand, "Подпись не пережила загрузку")
	m.start_day(4)
	await create_timer(5.6).timeout
	var token = m._first_pickup("token")
	var drain = token.drain
	var at: Vector3 = token.global_position
	p.position = at + Vector3(0, .04, 1.08)
	p.rotation = Vector3.ZERO
	p.debug_look(-.93,0)
	for i in 8:
		await physics_frame
	_check(p._target == token, "Слив недоступен")
	token.get_prompt(p)
	token.interact(p)
	token.interact(p)
	_check(game.has_open_task("token") and not drain._motor.playing, "Можно забрать жетон сквозь решётку")
	await create_timer(3.2).timeout
	_check(drain._hatch.rotation.x < -.9 and drain._water.position.y > .1, "Решётка или вода не двигается")
	token.interact(p)
	await process_frame
	_check(not game.has_open_task("token") and not drain._coin.visible, "Жетон остался в сливе")
	_check(game.load_day() == 4 and game.completed.has("token"), "Потерян жетон")
	m.queue_free()
	await process_frame
	print("CHOICES FAILED" if failed else "CHOICES OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,0 if not failed else 1)
