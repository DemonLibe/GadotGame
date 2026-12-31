extends SceneTree
## Новая игра с чистым профилем. Направляем камеру, идём и нажимаем клавиши.
## Смену, инвентарь, положение игрока и результаты поручений меняет сама игра.
var game
var p
var m
var failed := false
var _quiet_steps := 0


func _initialize() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	if not failed:
		failed = true
		push_error("%s / day %d / %s" % [reason,game.day,p.position if is_instance_valid(p) else Vector3.ZERO])
		quit(1)


func _press(action: String, hold := .1) -> void:
	for down in [true,false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await create_timer(hold if down else .1).timeout


func _look(ray: Vector3) -> void:
	var pitch := atan2(ray.y,Vector2(ray.x,ray.z).length())
	p.debug_look(pitch,angle_difference(p.rotation.y,atan2(-ray.x,-ray.z)))


func _walk(x: float, z: float) -> void:
	var to := Vector3(x,p.position.y,z)
	var dir: Vector3 = to - p.position
	if dir.length() < .18:
		return
	_look(dir)
	var health: float = p.health
	Input.action_press("move_forward")
	for tick in int(180+dir.length()*35):
		await physics_frame
		if game.day == 3 and p.health < health:
			# После сильного удара выполняем подсказку «тихо отойди».
			# От ползуна уходим обычным шагом.
			if health - p.health > 30:
				_quiet_steps = 2
				Input.action_press("crouch")
			else:
				_quiet_steps = 0
				Input.action_release("crouch")
			health = p.health
		# У паутины останавливаемся, пока горелка не освободит проход.
		if p.held() == "burner" and is_instance_valid(p._target) and p._target.has_method("burn"):
			Input.action_release("move_forward")
			Input.action_press("burn")
		else:
			if Input.is_action_pressed("burn"):
				Input.action_release("burn")
			if not Input.is_action_pressed("move_forward"):
				Input.action_press("move_forward")
		dir = to - p.position
		if Vector2(dir.x,dir.z).length() < .21:
			break
		if tick % 30 == 29:
			_look(Vector3(dir.x,0,dir.z))
		if tick % 120 == 119 and p.velocity.length() < .1 and not Input.is_action_pressed("burn"):
			var hit = p.get_last_slide_collision()
			print("STOP ",p.position," ",hit.get_collider().get_path() if hit else "-", " HP ", p.health, " fear ",game.fear," threat ", m.stalker.mode, " battery ",p.battery)
		if p.health <= 0:
			_fail("Killed en route to " + str(to))
			await process_frame
			return
		if paused:
			_fail("Auto pause")
			return
	Input.action_release("burn")
	Input.action_release("move_forward")
	await create_timer(.24).timeout
	if p.position.distance_to(to) > .36:
		_fail("Blocked walking to " + str(to))
		await process_frame


func _use(node, point: Vector3, key: String, hold := .1) -> void:
	_look(point-p.head.global_position)
	await create_timer(.28).timeout
	if p._target != node:
		_fail("Cannot reach %s at %s, pointing at %s" % [key,point,p._target])
		await process_frame
		return
	print("USE ", game.day, " ",key, " ",p.position)
	await _press("interact",hold)


func _scene(id: String) -> void:
	for i in 300:
		await process_frame
		if current_scene and current_scene.scene_file_path.ends_with("/"+id+".tscn"):
			await create_timer(.77).timeout
			return
	_fail("Scene " + id + " did not start")
	await process_frame


func _point(id: String) -> void:
	var point = current_scene.room.points[id]
	await _use(point,point.global_position,id)


func _clean_profile() -> bool:
	game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			push_error("Use an empty Godot profile for campaign tests")
			quit(1)
			return false
	return true


func _run() -> void:
	if not _clean_profile():
		return
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _scene("main_menu")
	await _press("ui_accept")
	await _scene("before")
	p = current_scene.player
	await _walk(1.65,1.26)
	await _point("dinner")
	await _walk(-.68,.64)
	await _point("bed")
	await _walk(-1.2,.47)
	await _point("drawing")
	await _walk(0,.35)
	await _walk(0,-3.2)
	for i in 3:
		await _point("exit")
		if i == 1:
			await create_timer(.45).timeout
	await create_timer(5.9).timeout
	var rhythm: Vector2 = game.knock
	await _point("exit")
	await _scene("main")
	m = current_scene
	p = m.player
	await _arrival(1)
	await _walk(.33,-32.09)
	await _use(m.post.sheet,m.post.sheet.global_position,"sheet")
	await create_timer(1.5).timeout
	await _walk(.14,-30.46)
	await _walk(-1.6,-30.46)
	await _use(m.hatch,Vector3(-1.6,25,-31.74),"locked",1.48)
	if m.hatch.is_open or p.climbing or m.hatch._opening.collision_layer != 0:
		_fail("Opened hatch without radio")
		return
	await _walk(.14,-30.46)
	await _station()
	await _walk(-1.59,-48.42)
	var key = m.signal_story.key
	for i in 3:
		await _use(key,key.global_position,"signal")
	if not game.all_done() or not game.took_sheet or not game.home_signal or game.path_marks!=1 or not game.knock.is_equal_approx(rhythm):
		_fail("First shift progress lost")
		return
	await _report()
	await _arrival(2)
	var save := ConfigFile.new()
	if save.load(game.SAVE_PATH) != OK or save.get_value("progress","day") != 2 or not save.get_value("progress","knock").is_equal_approx(rhythm) or save.get_value("progress","path_marks") != 1 or not m.post.sheet._blue[0].visible:
		_fail("Second shift lost rhythm or drawing")
		return
	await _station()
	await _tunnel()
	if not game.all_done():
		_fail("Unfinished second shift: " + game.first_open_task())
		return
	await _report()
	await _arrival(3)
	if save.load(game.SAVE_PATH) != OK or save.get_value("progress","day") != 3 or not game.knock.is_equal_approx(rhythm):
		_fail("Third shift was not saved")
		return
	if "--old-line" in OS.get_cmdline_user_args():
		await _station()
		await _old_line()
	print("CAMPAIGN OK")
	m.queue_free()
	await load("res://scripts/main.gd")._quit_after_audio(self,0)


func _arrival(day: int) -> void:
	for i in 1350:
		await process_frame
		if game.day == day and not m.busy and not p.input_locked:
			print("SHIFT ",day," ",p.position," seed ",game.network_seed," job ",game.extra_task)
			return
	_fail("Shift %d did not start" % day)
	await process_frame


func _station() -> void:
	if m.hatch.is_open or m.hatch._opening.collision_layer != 0:
		_fail("Open on arrival")
		await process_frame
	await _walk(.34,-32.46)
	await _use(m.radio,m.radio.global_position+Vector3.UP*.15,"radio")
	await _walk(.14,-30.46)
	await _walk(-1.6,-30.46)
	await _use(m.hatch,Vector3(-1.6,25,-31.74),"hatch",1.48)
	await create_timer(1).timeout
	if not m.hatch.is_open or p._target != m.hatch or p.climbing:
		_fail("Opening is unreachable with unchanged aim")
		await process_frame
	await _press("interact")
	if not p.climbing or not m.hud._prompt_row.visible or not "Shift" in m.hud._prompt.text:
		_fail("No ladder controls")
		await process_frame
	var start := Engine.get_physics_frames()
	var slide := 0.0
	Input.action_press("run")
	Input.action_press("move_back")
	for tick in 2100:
		await physics_frame
		slide = maxf(slide,p.ladder_slide)
		if not p.climbing:
			break
	var duration := float(Engine.get_physics_frames()-start) / Engine.physics_ticks_per_second
	print("DESCENT ",game.day," ",duration,"s, slide ",slide)
	if (game.day == 1 and (duration < 14 or duration > 17 or slide > 0)) or (game.day >= 2 and (duration > 10 or slide < 1)):
		_fail("Unexpected descent speed")
		await process_frame
	Input.action_release("run")
	Input.action_release("move_back")
	await create_timer(.35).timeout
	if game.day == 2 and not m.director._flags.has("shaft"):
		_fail("Missed steps above the player")
		await process_frame
	if absf(p.position.y+15) > .22 or not p.has_radio or p.ladder_slide > 0:
		_fail("Descent")
		await process_frame
	await _walk(-1.12,-44.45)
	if game.day == 3:
		if not m.generator.running:
			_fail("Diesel not running on arrival")
		return
	await _use(m.generator,m.generator.global_position+Vector3.UP*.66,"generator",2.84)
	if not m.generator.running and m.generator._fails:
		await _use(m.generator,m.generator.global_position+Vector3.UP*.66,"restart",1.57)
	if not m.generator.running:
		_fail("No power")
		await process_frame
	if game.day == 1:
		await _press("interact",2.84)
		if m.generator.running:
			_fail("Generator restarted on the same press")
			await process_frame
		await _press("interact",1.65)
		if not m.generator.running:
			_fail("Cannot restart after release")
			await process_frame


func _report() -> void:
	for i in 1100:
		await process_frame
		if not m.dispatcher.speaking and not m.dispatcher.line_occupied and not m.story_quiet():
			break
	await _press("slot_4")
	await _press("burn")
	print("REPORT ",game.day," ",p.held()," charge ",p.battery," fear ",game.fear)
	if not m.dispatcher.is_reporting() or not m.story_quiet():
		_fail("Report not accepted")
		await process_frame


func _device(kind: String):
	for node in get_nodes_in_group("day_objects"):
		if node.get("kind") == kind:
			return node
	return null


func _supply() -> void:
	await _walk(-1.12,-45.9)
	await _use(m.crates[0],m.crates[0].position+Vector3.UP*.25,"station supply")
	if p.batteries < 1:
		_fail("Empty battery kit at station")
		await process_frame
	if p.held() != "burner":
		await _press("slot_1")


func _charge() -> void:
	if p.battery > 18:
		return
	if p.batteries > 0:
		await _press("slot_3")
		await _press("burn")
		await create_timer(.48).timeout
		await _press("slot_1")
	else:
		await _press("crank",10.0)
	print("LIGHT ",p.battery," at ",p.position)


func _tunnel() -> void:
	var sensor = _device("sensor")
	var trace := get_first_node_in_group("track_trace") as Node3D
	if not sensor or not trace or not game.has_open_task("sensor") or not game.has_open_task("inspect:end"):
		_fail("Missing second shift tasks")
		await process_frame
	await _supply()
	var job: String = game.extra_task
	var stops: Array = [sensor,trace]
	match job:
		"cartpush":
			_bearing(m.cart)
			await _push_cart()
		"cable":
			_bearing(m.generator)
			await _walk(-1.12,-44.45)
			await _use(m.generator,m.generator.global_position+Vector3.UP*.66,"isolate",1.25)
			if m.generator.running:
				_fail("Cannot isolate cable")
				await process_frame
			_bearing(_device("cable"))
			stops.append(_device("cable"))
		"valves", "photo":
			for node in get_nodes_in_group("day_objects"):
				if node.get("kind") == ("valve" if job == "valves" else "photo"):
					stops.append(node)
		"fuse":
			for node in get_nodes_in_group("day_objects"):
				if node.get("kind") == "fuse":
					stops.append(node)
		"filters":
			for box in m.crates.slice(1):
				if box.filters > 0:
					stops.append(box)
			for vent in m.vents:
				if vent.dirty:
					stops.append(vent)
	if p.position.z > -46:
		await _walk(.34,-48.3)
		await _walk(1.2,-52)
	stops.sort_custom(func(a,b): return a.position.z > b.position.z)
	var unpowered
	for node in stops:
		if node.get("kind") == "fuse" and node.has_method("hold_interact") and not p.fuses:
			unpowered = node
			continue
		await _rail_to(node.position.z)
		await _charge()
		var point: Vector3 = node.global_position
		if node == trace:
			await _use(trace,point+Vector3.UP*.88,"trace",1.38)
			await create_timer(1.4).timeout
		elif node == sensor:
			await _use(sensor,point,"sensor",2.16)
			# Дочитываем ДД-3. Двойник должен дождаться поворота от стены.
			await create_timer(game.knock.x + game.knock.y + 1.2).timeout
			if not is_instance_valid(m.signal_story._figure):
				_fail("Missed double while reading sensor")
				await process_frame
			_look(Vector3.FORWARD)
			await create_timer(.48).timeout
			if not m.signal_story._seen_at_sensor:
				_fail("No line of sight to double")
				await process_frame
			_look(Vector3.RIGHT)
			await create_timer(.18).timeout
			if is_instance_valid(m.signal_story._figure):
				_fail("Double still present after looking away")
				await process_frame
		elif node.get("kind") == "valve":
			_bearing(node)
			await _use(node, point, "valve", node.HOLD["valve"] + .2)
		elif node.get("kind") == "cable":
			await _use(node,point+Vector3.DOWN*.3,"cable",3.2)
		elif node.get("kind") == "fuse" and not node.has_method("hold_interact"):
			var room = m.level.rooms[m.level.story_rooms[0]]
			var door: Vector3 = room.door.origin
			await _walk(1.2,door.z)
			await _walk(door.x,door.z)
			await _use(node,point+Vector3.UP*.08,"fuse")
			await _walk(1.2,door.z)
		elif node.get("dirty"):
			await _press("slot_2")
			await _use(node,point,"vent",2.2)
			await _press("slot_1")
		elif node.get("filters"):
			await _use(node,point+Vector3.UP*.25,"supply")
		else:
			await _use(node,point,node.kind,node.HOLD[node.kind]+.2)
	if unpowered:
		await _rail_to(unpowered.position.z)
		await _use(unpowered,unpowered.global_position,"panel",2.7)
	if game.has_open_task("sensor") or game.has_open_task("inspect:end") or not trace._steps[2].visible:
		_fail("No returning footprints")
		await process_frame


func _bearing(expected: Node3D) -> void:
	if not p.bearing._objective(p).is_equal_approx(expected.global_position):
		_fail("Wrong bearing for " + game.extra_task + " / " + p.bearing.caption)


func _rail_to(z: float) -> void:
	# Обходим дрезину со стороны свободного борта в обоих направлениях.
	if p.position.z > -176 and z < -176:
		await _walk(1.2,-172.2)
		await _walk(2.4,-173.8)
		await _walk(2.4,-178.2)
		await _walk(1.2,-179.8)
	elif p.position.z < -176 and z > -176:
		await _walk(1.2,-179.8)
		await _walk(2.4,-178.2)
		await _walk(2.4,-173.8)
		await _walk(1.2,-172.2)
	await _walk(1.2,z)


func _push_cart() -> void:
	await _walk(-.1,-38.1)
	await _walk(1.2,-38.1)
	_look(m.cart.position + Vector3.UP*.7 - p.head.global_position)
	await create_timer(.24).timeout
	await _press("interact",2.0)
	var at: Vector3 = m.cart.position
	await create_timer(.6).timeout
	if m.cart.pushing or at.z > -42 or m.cart.position != at:
		_fail("Cart did not stop on release")
		await process_frame
	Input.action_press("interact")
	for i in 2700:
		await physics_frame
		if not game.has_open_task("cartpush"):
			break
		if i == 90:
			if not p.pushing_cart() or not (p.hands.left.visible and p.hands.right.visible):
				_fail("No grip")
				await process_frame
			for side in [-1, 1]:
				var hand = p.hands.left if side < 0 else p.hands.right
				if hand.global_position.distance_to(m.cart.hand_position(side)) > .08:
					_fail("Hand missed the cart")
					await process_frame
	Input.action_release("interact")
	await create_timer(.35).timeout
	if game.has_open_task("cartpush"):
		_fail("Cart stuck at " + str(m.cart.position))
		await process_frame
	await _walk(2.38,-98.6)
	await _walk(2.38,-101.35)
	await _walk(1.2,-102.3)


func _old_line() -> void:
	var lower = m.level.lower
	var cart = m.cart
	if not is_instance_valid(cart._water) or not cart._water.visible or cart._water.get_child_count() != 2:
		_fail("Missing paper boats")
		await process_frame
	await _supply()
	await _walk(.34,-48.3)
	await _walk(1.2,-52)
	await _walk(1.2,cart.position.z + 1.8)
	await _use(cart,cart.global_position+Vector3.UP*.78,"inspect")
	await _walk(2.4,cart.position.z+1.6)
	await _walk(2.4,cart.position.z-1.6)
	await _walk(1.2,cart.position.z-2.65)
	await _rail_to(-180.0)
	await _charge()
	print("BREACH ",lower.MOUTH)
	await _walk(1.2,lower.MOUTH.z)
	await _charge()
	var entry: Vector3 = lower.center(lower.ENTRY)
	await _entry_supply(entry)
	await _walk(entry.x,entry.z)
	var path: Array = lower._path(lower.ENTRY,lower.goal)
	print("CROSS ",path.size()," cells to ",lower.goal, " light ",p.battery," fear ",game.fear)
	for cell in path.slice(1):
		await _charge()
		# Вблизи Слушателя не бежим. При красной лампе проходим развилку тихо.
		await _press("listen", .16)
		# После удара продолжаем красться ещё два пролёта, пока обычный шаг
		# не окажется за пределами слуха Слушателя.
		if _quiet_steps > 0 or (p.bearing.threat and p.bearing.distance < 17.0 and p.health >= 95):
			Input.action_press("crouch")
		_quiet_steps = maxi(0, _quiet_steps - 1)
		var spot: Vector3 = lower.center(cell)
		await _walk(spot.x,spot.z)
		Input.action_release("crouch")
	print("PLATFORM ",p.position, " HP ", p.health, " light ", p.battery)
	var door = m.signal_story.door
	var facing: Vector3 = door.global_position + door.global_basis.z * 1.4
	await _walk(facing.x,facing.z)
	await _use(door,door.global_position+Vector3.UP*1.35,"listen")
	await create_timer(game.knock.x+game.knock.y+1.3).timeout
	await _use(door,door.global_position+Vector3.UP*1.35,"answer")
	if not game.answered_door or game.has_open_task("door") or game.has_open_task("platform") or game.has_open_task("descend") or game.has_open_task("inspect:cart"):
		_fail("Missing third shift story")
		await process_frame
	var save := ConfigFile.new()
	if save.load(game.SAVE_PATH) != OK or not save.get_value("progress", "answered_door", false) or "door" not in save.get_value("progress", "completed", []):
		_fail("Answer at door not saved")
		await process_frame


func _entry_supply(entry: Vector3) -> void:
	var box = m.entry_crate
	if not is_instance_valid(box) or p.batteries == p.max_batteries():
		return
	var count: int = p.batteries
	await _walk(box.global_position.x, entry.z)
	await _use(box, box.global_position + Vector3.UP * .25, "old line supply")
	if p.batteries != count + 1 or box.batteries != 0:
		_fail("Old line supply missing")
		await process_frame
