class_name Double
extends Node3D
## Двойник (4–5 и 7 смены): далеко в тоннеле стоит обходчик в каске и светит налобником прямо в глаза.
## Подойдёшь ближе — фонарь гаснет, и там никого. Только каска на полу.

const VANISH_DIST := 4.5
const LIFE := 14.0

var player: Player
var badge := "08"
var headlamp_on := true
var reach := 0.0  # поднять рацию за стеклом поста
var _life := LIFE
var _lamp: SpotLight3D
var _gone := false
var _away := 0.0
var _watch := 0.0
var _copied := false
var _foot := 0.0
var _steps := 0
var _floor: Level
var _glass: MeshInstance3D
var _helmet := Node3D.new()
var _skel: Skeleton3D
var _bones := {}
var _time := 0.0
var _echo: Array[Vector3] = []
var _sample := 0.0
var _echo_pose := Vector3.ZERO


func _ready() -> void:
	add_to_group("day_objects")
	# Силуэт: тёмная роба, жёлтая каска. В слепящем луче видно только очертания.
	var cloth := ProcTex.flat(Color(0.05, 0.05, 0.05), 1.0)
	var head_y := 1.72
	if ResourceLoader.exists(WORKER):
		head_y = _build_worker()
	else:
		var body := Geo.capsule(self, Vector3(0, 0.95, 0), 0.25, 1.3, cloth)
		body.scale.x = 1.3
		Geo.sphere(self, Vector3(0, 1.72, 0), 0.13, cloth)
		Geo.capsule(self, Vector3(-0.32, 1.0, 0), 0.07, 0.75, cloth)
		Geo.capsule(self, Vector3(0.32, 1.0, 0), 0.07, 0.75, cloth)
	# Высокий ворот и номер обходчика на спине различимы в глазок.
	var collar := Geo.cylinder(self, Vector3(0, head_y - 0.22, 0), 0.133, 0.115, cloth)
	collar.scale.z = 0.91
	var patch := ProcTex.flat(Color(0.35, 0.33, 0.27))
	Geo.box(self, Vector3(0, head_y - 0.383, 0.167), Vector3(0.195, 0.11, 0.015), patch, false)
	Geo.label(self, Vector3(0, head_y - 0.385, 0.178), badge, 0, 38, Color(0.045, 0.04, 0.035), false, 0.0025).font = HudWidgets.oswald(600)
	# Каска поворачивается вместе с головой, выключенная лампа не светит в глазок.
	add_child(_helmet)
	_helmet.position.y = head_y - 0.075
	var yellow := ProcTex.flat(Color("c28b21"), 0.62)
	var rubber := ProcTex.flat(Color("231e19"), 0.72)
	var brass := ProcTex.flat(Color("ae7644"), 0.48, 0.4)
	var helmet := Geo.sphere(_helmet, Vector3(0, 0.095, 0), 0.139, yellow)
	(helmet.mesh as SphereMesh).is_hemisphere = true
	(helmet.mesh as SphereMesh).height = .139
	helmet.scale = Vector3(1.0, 0.84, 1.12)
	var brim := Geo.cylinder(_helmet, Vector3(0, 0.095, -0.02), 0.164, 0.014, yellow)
	brim.scale.z = 1.16
	var band := Geo.cylinder(_helmet, Vector3(0, 0.119, 0), 0.143, 0.029, rubber)
	band.scale.z = 1.11
	Geo.box(_helmet, Vector3(0, 0.195, 0), Vector3(0.028, 0.02, 0.16), yellow, false)
	for side in [-1, 1]:
		Geo.box(_helmet, Vector3(0.091 * side, 0.06, 0.023), Vector3(0.029, 0.075, 0.048), rubber, false)
		Geo.box(_helmet, Vector3(0.12 * side, 0.114, 0.074), Vector3(0.036, 0.028, 0.039), brass, false)
	var axis := Basis(Vector3.RIGHT, PI / 2)
	Geo.cylinder(_helmet, Vector3(0, 0.128, -0.17), 0.043, 0.072, rubber, axis)
	Geo.cylinder(_helmet, Vector3(0, 0.128, -0.201), 0.0435, 0.012, brass, axis)
	var glass := ProcTex.emissive(Color("fff3dc"), 3.3) if headlamp_on else ProcTex.flat(Color("302e27"), 0.22, 0.54)
	_glass = Geo.cylinder(_helmet, Vector3(0, 0.128, -0.21), 0.032, 0.01, glass, axis)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, 0.128, -0.224)
	_lamp.light_color = Color(1.0, 0.95, 0.85)
	_lamp.light_energy = 6.0
	_lamp.spot_range = 30.0
	_lamp.spot_angle = 18.0
	_lamp.visible = headlamp_on
	_lamp.shadow_enabled = false
	_helmet.add_child(_lamp)


