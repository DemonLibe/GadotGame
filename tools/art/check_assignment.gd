extends "res://tools/art/check_campaign.gd"
## Отдельная проверка каждого наряда на подготовленной второй смене.
## После -- указываются вид поручения и, при желании, зерно тоннелей.


func _run() -> void:
	if not _clean_profile():
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or int(game.POOL.get(args[0], 99)) > 2:
		_fail("Expected a second shift assignment")
		return
	game.active_run = true
	game.pending_day = 2
	game.network_seed = int(args[1]) if args.size() > 1 else 57318
	game._task_day = 2
	game.extra_task = args[0]
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	p = m.player
	await _arrival(2)
	if game.extra_task != args[0] or not game.has_open_task(args[0]):
		_fail("Wrong assignment")
		return
	await _station()
	await _tunnel()
	if not game.all_done():
		_fail("Incomplete assignment " + game.extra_task)
		return
	await _report()
	await _arrival(3)
	print("ASSIGNMENT OK")
	m.queue_free()
	await load("res://scripts/main.gd")._quit_after_audio(self, 0)
