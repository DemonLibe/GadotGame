class_name Concourse
extends Node3D
## Вход под лестницей. Местный ноль расположен над осью нового пути, на высоте старого перрона.
const TOP := -19.0
const BOTTOM := -7.8
const DROP := 5.6
const TREAD := 0.4
const SPEED := 0.88
const MINT := Color("a6f6d5")
const GOLD := Color("ffd284")
const WHITE := Color("fff4d2")
const OPEN_SHIFT := 5
var train: NightTrain
var accessible := false
var _shutter: StaticBody3D
var _signal: MeshInstance3D
var circuits := [true, true]
var _lamps := [[], []]
var _bulbs := [ProcTex.emissive(WHITE), ProcTex.emissive(MINT)]
var _steps: Array[MultiMesh] = []
var _belts: Array[StaticBody3D] = []
var _phase := 0.0
var reverse_left := 0.0
var _direction := 1.0
var _moving := false
var _level: Level
var _blackout := false
var _dark := ProcTex.flat(Color("182626"), 0.6)
var _brass := ProcTex.flat(Color("b3874a"), 0.35, 0.59)
var _green := ProcTex.paint(Color("275854"), "hall_jade")
var _stone: StandardMaterial3D


func setup(level: Level) -> void:
	_level = level
	position = Vector3(Level.SHAFT_X, Level.FLOOR_Y, 0)
	_stone = level.m_granite.duplicate()
	_stone.roughness = 0.76
	_stone.normal_scale = 0.31
	_stone.metallic = 0.12
	_stone.uv1_scale = Vector3(0.39, 0.39, 0.39)
	# На мокрых участках пол сильнее отражает свет плафонов.
	var patches := NoiseTexture2D.new()
	var grain := FastNoiseLite.new()
	grain.frequency = 0.019
	patches.width = 256
	patches.height = 256
	patches.seamless = true
	patches.noise = grain
	patches.color_ramp = Gradient.new()
	patches.color_ramp.offsets = PackedFloat32Array([0.38, 0.62])
	patches.color_ramp.colors = PackedColorArray([Color("595959"), Color("eaeaea")])
	_stone.roughness_texture = patches
	_hall()
	_escalators()
	_platform()
	train = NightTrain.new()
	add_child(train)
	train.setup(-DROP)
	reset()


func reset(day := Game.day) -> void:
	accessible = day >= OPEN_SHIFT
	_shutter.visible = not accessible
	_shutter.collision_layer = 0 if accessible else 1
	_signal.material_override = ProcTex.emissive(MINT if accessible else Color("ea4a2d"), 2.4)
	reverse_left = 0.0
	train.reset()
	set_lights(0, true)
	set_lights(1, true)


func set_lights(zone: int, enabled: bool) -> void:
	circuits[zone] = enabled
	var factor := 1.0 if enabled and not _level.blackout else 0.0
	for lamp in _lamps[zone]:
		lamp.light_energy = lamp.get_meta("rated") * factor
	_bulbs[zone].emission_energy_multiplier = 2.1 * factor
	_bulbs[zone].albedo_color = _bulbs[zone].emission if factor else Color("44443a")


func _lamp(pos: Vector3, color: Color, power: float, reach: float, zone := -1) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = power
	lamp.omni_range = reach
	lamp.position = pos
	lamp.add_to_group("cull_light")
	lamp.add_to_group("fear_light")
	add_child(lamp)
	if zone >= 0:
		lamp.set_meta("rated", power)
		_lamps[zone].append(lamp)


func _sign(at: Vector3, caption: String, width: float, height: float, angle := 180, tint := WHITE) -> void:
	var plate := Geo.box(self, at, Vector3(width, height, 0.09), _dark, false, Basis(Vector3.UP, deg_to_rad(angle)))
	Geo.box(plate, Vector3(0, height * 0.42, 0.049), Vector3(width * 0.98, 0.018, 0.01), _brass, false)
	var label := Geo.label(plate, Vector3(0, -0.01, 0.055), caption, 0, 68, tint, false, height * 0.65 / 68)
	label.font = HudWidgets.oswald(600)
	Geo.fit_label(label, width * 0.9)


