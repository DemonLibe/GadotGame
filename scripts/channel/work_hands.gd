class_name WorkHands
extends Node3D
## Два запястья привязаны к камере. Предмет в правой руке, действие выполняется левой.
var right: Node3D
var left: Node3D
var dynamo := preload("res://scripts/props/hand_dynamo.gd").new()
var _charging := 0.0
var _brace := 0.0
var _throw := 0.0
var _gesture := 0.0
var _cover := 0.0
var _mouth := 0.0
var _recoil := 0.0
var _t := 0.0
var _lift := 0.0
var _item := ""
var _changing_cell := 0.0
var _transmitting := 0.0
var _viewer := Node3D.new()
var inspecting := false
var _key := OmniLight3D.new()


func _ready() -> void:
	add_child(dynamo)
	right = _make(false)
	left = _make(true)
	add_child(_viewer)
	_key.light_cull_mask = Player.HAND_LAYER
	_key.light_color = Color("ffe6bf")
	_key.light_energy = 1.26
	_key.omni_range = 1.08
	_key.position = Vector3(0.27, 0.17, -0.21)
	_key.hide()
	add_child(_key)


func _make(mirror: bool) -> Node3D:
	var palm := make_glove(mirror)
	add_child(palm)
	palm.hide()
	return palm


static func make_glove(mirror: bool) -> Node3D:
	var palm := Node3D.new()
	var glove := ExtModels.fixture(palm, "grip")
	# Тёплый рассеянный свет на коже. Материалы модели общие с предметами станции.
	for i in glove.mesh.get_surface_count():
		var leather := glove.mesh.surface_get_material(i) as StandardMaterial3D
		if leather:
			var worn := leather.duplicate() as StandardMaterial3D
			worn.emission_enabled = true
			worn.emission = worn.albedo_color
			worn.emission_energy_multiplier = .125
			glove.set_surface_override_material(i,worn)
	var sleeve := ProcTex.flat(Color("373e42"), 0.87)
	var cuff := ProcTex.flat(Color("7f603b"), 0.82)
	# Одна ось от запястья к локтю, чтобы манжета не отрывалась при повороте.
	var wrist := Vector3(.057, -.072, .12)
	var arm := Vector3(.24, -.47, .85).normalized()
	var axis := Basis(Quaternion(Vector3.UP, arm))
	Geo.cylinder(palm, wrist + arm * .06, .061, .138, sleeve, axis)
	Geo.cylinder(palm, wrist + arm * .12, .068, .025, cuff, axis)
	Geo.cylinder(palm, wrist + arm * .26, .066, .27, sleeve, axis)
	for part in palm.get_children():
		part.layers = 3
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Отражаем сами меши. Поворот запястья в мировых координатах
		# иначе переносит минус масштаба на все три оси.
		if mirror:
			part.transform = Transform3D(Basis.FLIP_X, Vector3.ZERO) * part.transform
	glove.visibility_range_end = 0.0
	return palm


func reach() -> void:
	_gesture = 0.47


func toss() -> void:
	_throw = 0.37


func kick() -> void:
	_recoil = 1.0


func change_cell() -> void:
	_changing_cell = .68


func transmit() -> void:
	_transmitting = .86


func reset_actions() -> void:
	_charging = 0
	_brace = 0
	dynamo.hide()
	_changing_cell = 0.0
	_transmitting = 0.0
	_throw = 0.0
	_gesture = 0.0
	_recoil = 0.0
	_cover = 0.0
	_mouth = 0.0


func inspect(player: Player) -> void:
	if inspecting:
		stop(player)
		return
	var item := player.held()
	if item.is_empty() or player.count_of(item)<=0 or player.input_locked or player.cranking or player.climbing or player.hiding or player.riding:
		return
	var model := player.make_model(item)
	_viewer.add_child(model)
	for part in model.find_children("*", "MeshInstance3D", true, false):
		part.layers = 3
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds := Geo.mesh_bounds(model)
	var k := 0.396 / maxf(bounds.size[bounds.size.max_axis_index()], 0.01)
	model.scale *= k
	model.position = -bounds.get_center() * k
	_viewer.position = Vector3(0, 0.024, -0.486)
	_viewer.rotation = Vector3(-0.17, -0.55, 0)
	_key.show()
	inspecting = true
	player._hand.hide()
	Game.play_ui(Sfx.click(), -13.0)


func stop(player: Player) -> void:
	if not inspecting:
		return
	inspecting = false
	_key.hide()
	for object in _viewer.get_children():
		object.queue_free()
	player._hand.show()