## Фигура человека (Universal Base Characters, Quaternius, CC0) в тёмной робе, руки опущены.
## Модель без анимаций, в позе «Т» — руки опускаем поворотом костей. Возвращает высоту головы.
const WORKER := "res://models/worker/worker.gltf"
const HEIGHT := 1.78


func _build_worker() -> float:
	var m := (load(WORKER) as PackedScene).instantiate() as Node3D
	m.rotation.y = PI  # лицом к -Z узла: узел смотрит на обходчика через look_at
	add_child(m)
	_suit = ShaderMaterial.new()
	_suit.shader = SUIT
	_suit.set_shader_parameter("skin_tex", load("res://models/worker/worker_albedo.png"))
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _suit
	var sk := m.find_children("*", "Skeleton3D", true, false)
	if not sk.is_empty():
		var skel := sk[0] as Skeleton3D
		# Поворот в осях модели (вокруг оси «спина—грудь»), пересчитанный в локальные оси кости.
		for side in [["upperarm_l", -1.0], ["upperarm_r", 1.0]]:
			var b := skel.find_bone(side[0])
			if b < 0:
				continue
			var pg := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.get_rotation_quaternion()
			var turn := Quaternion(Vector3.BACK, deg_to_rad(ARM_DOWN) * float(side[1]))
			skel.set_bone_pose_rotation(b, pg.inverse() * turn * pg * skel.get_bone_pose_rotation(b))
		_skel = skel
		for bone in ["thigh_l", "thigh_r", "Head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "spine_03"]:
			var index := skel.find_bone(bone)
			if index >= 0:
				var basis := skel.get_bone_global_pose(skel.get_bone_parent(index)).basis.get_rotation_quaternion()
				_bones[bone] = [index, basis, skel.get_bone_pose_rotation(index)]
	var box := Geo.mesh_bounds(m)
	var k := HEIGHT / maxf(box.size.y, 0.001)
	m.scale = Vector3.ONE * k
	m.position.y = -box.position.y * k
	_place_suit.call_deferred()
	return HEIGHT - 0.06


## Высоту ног шейдер считает от пола, где стоит фигура.
func _place_suit() -> void:
	if _suit and is_inside_tree():
		_suit.set_shader_parameter("base_y", global_position.y)


const ARM_DOWN := 72.0
## Роба обходчика поверх голой базовой фигуры: тёмный комбинезон со светоотражающими полосами
## на груди и коленях; выше шеи — землистое лицо. Высоты — в метрах от пола.
const SUIT := preload("res://scripts/props/worker_suit.gdshader")
var _suit: ShaderMaterial


func _pose(bone: String, rotation: Quaternion) -> void:
	if not _bones.has(bone):
		return
	var spec: Array = _bones[bone]
	var basis: Quaternion = spec[1]
	_skel.set_bone_pose_rotation(spec[0], basis.inverse() * rotation * basis * spec[2])


func _breathe(delta: float) -> void:
	_time += delta
	var inhale := sin(_time * 1.95)
	# Медленно прислушивается и резко возвращает голову прямо.
	var cycle := fmod(_time, 8.6)
	var turn := smoothstep(1.0, 4.25, cycle) - smoothstep(6.6, 6.93, cycle)
	var yaw := 0.47 * turn if not headlamp_on else 0.09 * turn
	var tilt := 0.19 * turn
	if player and _time < 7.0:
		_sample += delta
		if _sample >= 0.08:
			_sample = fmod(_sample, 0.08)
			_echo.append(Vector3(player.head.rotation.x, player.head.position.x, float(player.has_light())))
			if _echo.size() > 12:
				_echo_pose = _echo.pop_front()
				_lamp.visible = headlamp_on and _echo_pose.z > 0
				_glass.visible = _lamp.visible
		yaw = -_echo_pose.y * 1.45
		tilt = _echo_pose.y * 0.57
	elif player:
		_echo_pose = _echo_pose.move_toward(Vector3.ZERO, delta * 4.0)
		_lamp.visible = headlamp_on
		_glass.visible = true
	_helmet.rotation = Vector3(-0.02 * inhale + _echo_pose.x * 0.5, yaw, tilt)
	_pose("Head", Quaternion(Vector3.RIGHT, _echo_pose.x * 0.5) * Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.FORWARD, tilt))
	_pose("spine_03", Quaternion(Vector3.RIGHT, 0.022 * inhale - .12 * reach))
	_pose("upperarm_l", Quaternion(Vector3.RIGHT, 0.043 * inhale - 0.065))
	_pose("upperarm_r", Quaternion(Vector3.RIGHT, -0.034 * inhale - 0.11 * turn + .68 * reach))
	_pose("lowerarm_l", Quaternion(Vector3.RIGHT, 0.125 + 0.022 * inhale))
	_pose("lowerarm_r", Quaternion(Vector3.RIGHT, 0.15 + 0.28 * turn + 1.48 * reach))


