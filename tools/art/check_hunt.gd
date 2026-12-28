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
	m.queue_free()
	await process_frame
	print("HUNT FAILED" if failed else "HUNT OK")
	await load("res://scripts/main.gd")._quit_after_audio(self, int(failed))