func turn(motion: Vector2) -> void:
	_viewer.rotate(Vector3.UP, motion.x * 0.009)
	_viewer.rotate(Vector3.RIGHT, motion.y * 0.009)


func pose(p: Player, delta: float, progress := -1.0) -> void:
	_t += delta
	_cover = move_toward(_cover,1.0 if p.hiding and not p.cranking else 0.0,delta*5.0)
	_mouth = move_toward(_mouth,1.0 if p.holding_breath else 0.0,delta*6.4)
	_gesture = maxf(0, _gesture - delta)
	_recoil = move_toward(_recoil, 0, delta * 5.5)
	_throw = maxf(0.0, _throw - delta)
	_changing_cell = maxf(0, _changing_cell - delta)
	_transmitting = maxf(0, _transmitting - delta)
	if inspecting or p.climbing or p.riding or p.cranking or p.hiding:
		_changing_cell = 0
		_transmitting = 0
	var pushing := p.pushing_cart()
	var free := not inspecting and not p.climbing and not pushing
	_charging = move_toward(_charging, 1.0 if p.cranking else 0.0, delta * 6.0)
	if not free or p.riding or not p.cranking and (Input.is_action_pressed("interact") or _throw > 0):
		_charging = 0
	dynamo.visible = _charging > 0
	p._hand.visible = free and not dynamo.visible
	if dynamo.visible:
		_crank(p, delta)
		return
	if pushing:
		for i in 2:
			var hand := left if i == 0 else right
			var side := -1 if i == 0 else 1
			hand.show()
			hand.global_position = p._target.hand_position(side)
			hand.global_rotation = Vector3(.04, 0, side * .14)
		return
	if p.climbing:
		# На каждой следующей скобе руки меняются местами. Остановка прерывает взмах.
		var phase := p.global_position.y * PI / Ladder.RUNG_STEP
		for i in 2:
			var hand := left if i == 0 else right
			var side := -1 if i == 0 else 1
			var u := phase + PI * i
			hand.show()
			var rung := Vector3(0.166 * side, -0.095 + 0.153 * cos(u), -0.385 + maxf(0, sin(u)) * 0.103)
			hand.position = rung.lerp(Vector3(0.25 * side, -0.12, -0.35), p.ladder_slide)
			hand.rotation = Vector3(-0.19, 0, side * lerpf(0.27, 1.4, p.ladder_slide))
		return
	right.rotation = Vector3.ZERO
	var held := p.held()
	if _item != held:
		_lift = 1.0
		_item = held
	_lift = maxf(0.0, _lift - delta * 4.8)
	var fear := clampf(Game.fear / 100.0, 0, 1)
	var wrist := Vector3(sin(29 * _t), cos(31 * _t), 0) * fear * fear * 0.013
	var sway := Vector3(sin(p._bob), -absf(cos(p._bob)), 0) * p._bob_amp * 0.013
	var offset := sway + wrist + Vector3(0, -_lift * 0.34 + _recoil * 0.031, 0.06 * _recoil)
	var armed := held == "pistol" and p.has_pistol and free and not p.hiding and p.riding == null
	var support := armed and _throw <= 0 and _gesture <= 0 and not Input.is_action_pressed("interact")
	_brace = move_toward(_brace, 1.0 if support else 0.0, delta*6.5)
	if held != "battery":
		_changing_cell = 0
	if held != "radio":
		_transmitting = 0
	var twist := Vector3(_recoil * .44,0,0)
	var fit := held == "filter" and p._target is Vent and progress >= 0 and not inspecting
	var cell := 0.0
	if armed:
		# Из кобуры к линии взгляда. Обе руки следуют за отдачей одной рамки.
		var low := smoothstep(0,1,_lift)
		var breath := sin(_t * 1.85)
		offset += Vector3(-.075 + low * .09, .039 + .004*breath, -.062 + low * .13)
		twist += Vector3(-.035 - low*.55 + .009*breath, -.036, -.055 - low*.56)
	if _changing_cell > 0:
		# Последняя батарейка остаётся в руке до конца движения.
		cell = 1.0 - _changing_cell / .68
		var raise := smoothstep(0,.52,cell) * (1.0 - smoothstep(.69,1.0,cell))
		offset += Vector3(-.164,.314,.048) * raise
		twist.z = .85 * raise
		p._models[held].visible = cell < .69 or p.count_of(held) > 0
	elif _transmitting > 0:
		var lift := smoothstep(0,.18,_transmitting) * smoothstep(0,.18,.86-_transmitting)
		offset += Vector3(.016,.09,.12)*lift
		twist = Vector3(.14,-.38,-.24)*lift
	elif fit:
		var slide := smoothstep(0,.86,progress)
		offset += Vector3(-.174,.115,-.25) * slide
		twist.z = -.16 * sin(progress*PI)
	p._hand.position = Player.HAND_POS + offset
	p._hand.rotation = twist
	right.visible = not inspecting and not held.is_empty() and (p.count_of(held)>0 or _changing_cell>0)
	var grip := Vector3(-.025,-.051,.02)
	if held == "pistol":
		grip = Vector3(-.059,.024,.094)
	if held == "battery":
		grip.y -= .027
	if held in ["filter", "map"]:
		grip.x += .107
	right.position = p._hand.position + p._hand.basis * grip
	right.rotation = twist
	var press := sin(PI * _gesture / 0.47)
	if p._target and is_instance_valid(p._target) and Input.is_action_pressed("interact") and not p.input_locked:
		press = maxf(press, 0.77)
	left.visible = not inspecting and press>0.03
	left.position = Vector3(-0.27 + press * 0.187, -0.42 + press * 0.34, -0.27 - 0.266 * press) + wrist
	left.rotation = Vector3(0, 0, press * -0.39)
	if armed and _brace > 0 and support:
		left.show()
		var brace := Vector3(-.064,.002,.087) + Vector3(-.144,-.26,.04)*(1.0-_brace)
		left.transform = p._hand.transform * Transform3D(Basis.from_euler(Vector3(.19,-.24,-.41)),brace)
		return
	if fit:
		left.show()
		left.position = p._hand.position + p._hand.basis * Vector3(-.182,-.05,.03)
		left.rotation = Vector3(0,.1,.25+twist.z)
		return
	if _changing_cell > 0:
		var steady := sin(PI * cell)
		left.show()
		left.position = Vector3(-.215,-.39,-.26) + Vector3(.167,.447,-.109)*steady
		left.rotation = Vector3(.2,.17,-.53)*steady
		return
	if _cover > 0 and not inspecting and not p.cranking:
		# Ладонь упирается в кромку укрытия. При задержке дыхания идёт ко рту.
		var brace := Vector3(-.23,-.14,-.365) + wrist
		var face := Vector3(-.065,-.129,-.196)
		left.show()
		left.position = Vector3(-.29,-.43,-.22).lerp(brace.lerp(face,_mouth),_cover)
		left.rotation = Vector3(.17+.26*_mouth,.23-_mouth*.73,-.48-_mouth*.88)
		return
	if is_instance_valid(p._door_grip) and p._door_grip.grabbed:
		var latch := p._door_grip._handle
		var aim := to_local(latch.to_global(Vector3(-0.1, 0, 0.085)))
		left.position = aim.limit_length(0.77)
		left.rotation.z = -0.66 + latch.rotation.z
	elif p.riding != null and _throw <= 0.0:
		_grip(left, p.riding, true)
		if not right.visible:
			_grip(right, p.riding, false)
	elif _throw > 0.0 and not inspecting:
		var swing := _throw / 0.37
		left.show()
		left.position = Vector3(-0.27 + swing * 0.19, -0.43 + swing * 0.39, -0.21 - swing * 0.37)
		left.rotation.z = -swing * 0.88


func _crank(p: Player, delta: float) -> void:
	_item = ""
	_brace = 0.0
	var lift := smoothstep(0, 1, _charging)
	dynamo.position = Vector3(.015, -.155 - (1-lift)*.38, -.46) + Vector3.UP * sin(p._bob)*p._bob_amp*.008
	dynamo.spin(delta if p.cranking else 0.0, p.battery)
	left.show()
	right.show()
	right.transform = dynamo.transform * Transform3D(Basis.IDENTITY, Vector3(.17,0,0))
	# Шатун крутится вокруг оси, кисть остаётся на свободно вращающейся рукоятке.
	left.position = dynamo.handle()
	left.rotation = Vector3(-.17,.23,-.27 + .14 * sin(dynamo.rotor.rotation.z))


## Руки остаются на рукоятях даже при повороте камеры.
func _grip(hand: Node3D, cart: Trolley, is_left: bool) -> void:
	hand.show()
	hand.position = to_local(cart.hand_grip(is_left))
	var tilt := 0.0 if is_left and cart.braking else -PI * 0.5
	hand.rotation = (global_basis.inverse() * cart.global_basis * Basis(Vector3.BACK, tilt if is_left else -tilt)).get_euler()
