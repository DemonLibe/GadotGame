class_name NightTrain
extends Node3D
## Дополнительный рейс на пути 02. Путь отделён от основной сети и от финального вагона.
enum Phase { WAITING, BRAKING, OPENING, BOARDING, CLOSING, LEAVING, GONE }
const DOORS := [-3.6, 3.6]
const RUN_IN := 7.5
const SLIDE := 1.24
const LEAF := 0.365
const TRAVEL := 0.78
var phase := Phase.WAITING
var _cars := Node3D.new()
var _leaves: Array[MeshInstance3D] = []
var _gates: Array[CollisionShape3D] = []
var _time := 0.0
var _visited := false
var _boarded := false
var _motor := AudioStreamPlayer3D.new()
var _lights: Array[OmniLight3D] = []
var _signal := ProcTex.emissive(Color("f82a12"))
var _dust := CPUParticles3D.new()
var _knock := 0.0
var _knocks := 0
var _heads: Array[Node3D] = []
var _stare := 0.0


func setup(height: float) -> void:
	position.y = height
	add_child(_cars)
	for i in 2:
		_car(-14.86 * i, i == 0)
	_track()
	_drift()
	_motor.stream = Sfx.engine()
	_motor.position = Vector3(5, 0.5, 0)
	_motor.unit_size = 12.0
	_motor.max_distance = 38.0
	_cars.add_child(_motor)
	_motor.add_to_group("echo_source")
	for x in [-4.3, 0.0, 4.3, 8.15, -9.6]:
		var light := OmniLight3D.new()
		light.position = Vector3(x, 1.96, 0)
		light.omni_range = 5.2
		light.light_energy = 1.67
		light.light_color = Color("ffe4ac")
		light.add_to_group("cull_light")
		light.add_to_group("fear_light")
		_cars.add_child(light)
		_lights.append(light)
	var head := _lights[3]
	head.position = Vector3(7.7, 0.68, -0.73)
	head.light_energy = 4.7
	head.omni_range = 8.6
	for f in [-1, 1]:
		Geo.sphere(_cars, Vector3(7.291, 0.39, f * 0.843), 0.129, ProcTex.emissive(Color("fff3bd"), 3.0))


func _drift() -> void:
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = ProcTex.soft_dot()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.68, 0.72)
	quad.material = mat
	_dust.mesh = quad
	_dust.position = Vector3(0, 0.08, -1.79)
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(10, 0.04, 0.15)
	_dust.amount = 65
	_dust.lifetime = 2.4
	_dust.direction = Vector3(1, 0.26, -0.58)
	_dust.initial_velocity_min = 0.65
	_dust.initial_velocity_max = 2.05
	_dust.gravity = Vector3(0, 0.05, 0)
	_dust.spread = 13
	_dust.color_ramp = Gradient.new()
	_dust.color_ramp.colors = PackedColorArray([Color("b19f8042"), Color("b6b18c00")])
	_dust.emitting = false
	add_child(_dust)


func _car(cx: float, lead: bool) -> void:
	ExtModels.fixture(_cars, "night_car", Vector3(cx, 0, 0))
	for x in DOORS:
		for f in [-1, 1]:
			var leaf := ExtModels.fixture(_cars, "night_leaf", Vector3(cx + x + f * LEAF, 0, -1.47))
			if lead:
				_leaves.append(leaf)
			ExtModels.fixture(_cars, "night_leaf", Vector3(cx + x + f * LEAF, 0, 1.47), PI)
		Geo.box(_cars, Vector3(cx + x, 2.184, -1.442), Vector3(0.103, 0.052, 0.032), _signal, false)
	var tube := ProcTex.emissive(Color("ffdda3"), 1.52)
	for i in range(-6, 7, 2):
		Geo.box(_cars, Vector3(cx + i, 2.302, 0), Vector3(1.39, 0.042, 0.145), tube, false)
	for spec in [[-6.46, 0], [-5.65, 1], [-2.25, 1], [-1.53, 0], [1.53, 1], [2.25, 0], [5.49, 1], [6.36, 0]]:
		_seat(cx + spec[0], 1.015, spec[1] == 0)
	for x in [-5.98, -1.74, 2.14, 5.63]:
		_seat(cx + x, -1.016, x >= 0)
	var board := Geo.box(_cars, Vector3(cx, 2.207, -1.433), Vector3(2.36, 0.231, 0.039), ProcTex.flat(Color("161e23")), false)
	var destination := Geo.label(board, Vector3(0, 0, -0.024), tr("48     ДОМАШНЯЯ"), 180, 52, Color("ffcc71"), false, 0.0032)
	destination.font = HudWidgets.oswald(600)
	Geo.label(_cars, Vector3(cx, 0.209, -1.48), "0340", 180, 48, Color("f9dfa2"), true, 0.003).font = HudWidgets.mono()


func _seat(x: float, z: float, cap: bool) -> void:
	var outfit := "cap" if cap else "scarf"
	var seated := ExtModels.fixture(_cars, "rider_" + outfit, Vector3(x, 0, z), PI if z > 0 else 0.0, 33)
	var face := ExtModels.fixture(seated, "face_" + outfit, Vector3(0, 1.046, 0.081), 0, 23)
	_heads.append(face)


