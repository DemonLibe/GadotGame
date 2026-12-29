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
	await _litter(m)
	m.queue_free()
	print("MOTION FAILED" if failed else "MOTION OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))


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
