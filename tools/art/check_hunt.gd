extends SceneTree
## Запускать с чистым профилем. Реальная камера, коллизии, взаимодействие и шум.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
	else:
		print(label, " OK")


func _use() -> void:
	for press in [true,false]:
		var action := InputEventAction.new()
		action.action = "interact"
		action.pressed = press
		Input.parse_input_event(action)
		await process_frame
		await process_frame


func _run() -> void:
	var g = root.get_node("Game")
	if FileAccess.file_exists(g.SAVE_PATH) or FileAccess.file_exists(root.get_node("Meta").SAVE_PATH):
		quit(1)
		return
	g.reset_story()
	g.active_run = true
	g.pending_day = 3
	g.network_seed = 57318
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.0).timeout
	m.director.set_process(false)
	# Оставляем одного охотника, чтобы отличать его удар от укуса у выхода.
	for mob in get_nodes_in_group("creatures") + get_nodes_in_group("biters"):
		if mob != m.stalker:
			mob.queue_free()
	var lurker := load("res://scripts/props/lurker.gd")
	for node in get_nodes_in_group("day_objects"):
		if node.get_script() == lurker:
			node.queue_free()
	await process_frame
	var p = m.player
	var s = m.stalker
	var benches := get_nodes_in_group("hideouts").filter(func(h): return h.bench)
	_check(not benches.is_empty(), "Workbenches")
	if benches.is_empty():
		quit(1)
		return
	var h = benches[0]
	p.global_position = h.exit_pos() + h.global_basis.z * .74
	p.rotation.y = h.facing_yaw() + PI
	p.debug_look(-.54, 0)
	p.flashlight_on = true
	await create_timer(.4).timeout
	_check(p._target == h, "Workbench under reticle")
	await _use()
	await create_timer(.14).timeout
	_check(p.hiding and not p.has_light() and p.head.position.y < .6, "Shelter")
	g.habit.hide = s.LEARN_HIDE
	s.hunt(h.exit_pos() + h.global_basis.z * .44, 3)
	Input.action_press("jump")
	await create_timer(5.16).timeout
	Input.action_release("jump")
	_check(not s.visible and p.hiding and p.health == 100 and p.hands._mouth > .9, "Breath")
	await _use()
	await create_timer(.14).timeout
	_check(not p.hiding and p.has_light() and p.body.visible, "Exit")
	g.habit.hide = 0
	h.interact(p)
	s.hunt(h.exit_pos(), 4)
	p.flashlight_on = true
	await create_timer(.95).timeout
	print("Light HP ",p.health," recoil ",s._recoil)
	_check(not p.hiding and p.health == 65 and s._recoil > 0, "Light leak and escape window")
	s.hide_now()
	h.interact(p)
	p.stamina = 100
	s.pursue(h.exit_pos())
	await create_timer(1.56).timeout
	Input.action_press("jump")
	await create_timer(5.3).timeout
	Input.action_release("jump")
	_check(not s.visible and p.hiding, "Lose pursuit")
	h.interact(p)
	p.flashlight_on = false
	p.position = Vector3(1.2,-14.97,-74)
	await create_timer(.3).timeout
	var origin := Vector3(1.2,-15,-92)
	p.rotation = Vector3.ZERO
	p.debug_look(0,0)
	p.bolts = 1
	s.hunt(origin,3)
	p.throw_bolt()
	await create_timer(1.21).timeout
	_check(s._noise_weight > 0 and s._goal.z < -78 and s._goal.z > -92, "Thrown bolt")
	_check(m.score.mix.get_sync_stream_volume(3) > -45, "Search music")
	s.hide_now()
	s.hunt(origin, 3)
	var bait := origin + Vector3.FORWARD * 3
	g.make_noise(bait,16)
	g.make_noise(origin + Vector3.BACK, 2)
	_check(s._goal.distance_to(bait) < .01, "Louder sound")
	await create_timer(4.1).timeout
	_check(s._decoy and not s.is_chasing(), "False call")
	s.hide_now()
	m.cart.position = origin
	s.hunt(origin + Vector3.FORWARD * 1.75, 3)
	await create_timer(1.85).timeout
	_check(s._vault > 0 and s.position.y > -14, "Vault")
	await create_timer(.55).timeout
	_check(s.position.z > origin.z+1.0 and is_equal_approx(s.position.y,-15.0), "Landing")
	s.hide_now()
	# Кнопка даёт четыре секунды уйти. Громкий звон проверяет реальный охотник.
	var bells = get_nodes_in_group("track_bells").filter(func(node): return node.position.x > -2 and node.position.x < 4 and node.position.z < -90)
	_check(bells.size() >= 2, "Track bells")
	if bells.size() >= 2:
		var bell = bells[0]
		var at := Vector3(1.2, -15, bell.position.z)
		p.position = at + Vector3.BACK * 11
		await create_timer(.25).timeout
		var calls: Array = []
		g.noise_made.connect(func(point, radius):
			if radius == 32.0:
				calls.append(point))
		bell.interact(p)
		await create_timer(3.35).timeout
		_check(calls.is_empty() and bell._delay > 0, "Quiet countdown")
		s.hunt(at + Vector3.FORWARD * 11, 3)
		await create_timer(.91).timeout
		_check(calls.size() == 1 and s._trail == s.Trail.SOUND and s._goal.distance_to(at) < 1.65, "Sound investigation")
		bell.interact(p)
		await create_timer(2.2).timeout
		_check(calls.size() == 4 and bell._delay == 0 and bell._cooldown > 0, "Four strikes and cooldown")
		s.hide_now()
		# Реальный полёт болта в чашку, без вызова обработчика удара вручную.
		var other = bells[1]
		var bolt = load("res://scripts/props/bolt.gd").new()
		m.add_child(bolt)
		bolt.throw(other.global_position + other.global_basis.z * 1.55, -other.global_basis.z)
		await create_timer(.32).timeout
		_check(calls.size() == 5 and other._cooldown > 0, "Bolt rings immediately")
		await create_timer(2.2).timeout
	p.position = Vector3(1.2,-14.97,-74)
	await create_timer(.25).timeout
	s.hunt(Vector3(1.2,-15,-78.5), 4)
	await create_timer(.74).timeout
	var visible_goal: Vector3 = s._goal
	g.make_noise(origin,32)
	_check(s._trail == s.Trail.SIGHT and s.is_chasing() and visible_goal == s._goal, "Visible target beats distraction")
	p.position = Vector3(1.2,-14.97,-56)
	await create_timer(.46).timeout
	g.make_noise(origin,32)
	_check(not s.is_chasing() and s._trail == s.Trail.SOUND and s._goal.is_equal_approx(origin), "Lost sight allows diversion")
	s.hide_now()
	# Проверяем шаги и второй удар во время настоящего отхода.
	p.flashlight_on = true
	p.battery = 100
	p.position = Vector3(1.2, -14.97, -68)
	p.rotation = Vector3.ZERO
	p.health = 100
	var blind = m.spawn_listener(p.position + Vector3.BACK * .88)
	await create_timer(.2).timeout
	_check(p.health == 60 and blind.state == "search", "Listener strike")
	Input.action_press("crouch")
	Input.action_press("move_forward")
	await create_timer(2.9).timeout
	Input.action_release("move_forward")
	Input.action_release("crouch")
	print("Slip away ", p.health, " ", blind.state, " player ", p.position, " listener ", blind.position, " timer ", blind._cooldown)
	_check(p.health == 60 and blind.state == "listen" and p.position.z < -71, "Crouched escape")
	g.make_noise(p.position, p.NOISE_WALK)
	_check(blind.state == "alert", "Listener hears footsteps again")
	g.make_noise(p.position, p.NOISE_WALK)
	_check(blind.state == "charge", "Listener attacks on second sound")
	# Охотник уже рядом, когда герой прикладывает ухо к двери.
	var door = m.signal_story.door
	p.position = door.global_position + door.global_basis.z * 1.4
	blind.position = p.position + door.global_basis.z * .72
	blind._goal = p.position
	door.interact(p)
	await create_timer(g.knock.x + g.knock.y + 1.3).timeout
	_check(p.at_door and p.health == 60, "Hear three knocks without being struck")
	door.interact(p)
	_check(g.answered_door, "Answer during pursuit")
	p.position = m.level.lower.center(m.level.lower.ENTRY)
	await create_timer(.15).timeout
	_check(not p.creatures_paused(), "Leaving the door resumes pursuit")
	blind.queue_free()
	await process_frame
	await _pair(m, g)
	await _spiders(m)
	m.queue_free()
	await process_frame
	print("HUNT FAILED" if failed else "HUNT OK")
	await load("res://scripts/main.gd")._quit_after_audio(self, int(failed))