func _watch(delta: float, eyes: Vector3) -> void:
	_stare += delta
	for i in _heads.size():
		var face := _heads[i]
		var local := (face.get_parent() as Node3D).to_local(eyes) - face.position
		var turn := smoothstep(0.35, 0.97, _stare - fmod(i * 0.27, 1.75))
		if local.length_squared() > 49 or local.z < -0.5:
			turn = 0.0
		var yaw := clampf(atan2(local.x, local.z), -1.36, 1.36)
		var pitch := clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.12, 0.32)
		face.rotation.y = lerp_angle(face.rotation.y, yaw * turn, 1.0 - exp(-delta * 9))
		face.rotation.x = lerpf(0.25, -pitch, turn)


func _track() -> void:
	# Физические границы пути постоянны. Только после полной остановки открываются два прохода.
	Geo.solid(self, Vector3(0, -0.12, 0), Vector3(14.4, 0.24, 3.04))
	Geo.solid(self, Vector3(0, 1.36, 0.904), Vector3(14.4, 2.72, 0.91))
	Geo.solid(self, Vector3(0, 2.43, 0), Vector3(14.4, 0.28, 3.04))
	Geo.solid(self, Vector3(0, 1.33, -1.04), Vector3(5.72, 2.66, 1.04))
	for side in [-1, 1]:
		Geo.solid(self, Vector3(side * 8.46, 1.34, -1.04), Vector3(8.24, 2.68, 1.04))
		Geo.solid(self, Vector3(side * 7.055, 1.24, 0), Vector3(0.3, 2.48, 2.83))
		var barrier := Geo.solid(self, Vector3(side * 3.6, 1.37, -1.491), Vector3(1.48, 2.74, 0.127))
		_gates.append(barrier.get_child(0))


func _doors(fraction: float) -> void:
	var distance := LEAF + TRAVEL * smoothstep(0.0, 1.0, fraction)
	for i in _leaves.size():
		_leaves[i].position.x = DOORS[i >> 1] + (2 * (i % 2) - 1) * distance


func _enter(next: Phase) -> void:
	phase = next
	_dust.emitting = phase in [Phase.BRAKING, Phase.LEAVING]
	_time = 0.0
	_cars.visible = phase != Phase.WAITING and phase != Phase.GONE
	for gate in _gates:
		gate.disabled = phase == Phase.BOARDING
	_signal.emission = Color("5bffc2") if phase == Phase.BOARDING else Color("fc3715")
	_signal.albedo_color = _signal.emission
	if phase == Phase.BRAKING or phase == Phase.LEAVING:
		_motor.play()
		Game.play_at(Sfx.rumble(), global_position + Vector3(0, 0, -3), -4.0)
	else:
		_motor.stop()
	if phase == Phase.OPENING or phase == Phase.CLOSING:
		Game.play_at(Sfx.hiss(), global_position + Vector3.UP, -2.0)
		Game.play_at(Sfx.clank(), global_position, -6.0)


func reset() -> void:
	_stare = 0
	for face in _heads:
		face.rotation = Vector3(0.25, 0, 0)
	_enter(Phase.WAITING)
	_cars.position.x = -26.0
	_doors(0)
	_visited = false
	_boarded = false
	_knocks = 0


func request() -> void:
	if phase == Phase.WAITING:
		_enter(Phase.BRAKING)


func tick(delta: float, player: Player) -> void:
	var p := to_local(player.global_position)
	var nearby := p.z > -13 and p.y < 4.0
	if phase == Phase.WAITING and Game.day == 5 and nearby:
		request()
	if phase in [Phase.WAITING, Phase.GONE]:
		return
	_time += delta
	if nearby:
		_visited = true
	match phase:
		Phase.BRAKING:
			if _time >= 5.3 and _time - delta < 5.3:
				Game.play_at(Sfx.scrape(), global_position + Vector3(4, 0, -1), -8.0)
			var progress := minf(1.0, _time / RUN_IN)
			_cars.position.x = -26.0 * (1.0 - progress) * (1.0 - progress)
			_motor.pitch_scale = 0.89 - progress * 0.61
			player.rail_shake = 0.015 * (1.0 - progress) if nearby else 0.0
			if _time >= RUN_IN + 0.43:
				_enter(Phase.OPENING)
		Phase.OPENING:
			_doors(_time / SLIDE)
			if _time >= SLIDE:
				_enter(Phase.BOARDING)
		Phase.BOARDING:
			if p.z > -1.23 and not _boarded:
				_boarded = true
				_knocks = 4
				_knock = 0.56
				Game.say(tr("Они смотрят мимо меня. На моё место. На сиденье остался след от мокрой куртки."))
			if _boarded and nearby:
				_watch(delta, player.camera.global_position)
			if _knocks > 0:
				_knock -= delta
				if _knock <= 0:
					_knocks -= 1
					Game.play_at(Sfx.door_tap(_knocks == 0), global_position + Vector3(6.7, 1.32, 0), -0.8)
					if _knocks > 1:
						_knock = Game.knock[3 - _knocks]
					else:
						_knock = 1.24
					if _knocks == 0:
						Game.say(tr("Пап, ты же уже сел."), Game.WHISPER, 3.2)
			# Пока игрок на перроне или внутри, двери не захлопнутся. Просмотр по камере не считается визитом.
			if _visited and p.z < -13.6:
				_enter(Phase.CLOSING)
		Phase.CLOSING:
			_doors(1.0 - _time / SLIDE)
			if _time >= SLIDE:
				_enter(Phase.LEAVING)
		Phase.LEAVING:
			_cars.position.x = 0.72 * _time * _time
			_motor.pitch_scale = 0.27 + _time * 0.093
			if _cars.position.x > 36:
				_enter(Phase.GONE)