func _entrance() -> void:
	_shutter = StaticBody3D.new()
	_shutter.position = Vector3(0, 0, -29.91)
	add_child(_shutter)
	Geo.collider_box(_shutter, Vector3(2.42, 2.68, .15), Vector3.UP * 1.34)
	Geo.box(_shutter, Vector3.UP * 1.34, Vector3(2.4, 2.68, .1), _green, false)
	for i in 16:
		Geo.box(_shutter, Vector3(0, .08 + .163 * i, -.055), Vector3(2.39, .03, .038), _dark, false)
	for side in [-1, 1]:
		Geo.box(self, Vector3(side * 1.19, 1.33, -29.99), Vector3(.075, 2.66, .16), _brass, false)
	var plate := Geo.box(_shutter, Vector3(0, 1.52, -.093), Vector3(1.34, .48, .045), _dark, false)
	var notice := Geo.label(plate, Vector3(0, 0, -.025), tr("ПУТЬ 02 · ЗАКРЫТО\nВХОД ПО ЗЕЛЁНОМУ СИГНАЛУ"), 180, 52, GOLD, false, .0029)
	notice.font = HudWidgets.oswald(600)
	Geo.fit_label(notice, 1.23)
	_signal = Geo.sphere(self, Vector3(0, 2.72, -30.08), .082, _dark)


func _hall() -> void:
	# Северная стена примыкает к существующей станции. Ось прохода совпадает с лестницей.
	var tile := _level.m_tiles
	var stone := _level.m_concrete
	Geo.box(self, Vector3(0, -0.15, -24.5), Vector3(12, 0.3, 11), _stone)
	Geo.box(self, Vector3(0, 4.35, -24.5), Vector3(12, 0.3, 11), stone)
	for s in [-1, 1]:
		Geo.box(self, Vector3(6.15 * s, 2.1, -24.5), Vector3(0.3, 4.2, 11), tile)
		Geo.box(self, Vector3(3.6 * s, 2.1, -29.85), Vector3(4.8, 4.2, 0.3), tile)
		Geo.box(self, Vector3(4 * s, 2.1, TOP), Vector3(4, 4.2, 0.3), tile)
		Geo.box(self, Vector3(5.96 * s, 0.55, -24.42), Vector3(0.1, 1.1, 10.48), _green, false)
		Geo.box(self, Vector3(5.89 * s, 1.13, -24.42), Vector3(0.06, 0.045, 10.48), _brass, false)
		for z in [-26.7, -21.5]:
			var x: float = 3.14 * s
			Geo.box(self, Vector3(x, 2.1, z), Vector3(0.5, 4.2, 0.52), _green)
			for y in [0.14, 3.8, 4.02]:
				Geo.box(self, Vector3(x, y, z), Vector3(0.68, 0.21, 0.7), _brass if y == 3.8 else _dark, false)
		Geo.box(self, Vector3(2.92 * s, 4.02, -24.5), Vector3(0.82, 0.27, 10.9), _green, false)
	Geo.box(self, Vector3(0, 3.5, TOP), Vector3(4, 1.4, 0.3), _green)
	_sign(Vector3(0, 3.16, TOP - 0.21), tr("02     ПОСАДКА     ↓"), 3.88, 0.59, 180, GOLD)
	_sign(Vector3(0, 3.07, -29.62), tr("08     К ЛЕСТНИЦЕ"), 2.78, 0.49, 0)
	_sign(Vector3(0, 3.08, -30.08), tr("ВЕСТИБЮЛЬ     ↓"), 2.47, 0.48, 180, GOLD)
	_lamp(Vector3(0, 2.55, -30.86), GOLD, 0.78, 4.5)
	_entrance()
	# Два ряда турникетов. Центральный проход всегда открыт.
	for s in [-1, 1]:
		for i in 2:
			var x: float = s * (1.15 + i * 1.04)
			ExtModels.fixture(self, "turnstile", Vector3(x, 0, -24.15), 0 if s == 1 else PI)
			Geo.box(self, Vector3(x, 0.77, -24.662), Vector3(0.14, 0.04, 0.02), ProcTex.emissive(Color("fb4521")), false)
		Geo.solid(self, Vector3(1.954 * s, 0.55, -24.15), Vector3(2.02, 1.10, 1.03))
		for z in [-25.9, -22.53]:
			Geo.box(self, Vector3(0.86 * s, 0.006, z), Vector3(0.051, 0.012, 2.17), _brass, false)
	# Закрытая касса со ставнями и лотком.
	Geo.box(self, Vector3(5.12, 1.64, -24.1), Vector3(1.70, 3.28, 4.1), _green)
	for z in [-25.02, -23.18]:
		Geo.box(self, Vector3(4.247, 1.65, z), Vector3(0.09, 1.27, 1.53), _dark, false)
		for i in 10:
			Geo.box(self, Vector3(4.194, 1.22 + i * 0.108, z), Vector3(0.027, 0.082, 1.38), _level.m_metal, false)
		Geo.box(self, Vector3(4.065, 1.036, z), Vector3(0.455, 0.098, 1.643), _brass, false)
	_sign(Vector3(4.18, 2.76, -24.1), tr("КАССЫ    /    ЗАКРЫТО"), 3.36, 0.45, -90, GOLD)
	ExtModels.metro_prop(self, "metro_map", Vector3(-5.92, 0.99, -23.96), PI / 2, 1.8)
	for z in [-26.53, -21.67]:
		ExtModels.fixture(self, "bench", Vector3(-5.67, 0, z), PI / 2)
		Geo.solid(self, Vector3(-5.67, 0.4, z), Vector3(0.55, 0.8, 1.72))
	for z in [-27.62, -24.15, -20.56]:
		Geo.cylinder(self, Vector3(0, 3.943, z), 0.039, 0.51, _brass)
		Geo.cylinder(self, Vector3(0, 3.671, z), 0.65, 0.1, _dark)
		Geo.cylinder(self, Vector3(0, 3.591, z), 0.54, 0.078, _bulbs[0])
		_lamp(Vector3(0, 3.16, z), GOLD, 1.91, 7.63, 0)
	_lamp(Vector3(3.23, 1.92, -24.26), MINT, 0.83, 4.64, 0)
	_lamp(Vector3(-4.75, 2.69, -24.19), Color("77baca"), 1.54, 5.25, 0)
	_lamp(Vector3(0, 2.5, -19.58), Color("db4c24"), 0.84, 4.71)
	# Стрелки остаются видны на аварийном питании.
	for z in [-28.4, -25.94, -22.3, -20.4]:
		for s in [-1, 1]:
			Geo.box(self, Vector3(s * 0.125, 0.009, z), Vector3(0.34, 0.006, 0.041), ProcTex.emissive(MINT, 0.46), false, Basis(Vector3.UP, s * 0.66))


