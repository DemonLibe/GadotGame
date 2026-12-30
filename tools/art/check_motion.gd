extends SceneTree
## Анимации работают с реальными моделями. Обломки остаются на краю пути.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _run() -> void:
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	game.reset_story()
	game.pending_day = 3
	game.active_run = true
	game.network_seed = 57318
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.6).timeout
	m.director.set_process(false)
	m.dispatcher.stop()
	var p = m.player
	p.set_process(false)
	p.set_physics_process(false)
	p.input_locked = false
	p.has_radio = true
	p.batteries = 1
	p.battery = 20
	p.hold("battery")
	p.hands.pose(p,.3)
	p.use_item()
	p._show_selected()
	p.hands.pose(p,.35)
	_check(p.battery == 100 and not p.batteries, "Battery not fitted")
	_check(p.hands.left.visible and p.hands.right.visible and p._models.battery.visible, "Last battery missing")
	p.hands.pose(p,.2)
	_check(not p._models.battery.visible, "Spent battery still visible")
	p.hands.pose(p,.21)
	_check(not p.hands.left.visible and not p.hands.right.visible, "Battery animation stuck")
	p.hold("radio")
	p.hands.pose(p,.3)
	p.hands.transmit()
	p.hands.pose(p,.28)
	_check(p._hand.position.z > -.34 and p._hand.rotation.y < -.25, "Radio not raised")
	p.hold("filter")
	p.filters = 1
	var vent = load("res://scripts/props/vent.gd").new()
	m.add_child(vent)
	vent.set_dirty(true)
	p._target = vent
	var progress: float = vent.hold_interact(p,1.62)
	p.hands.pose(p,.3,progress)
	_check(p.hands.left.visible and p._hand.position.z < -.61 and p.hands._transmitting == 0, "Both hands needed for filter")
	vent.hold_cancel()
	p.hands.pose(p,.3)
	_check(not p.hands.left.visible and p.filters == 1, "Cancelled filter lost")
	p._target = null
	_tools(p)
	_flashlight(p)
	var s = m.stalker
	s.set_process(false)
	s.hide_now()
	s.appear(Vector3(1.2,-15,-67),"sighting",8)
	_check(s._pose.bend > .6, "Spawn posture")
	s.hide_now()
	s.hunt(Vector3(1.2,-15,-67),3)
	s.rotation.y = PI
	s._goal = Vector3(1.2,-15,-75)
	s._move_to_goal(1.0/30,1.4)
	_check(absf(s.rotation.y) > 2.9 and absf(s._pose.turn) > .01, "Instant turn")
	s.hide_now()
	_check(s._pose.bend == 0 and s._pose.turn == 0,"Posture not reset")
	_ladder(m)
	await _litter(m)
	m.queue_free()
	print("MOTION FAILED" if failed else "MOTION OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))


func _ladder(m) -> void:
	var p = m.player
	var layout = load("res://scripts/key_layout.gd")
	var settings = root.get_node("Settings")
	settings.persist = false
	p.position.y = 5
	p.start_climb(m.ladder)
	layout.apply({"move_back": KEY_K, "move_forward": KEY_I, "run": KEY_L})
	p._update_interaction(.1)
	var hint: String = m.hud._prompt.text
	_check(hint.begins_with("K — ") and "I — " in hint and "L — " in hint, "Old ladder bindings: " + hint)
	settings.set_value("immersive",true)
	p._update_interaction(.1)
	_check(not m.hud._prompt_row.visible, "Ladder hint in immersive mode")
	settings.set_value("immersive",false)
	layout.apply({})
	Input.action_press("run")
	Input.action_press("move_back")
	p._climb(.2)
	p._update_interaction(.2)
	_check(p.ladder_slide == 1 and not m.hud._prompt_row.visible, "Slide did not engage")
	_check(is_equal_approx(p.hands.left.position.x,-.25) and is_equal_approx(p.hands.right.position.x,.25), "Missed ladder rails")
	Input.action_release("move_back")
	var stopped: float = p.position.y
	p._climb(.2)
	_check(p.ladder_slide == 0 and p.position.y == stopped, "Slid past a stop")
	p.climb_mult = 5.0
	Input.action_press("move_forward")
	p._climb(.1)
	_check(is_equal_approx(p.position.y - stopped,p.CLIMB_SPEED * .5), "Chase speed changed")
	Input.action_release("move_forward")
	Input.action_release("run")
	p.climb_mult = 1.0
	p.stop_climb(m.ladder.exit_top)


func _litter(m) -> void:
	var pile = m.loose_litter
	var items := []
	for cell in pile._bins.values():
		items.append_array(cell)
	_check(items.size() >= 2, "No loose props")
	var initial := {}
	var kinds := {}
	var p = m.player
	for entry in items:
		var obj = entry[0]
		var at: Vector3 = entry[1]
		var axis: Vector3 = entry[2]
		initial[obj] = obj.transform
		kinds[entry[3]] = true
		_check(not pile.step(at + Vector3.UP*2,axis*3,false), "Moved from another floor")
		_check(not pile.step(at,Vector3.ZERO,false),"Moved while still")
		p.position = at - axis * .2
		p.velocity = axis * p.RUN_SPEED
		p.footstep.emit()
	await create_timer(.65).timeout
	_check(kinds.size() == 2, "Missing cans or paper")
	for entry in items:
		var obj = entry[0]
		var bounds: AABB = obj.global_transform * obj.get_aabb()
		var old: AABB = initial[obj] * obj.get_aabb()
		var distance := old.get_center().distance_to(bounds.get_center())
		_check(distance > .12 and distance < .51, "Travel %s" % distance)
		_check(absf(bounds.position.y - old.position.y) < .001, "Floating debris")
		for j in 8:
			var corner: Vector3 = obj.global_transform * obj.get_aabb().get_endpoint(j)
			var lateral: float = m.level._nearest_segment(corner).dist
			_check(lateral >= .96 and lateral <= 1.73,"Prop beyond verge")
	print("Moved ",items.size()," props")
	pile.clear()
	_check(pile._bins.is_empty(),"Initial network retained")


func _tools(p) -> void:
	p.has_pistol = true
	p.ammo = 2
	p.hold("pistol")
	p.hands.pose(p,.3)
	var before: Vector3 = p._hand.position
	var grip: Transform3D = p._hand.transform.affine_inverse() * p.hands.left.transform
	_check(p.hands.left.visible and p.hands.right.visible, "Two-handed stance")
	p.use_item()
	p.hands.pose(p,.04)
	_check(p.ammo == 1 and p._hand.position.z > before.z and p._hand.rotation.x > .1, "Recoil")
	_check(grip.is_equal_approx(p._hand.transform.affine_inverse() * p.hands.left.transform), "Grip lost on recoil")
	p.battery = 40
	Input.action_press("crank")
	var d = p.hands.dynamo
	for i in 12:
		p._update_crank(.05)
		p.hands.pose(p,.05)
		_check(d.visible and not p._hand.visible and d.handle().is_equal_approx(p.hands.left.position), "Hand missed crank pin")
		_check(is_equal_approx(d.rotor.position.distance_to(d.rotor.transform*d._pin),d._pin.length()), "Crank radius")
	_check(p.battery > 40 and absf(d.rotor.rotation.z) > .3, "Dynamo failed to charge")
	p.battery = 100
	p.flashlight_on = true
	p._update_crank(.05)
	p._update_battery(.05)
	p._update_crank(.05)
	_check(not p.cranking and p.battery < 100,"Full battery restarted crank")
	Input.action_release("crank")
	p._update_crank(.1)
	p.hands.pose(p,.22)
	_check(not d.visible and p._hand.visible and p.held()=="pistol", "Pistol not restored")
	p.hold("")


func _flashlight(p) -> void:
	p.battery = .001
	p.flashlight_on = true
	p._update_battery(.05)
	_check(not p.has_light() and not p.flashlight.visible, "Empty flashlight still lit")
	p.toggle_light()
	Input.action_press("crank")
	p._update_crank(.3)
	p._update_battery(.3)
	Input.action_release("crank")
	p._update_crank(.1)
	_check(p.has_light() and p.flashlight.visible and p.flashlight.light_energy > 0, "F while empty blocked dynamo")
	p.toggle_light()
	Input.action_press("crank")
	p._update_crank(.2)
	p._update_battery(.2)
	Input.action_release("crank")
	p._update_crank(.1)
	_check(not p.flashlight.visible, "Dynamo overrode manual switch")

	p.battery = 0
	p.flashlight_on = true
	p.toggle_light()
	p.batteries = 1
	p.hold("battery")
	p.use_item()
	p._update_battery(0)
	_check(p.battery == 100 and p.flashlight.visible, "F while empty blocked new cell")
	p.hands.pose(p,.8)
	p.hold("")

	var start: Transform3D = p.global_transform
	var cabinet := get_first_node_in_group("hideouts")
	p.enter_hide(cabinet)
	_check(not p.has_light() and not p.flashlight.visible, "Light exposed hideout")
	p.exit_hide()
	p._update_battery(0)
	_check(p.flashlight.visible, "Light lost after hiding")
	p.toggle_light()
	p.enter_hide(cabinet)
	p.toggle_light()
	p.exit_hide()
	p._update_battery(0)
	_check(p.flashlight.visible, "Manual switch inside hideout ignored")
	p.global_transform = start