## Оба существа нападают в одной точке. Должно быть время отойти,
## но стоять вплотную к Ползуну всё ещё опасно.
func _pair(m, game) -> void:
	var p = m.player
	p.position = Vector3(1.2, -14.98, -68)
	p.rotation = Vector3.ZERO
	p.health = 100
	game.fear = 0
	var bug = m.spawn_crawler(p.position + Vector3.FORWARD * 1.08)
	await create_timer(.1).timeout
	_check(bug._windup > 0 and p.health == 100, "Bite windup")
	await create_timer(.26).timeout
	_check(p.health == 75 and bug.state == "chase", "First bite")
	var blind = m.spawn_listener(p.position + Vector3.BACK * .83)
	await create_timer(.45).timeout
	_check(blind.state == "search" and p.health == 75, "No stacked damage")
	_check(game.fear <= 37.1, "No repeated sighting fear")
	blind.queue_free()
	await create_timer(1.25).timeout
	_check(p.health == 50, "Second bite if stationary")
	bug.queue_free()
	await create_timer(1.55).timeout
	bug = m.spawn_crawler(p.position + Vector3.FORWARD * 1.25)
	await physics_frame
	Input.action_press("move_back")
	await create_timer(.55).timeout
	Input.action_release("move_back")
	_check(bug._cooldown > 0 and p.health == 50 and p.position.z > -67, "Dodge bite during windup")
	# Из-за преграды он может узнать новое направление только по шуму.
	var cover = load("res://scripts/geo.gd").box(m, p.position + Vector3.FORWARD, Vector3(4, 2.7, .12), null)
	cover.position.y = -13.7
	await create_timer(.35).timeout
	var remembered: Vector3 = bug._goal
	p.position += Vector3.BACK * 1.0
	await create_timer(.35).timeout
	_check(bug._unseen > 0.0 and bug._goal.is_equal_approx(remembered), "Last known position behind cover")
	var sound: Vector3 = p.position + Vector3.RIGHT * .65
	game.make_noise(sound, 10.0)
	_check(bug._goal.is_equal_approx(sound), "Noise redirects the crawler")


func _spiders(m) -> void:
	var p = m.player
	p.position = Vector3(1.2,-14.98,-68)
	p.health = 100
	var b = m.spawn_biter(p.position + Vector3.FORWARD*.73)
	await create_timer(.1).timeout
	_check(b._windup > 0 and p.health == 100, "Spider telegraphs bite")
	p.position += Vector3.BACK
	await create_timer(.2).timeout
	_check(p.health == 100, "Spider bite can miss")
	b.hit()
	await create_timer(.51).timeout
	_check(b._model._fold > .98 and not b.collision_layer, "Spider curl")
	var wall = m.add_runner_spider(-68,true)
	wall._target.y = -12.65
	wall._target.z = -69.6
	wall._wait = 0
	await create_timer(.62).timeout
	var xy := Vector2(wall.position.x-m.level.TUN_CX,wall.position.y-m.level.TUBE_CY)
	_check(absf(xy.length()-m.level.TUBE_R)<.03, "Spider detached from tunnel")
	_check(wall._model._bones.instance_count == 36 and wall._model._step > 0, "Leg motion")