func _escalators() -> void:
	var down := Basis(Vector3.RIGHT, atan(0.5))
	var span := Vector2(BOTTOM - TOP, DROP).length()
	var mid := Vector3(0, -DROP / 2, (TOP + BOTTOM) / 2)
	for x in [-2.0, 0.0, 2.0]:
		var origin: Vector3 = mid + Vector3.RIGHT * x
		Geo.box(self, origin + Vector3.UP * 0.292, Vector3(0.518, 1.161, span), _green, false, down)
		Geo.box(self, origin + Vector3.UP * 0.96, Vector3(0.55, 0.082, span), _brass, false, down)
		Geo.box(self, origin + Vector3.UP * 1.02, Vector3(0.484, 0.109, span), _dark, false, down)
		Geo.solid(self, origin + Vector3.UP * 0.56, Vector3(0.49, 1.67, span), down)
		if x:
			Geo.box(self, Vector3(x, -0.83, mid.z), Vector3(0.28, 9.79, BOTTOM - TOP), _level.m_tiles)
			for pos in [Vector3(x, 0, TOP - 0.18), Vector3(x, -DROP, BOTTOM + 0.18)]:
				Geo.box(self, pos + Vector3.UP * 1.564, Vector3(0.53, 3.126, 0.27), _green, false)
				Geo.box(self, pos + Vector3.UP * 1.17, Vector3(0.57, 0.051, 0.29), _brass, false)
	for pos in [Vector3(0, 0, TOP - 0.341), Vector3(0, -DROP, BOTTOM + 0.341)]:
		Geo.box(self, pos + Vector3.UP * 0.015, Vector3(3.55, 0.018, 0.676), _level.m_metal, false)
		Geo.box(self, pos + Vector3.UP * 0.027, Vector3(3.5, 0.006, 0.115), ProcTex.hazard(), false)
		Geo.box(self, pos + Vector3.UP * 0.498, Vector3(0.465, 0.97, 0.68), _green)
		Geo.box(self, pos + Vector3.UP * 0.975, Vector3(0.49, 0.085, 0.69), _brass, false)
	Geo.box(self, mid + Vector3.UP * 3.93, Vector3(4.26, 0.27, span + 0.055), _level.m_concrete, true, down)
	for side in [-1, 1]:
		# Сплошная наклонная коллизия несёт игрока. Ступени повторяются одной отрисовкой на полосу.
		var belt := Geo.solid(self, mid + Vector3.RIGHT * side - down.y * 0.112, Vector3(1.52, 0.224, span), down)
		_belts.append(belt)
		var sample := ExtModels.fixture(self, "tread")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sample.mesh
		sample.queue_free()
		mm.instance_count = 29
		var strip := MultiMeshInstance3D.new()
		strip.multimesh = mm
		add_child(strip)
		_steps.append(mm)
		_sign(Vector3(side, 2.48, TOP - 0.25), "↓" if side == 1 else "↑", 0.58, 0.38, 180, MINT)
	for i in 5:
		var pos := Vector3(0, 0, TOP) + Vector3(0, -0.5, 1) * (0.79 + 2.45 * i)
		Geo.cylinder(self, pos + Vector3.UP * 1.27, 0.049, 0.54, _brass)
		Geo.sphere(self, pos + Vector3.UP * 1.594, 0.161, _bulbs[0])
		_lamp(pos + Vector3.UP * 1.73, GOLD, 1.15, 4.76, 0)
	_move_steps()


