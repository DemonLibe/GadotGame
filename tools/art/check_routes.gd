extends SceneTree
## Последовательность поручений, интерактивный осмотр и длина второго перегона.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)


func _run() -> void:
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH, root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	seed(2048)
	for trial in 80:
		game.reset_story()
		game.day = 1
		game.build_tasks(1)
		game.report("filters", 1)
		game.report("webs", 2)
		game.day = 2
		game.build_tasks(2)
		var second: String = game.extra_task
		_check(second not in ["filters", "webs"], "Repeated shift one")
		game.report(second, game.task_target(second))
		game.day = 3
		game.build_tasks(3)
		_check(game.extra_task not in [second, "fuse", "cartpush"], "Repeated job")
		var third: String = game.extra_task
		game.build_tasks(3)
		_check(game.extra_task == third, "Reroll on retry")
	game.reset_story()
	game.pending_day = 2
	game.network_seed = 57318
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.6).timeout
	m.director.set_process(false)
	m.dispatcher.stop()
	var trace := get_first_node_in_group("track_trace") as StaticBody3D
	if trace == null:
		push_error("Missing track inspection")
		quit(1)
		return
	var p = m.player
	p.position = trace.position + Vector3(1.7,.1,.78)
	p.rotation.y = 1.16
	p.debug_look(-.37, 0)
	await create_timer(.5).timeout
	game.report("radio")
	game.report("generator")
	game.report("sensor")
	_check(p.bearing._objective(p).is_equal_approx(trace.position), "Bearing points past inspection")
	_check(p._target == trace, "Inspection out of reach")
	Input.action_press("interact")
	await create_timer(.44).timeout
	Input.action_release("interact")
	await create_timer(.2).timeout
	_check(game.has_open_task("inspect:end") and trace.get("_progress") == 0, "Inspection did not cancel")
	var wallet = root.get_node("Meta")
	var before: int = wallet.money
	Input.action_press("interact")
	await create_timer(1.55).timeout
	Input.action_release("interact")
	_check(not game.has_open_task("inspect:end") and wallet.money == before + 50, "Missing inspection pay")
	await create_timer(2.8).timeout
	_check(trace.get("_steps").back().visible, "Footprints did not appear")
	_check(game.load_day() == 2 and game.completed.has("inspect:end"), "Inspection not saved")
	await _loose_items(m)
	var old := 0.0
	var current := 0.0
	for i in 12:
		var net_seed := 57318 + 1313 * i
		m._build_network(net_seed, 2)
		await process_frame
		var sensor: float = m.level.TUN_Z0 - m.level.PICKET_STEP * 3 + 1.5
		var placements: Array = m.HIDEOUT_SPOTS + m.VENT_SPOTS + m.WALL_TASK_SPOTS
		for crate in m.CRATE_SPOTS:
			placements.append([crate[0],sign(crate[2]),crate[1]])
		for slot in placements:
			if slot[0] == -1 and slot[1] > 0:
				var z: float = slot[2]
				_check(absf(z - sensor) > 2 and absf(z - m.trolley.HOME_Z) > 4 and absf(z - m.CART_DAY3_Z) > 3, "Blocked bypass %d at %.1f" % [net_seed,z])
		old += sensor - m.day_limit() - 4.0
		current += sensor - m._trace_z
		_check(m._trace_z < -200 and m._trace_z > m.day_limit() and m.level.is_plain(-1, m._trace_z, -1, 3.0), "Obstructed traces %d" % net_seed)
		m._used_spots = []
		var stops: Array = m._pick_wall_spots(3, 20.0)
		_check(stops.size() == 3, "Missing work site")
		for stop in stops:
			_check(stop[0] == -1 and stop[2] > m._trace_z and not m._reserved_track(stop[2]), "Detour on route %d" % net_seed)
		var early := 0
		for vent in m.VENT_SPOTS:
			if vent[0] == -1 and vent[2] > m._trace_z and not m._reserved_track(vent[2]):
				early += 1
		_check(early >= 2, "Missing early vents on %d" % net_seed)
		m._used_spots = []
		_check(m._pick_wall_spots(3, 20.0) == stops, "Layout changed")
		var depth := 0.0
		for point in stops:
			var next: float = m._depth_of(point[0], point[2])
			_check(next > depth and m._reachable(point[0], point[2]), "Unreachable or unordered work")
			depth = next
		await process_frame
	print("Sensor to inspection, 12 routes, metres %.1f -> %.1f, walk seconds %.1f -> %.1f" % [old/12, current/12, old/12/p.WALK_SPEED, current/12/p.WALK_SPEED])
	m.dispatcher.stop()
	await create_timer(8.5).timeout
	m.queue_free()
	await process_frame
	print("ROUTES FAILED" if failed else "ROUTES OK")
	await load("res://scripts/main.gd")._quit_after_audio(self, int(failed))


## Перешагиваем записку, пузырёк и канистру. Оборачиваемся за топливом.
func _loose_items(m) -> void:
	var p = m.player
	var can = load("res://scripts/props/pickup.gd").new()
	can.kind = "fuel"
	var items = [load("res://scripts/props/note.gd").new(), load("res://scripts/props/find.gd").new(), can]
	for i in items.size():
		var item = items[i]
		item.position = Vector3(1.2,-15,-58-i)
		m.add_child(item)
		_check((item.collision_layer & p.collision_mask) == 0 and (item.collision_layer & p._ray.collision_mask) != 0, "Pickup blocks movement or aiming: " + item.get_script().resource_path)
	p.position = Vector3(1.2,-14.98,-57)
	p.rotation.y = 0
	p.debug_look(0,0)
	await create_timer(.2).timeout
	Input.action_press("move_forward")
	await create_timer(1.65).timeout
	Input.action_release("move_forward")
	await create_timer(.3).timeout
	print("Passed loose items at ",p.position)
	_check(p.position.z < -61,"Stuck on loose items")
	var before: int = p.canisters
	var ray: Vector3 = can.global_position + Vector3.UP*.25 - p.head.global_position
	p.debug_look(atan2(ray.y,Vector2(ray.x,ray.z).length()),PI)
	await create_timer(.25).timeout
	_check(p._target == can,"Cannot aim at fuel")
	for down in [true,false]:
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = down
		Input.parse_input_event(event)
		await create_timer(.1).timeout
	_check(p.canisters == before + 1,"Cannot pick up fuel")
	for item in items:
		if is_instance_valid(item):
			item.queue_free()
