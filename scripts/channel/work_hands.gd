class_name WorkHands
extends Node3D
## Два запястья привязаны к камере. Предмет в правой руке, действие выполняется левой.
var right: Node3D
var left: Node3D
var _gesture := 0.0
var _recoil := 0.0
var _t := 0.0
var _lift := 0.0
var _item := ""
var _viewer := Node3D.new()
var inspecting := false
var _key := OmniLight3D.new()


func _ready() -> void:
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
	var palm := Node3D.new()
	add_child(palm)
	var glove := ExtModels.fixture(palm, "grip")
	var sleeve := ProcTex.flat(Color("373e42"), 0.87)
	var cuff := ProcTex.flat(Color("7f603b"), 0.82)
	var axis := Basis(Vector3(0.77, 0.50, -0.32).normalized(), 0.55)
	# Манжета и рукав продолжают перчатку в сторону локтя.
	for item in [[0.08, -0.106, 0.187, 0.061, 0.139, sleeve], [0.091, -0.134, 0.231, 0.065, 0.024, cuff], [0.115, -0.182, 0.312, 0.071, 0.201, sleeve]]:
		Geo.cylinder(palm, Vector3(item[0], item[1], item[2]), item[3], item[4], item[5], Basis(Vector3.RIGHT, -1.01) * axis)
	for part in palm.get_children():
		part.layers = 3
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mirror:
		palm.scale.x = -1.0
	glove.visibility_range_end = 0.0
	palm.hide()
	return palm


func reach() -> void:
	_gesture = 0.47


func kick() -> void:
	_recoil = 1.0


func inspect(player: Player) -> void:
	if inspecting:
		stop(player)
		return
	var item := player.held()
	if item.is_empty() or player.count_of(item)<=0 or player.input_locked or player.climbing or player.hiding or player.riding:
		return
	var model := player.make_model(item)
	_viewer.add_child(model)
	for part in model.find_children("*", "MeshInstance3D", true, false):
		part.layers = 3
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


func pose(p: Player, delta: float) -> void:
	_t += delta
	_gesture = maxf(0, _gesture - delta)
	_recoil = move_toward(_recoil, 0, delta * 5.5)
	var held := p.held()
	if _item != held:
		_lift = 1.0
		_item = held
	_lift = maxf(0.0, _lift - delta * 4.8)
	var fear := clampf(Game.fear / 100.0, 0, 1)
	var wrist := Vector3(sin(29 * _t), cos(31 * _t), 0) * fear * fear * 0.013
	var sway := Vector3(sin(p._bob), -absf(cos(p._bob)), 0) * p._bob_amp * 0.013
	var offset := sway + wrist + Vector3(0, -_lift * 0.34 + _recoil * 0.031, 0.06 * _recoil)
	p._hand.position = Player.HAND_POS + offset
	p._hand.rotation.x = _recoil * 0.44
	right.visible = not inspecting and not held.is_empty() and p.count_of(held)>0 and not p.climbing
	right.position = p._hand.position + Vector3(-0.025, -0.051, 0.02)
	right.rotation.x = p._hand.rotation.x
	if held in ["filter", "map"]:
		right.position.x += 0.107
	var press := sin(PI * _gesture / 0.47)
	if p.cranking or p.climbing:
		press = 0.74 + 0.22 * sin(_t * (12.0 if p.cranking else 4.1))
	elif p._target and is_instance_valid(p._target) and Input.is_action_pressed("interact") and not p.input_locked:
		press = maxf(press, 0.77)
	left.visible = not inspecting and press>0.03
	left.position = Vector3(-0.27 + press * 0.187, -0.42 + press * 0.34, -0.27 - 0.266 * press) + wrist
	left.rotation.z = press * -0.39