func _move_steps() -> void:
	for i in 2:
		var side := i * 2 - 1
		var belt := _steps[i]
		for k in belt.instance_count:
			var along := (k - 0.5) * TREAD + fposmod(_phase * side, TREAD)
			var h := clampf(-along / 2, -DROP, 0.0)
			belt.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(side, h, TOP + along)))


func _platform() -> void:
	var y := -DROP
	AirEffects.emit(self, Vector3(-4.3, y + 3.69, -4.4), AirEffects.Mode.WATER)
	AirEffects.emit(self, Vector3(7.5, y + 0.13, -1.28), AirEffects.Mode.STEAM)
	var tile := _level.m_tiles
	Geo.box(self, Vector3(0, y - 0.16, -4.65), Vector3(25, 0.32, 6.3), _stone)
	Geo.box(self, Vector3(0, y + 4.48, -2.36), Vector3(25, 0.26, 10.87), _level.m_concrete)
	Geo.box(self, Vector3(0, y + 1.58, 2.97), Vector3(25, 5.7, 0.3), tile)
	Geo.box(self, Vector3(0, y + 1.67, 2.786), Vector3(25, 0.59, 0.11), _green, false)
	Geo.box(self, Vector3(0, y - 1.11, 0.65), Vector3(25, 0.3, 4.3), _level.m_ballast)
	for z in [-0.76, 0.76]:
		Geo.box(self, Vector3(0, y - 0.935, z), Vector3(25, 0.12, 0.09), _level.m_rail, false)
	for s in [-1, 1]:
		Geo.box(self, Vector3(s * 7.24, y + 2.2, -7.95), Vector3(10.52, 4.4, 0.3), tile)
		Geo.box(self, Vector3(s * 12.59, y + 2.2, -4.65), Vector3(0.2, 4.4, 6.3), tile)
		# Торцевые порталы не пересекают вагон даже при взгляде из салона.
		for height in [0.26, 2.85]:
			Geo.box(self, Vector3(s * 12.33, y + height, -4.65), Vector3(0.21, 0.11, 6.27), _green, false)
		Geo.box(self, Vector3(s * 12.1, y + 1.68, -1.69), Vector3(0.55, 3.55, 0.38), _green)
		Geo.box(self, Vector3(s * 12.49, y + 3.81, 0.61), Vector3(0.75, 1.31, 4.6), _dark, false)
		Geo.box(self, Vector3(s * 22.4, y + 1, 2.62), Vector3(20.1, 6, 0.38), _dark, false)
		Geo.box(self, Vector3(s * 22.4, y + 1, -1.98), Vector3(20.1, 6, 0.38), _dark, false)
		Geo.box(self, Vector3(s * 22.4, y - 1.11, 0), Vector3(20.1, 0.3, 4.2), _level.m_ballast, false)
		_sign(Vector3(s * 8.15, y + 1.71, 2.714), tr("ПРОЛЕТАРСКАЯ"), 4.76, 0.57)
		_sign(Vector3(s * 7.82, y + 1.77, -7.71), tr("ПОСАДКА    /    02"), 3.73, 0.36, 0)
		ExtModels.fixture(self, "bench", Vector3(s * 7.78, y, -7.5))
		Geo.solid(self, Vector3(s * 7.78, y + 0.38, -7.5), Vector3(1.7, 0.76, 0.55))
		_lamp(Vector3(s * 9.63, y + 2.2, 1.62), Color("df4021"), 1.45, 7.2)
		Geo.sphere(self, Vector3(s * 10.91, y + 2.15, 2.41), 0.091, ProcTex.emissive(Color("ff4e21")))
	for side in [-1, 1]:
		var place := Vector3(side * 3.53, y, -7.64)
		Geo.box(self, place + Vector3.UP * 1.66, Vector3(1.43, 1.05, 0.061), _green, false)
		var heading := Geo.label(self, place + Vector3(0, 1.848, 0.04), tr("ПУТЬ 02"), 0, 58, GOLD, false, 0.0037)
		heading.font = HudWidgets.oswald(600)
		var warning := Geo.label(self, place + Vector3(0, 1.437, 0.04), tr("ДВИЖЕНИЕ ЗАКРЫТО\n27 ЛЕТ"), 0, 42, WHITE, false, 0.003)
		warning.font = HudWidgets.oswald(500)
		Geo.fit_label(warning, 1.34)
		Geo.box(self, place + Vector3(0, 1.66, 0.04), Vector3(1.28, 0.022, 0.018), _brass, false)
	Geo.box(self, Vector3(0, y + 3.72, -7.95), Vector3(4, 1.42, 0.31), _green)
	_sign(Vector3(0, y + 3.34, BOTTOM + 0.08), tr("ВЕСТИБЮЛЬ    ↑"), 3.49, 0.49, 0, MINT)
	for x in [-10, -5, 0, 5, 10]:
		var run := 9.91 if x == 0 else 10.49
		var z := -2.14 if x == 0 else -2.43
		Geo.box(self, Vector3(x, y + 4.09, z), Vector3(0.26, 0.52, run), _green, false)
		Geo.box(self, Vector3(x, y + 3.83, z), Vector3(0.37, 0.066, run), _brass, false)
		Geo.box(self, Vector3(x, y + 3.684, -4.07), Vector3(2.25, 0.161, 0.36), _dark, false)
		Geo.box(self, Vector3(x, y + 3.584, -4.07), Vector3(2.14, 0.06, 0.263), _bulbs[1], false)
		_lamp(Vector3(x, y + 3.16, -4.07), Color("afe6e5"), 2.06, 6.95, 1)
	for x in [-5.24, 0, 5.24]:
		_lamp(Vector3(x, y + 2.23, 1.57), Color("668ea3"), 0.84, 5.56, 1)
	Geo.box(self, Vector3(0, y + 0.005, -1.92), Vector3(25, 0.01, 0.227), ProcTex.hazard(), false)
	Geo.box(self, Vector3(0, y + 0.008, -2.19), Vector3(25, 0.008, 0.044), ProcTex.emissive(GOLD, 0.53), false)
	_sign(Vector3(-0.2, y + 2.9, -3.04), tr("02     ПОСЛЕДНИЙ СОСТАВ"), 4.11, 0.49, 180, GOLD)
	for x in [-1.97, 1.52]:
		Geo.cylinder(self, Vector3(x, y + 3.51, -3.04), 0.022, 1.01, _dark)
	_lamp(Vector3(0, y + 1.36, -6.82), GOLD, 0.74, 4.48)


func _physics_process(delta: float) -> void:
	if _blackout != _level.blackout:
		_blackout = _level.blackout
		for i in 2:
			set_lights(i, circuits[i])
	var active := _level.power_on and not _blackout
	reverse_left = maxf(0.0, reverse_left - delta)
	var direction := -1.0 if reverse_left > 0 else 1.0
	if _moving != active or direction != _direction:
		_direction = direction
		_moving = active
		for i in 2:
			_belts[i].constant_linear_velocity = Vector3(0, -0.5, 1) * (i * 2 - 1) * SPEED * _direction if active else Vector3.ZERO
	if _moving:
		_phase = fposmod(_phase + SPEED * delta * _direction, TREAD)
		if _level._near_camera(to_global(Vector3(0, -DROP / 2, -13.4))):
			_move_steps()