## Эвакуируемый носит кепку, шарф и сумку через плечо.
func dress_passenger() -> void:
	for piece in _helmet.get_children():
		piece.hide()
	var wool := ProcTex.kit("blanket_wool",Color("a68668"))
	var leather := ProcTex.flat(Color("452d1c"),.73)
	Geo.sphere(_helmet,Vector3(0,.122,0),.14,leather).scale = Vector3(1.04,.68,1.07)
	Geo.sphere(_helmet,Vector3(0,.089,-.124),.11,leather).scale = Vector3(.94,.08,.86)
	Geo.cylinder(self,Vector3(0,1.5,0),.154,.127,wool).rotation.z = -.12
	Geo.box(self,Vector3(.089,1.347,-.153),Vector3(.085,.36,.032),wool,false).rotation.z = .1
	Geo.box(self,Vector3(-.016,1.196,-.179),Vector3(.049,.654,.021),leather,false).rotation.z = .63
	Geo.box(self,Vector3(.18,.869,-.144),Vector3(.254,.238,.159),leather,false)
	Geo.box(self,Vector3(.18,.899,-.231),Vector3(.27,.138,.026),ProcTex.kit("wood",Color("72533b")),false)
	Geo.box(self,Vector3(.18,.85,-.25),Vector3(.043,.055,.019),ProcTex.flat(Color("b88852"),.43,.5),false)
	if _suit:
		_suit.set_shader_parameter("passenger",true)


func playback_step(angle: float) -> void:
	_pose("thigh_l",Quaternion(Vector3.RIGHT,angle))
	_pose("thigh_r",Quaternion(Vector3.RIGHT,-angle))


func _process(delta: float) -> void:
	if is_visible_in_tree() and _skel:
		_breathe(delta)
	if _gone or player == null:
		return
	if not is_instance_valid(player) or not is_visible_in_tree():
		return
	var p := player.global_position
	var gap := global_position.distance_to(p)
	if gap < VANISH_DIST or _life <= 0.0:
		_vanish()
		return
	var direction := (p - global_position).slide(Vector3.UP)
	if direction.is_zero_approx():
		return
	look_at(global_position + direction, Vector3.UP)
	_lamp.look_at(player.camera.global_position, Vector3.UP)
	_life -= delta
	var eye := global_position + Vector3.UP * 1.48
	var watched := player.is_looking_at(eye, 0.66)
	_watch = _watch + delta if watched else 0.0
	_away = 0.0 if watched else _away + delta
	if not _copied and (_watch > 1.1 or _away > 2.0):
		_copied = true
		var pattern := create_tween()
		for i in (4 if Game.answered_door else 3):
			if i > 0:
				pattern.tween_interval(Game.knock[i - 1] if i < 3 else 0.85)
			pattern.tween_callback(_imitate.bind(i == 3))
	if _copied and player.is_lighting(eye) and _watch > 2.6:
		_vanish()
		return
	if _away > 0.45 and _floor and gap < 37 and _steps < 9:
		# Только по доступному проходу. Не перескакиваем за спину через стену.
		var step := (_floor.next_waypoint(global_position, p) - global_position).slide(Vector3.UP).limit_length(delta * 2.6)
		if _floor.is_walkable(global_position + step):
			global_position += step
			_foot += step.length()
			if _foot >= 1.12:
				_foot -= 1.12
				_steps += 1
				Game.play_at(ShiftScore.effect("footfall"), global_position, -3.0)


func _imitate(fourth: bool) -> void:
	Game.play_at(Sfx.door_tap(fourth), global_position + Vector3.UP * 1.4)
	_lamp.light_energy = 11
	create_tween().tween_property(_lamp, "light_energy", 6.0, 0.19)


func _vanish() -> void:
	_gone = true
	Game.play_at(Sfx.click(), global_position + Vector3(0, 1.8, 0), 2.0)
	# Каска остаётся на полу — там, где он стоял.
	_lamp.hide()
	_glass.material_override = ProcTex.flat(Color("302e27"), 0.22, 0.54)
	_helmet.reparent(get_parent())
	_helmet.global_position = global_position + Vector3.UP * 0.015
	_helmet.rotation = Vector3(0.38, randf() * TAU, 0.32)
	_helmet.add_to_group("day_objects")
	if player.global_position.distance_to(global_position) < 25.0:
		Game.add_fear(15.0)
		Game.say_once("double", tr("Его фонарь погас — и никого. Только каска. Жёлтая. Как моя."), Game.THOUGHT, 4.5)
	queue_free()
