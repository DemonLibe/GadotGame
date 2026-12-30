class_name ChannelRoom
extends Node3D
## Декорации и точки взаимодействия одной комнаты. При переходе выгружаются вместе.

signal used(action: String)

class Point extends StaticBody3D:
	var action: String
	var hint: String

	func get_prompt(_p) -> String:
		return "[E]  " + hint

	func interact(_p) -> void:
		get_parent().used.emit(action)


var points := {}
var door: Node3D
var mask: MeshInstance3D
var fan: MeshInstance3D
var barrier: StaticBody3D
var pool: MeshInstance3D
var swimmer: MeshInstance3D
var _switches := {}
var train: NightTrain
var flat: Apartment
var _iron := ProcTex.kit("metal_dark")
var _red := ProcTex.flat(Color("a33424"))
var _gold := ProcTex.flat(Color("deb761"))
var _steel := ProcTex.kit("metal_green")
var _axis := Basis(Vector3.RIGHT, PI / 2)


func build(index: int) -> Vector3:
	match index:
		0:
			_depot()
			return Vector3(0, 0.02, 13)
		1:
			_shelter()
			return Vector3(0, 0.02, 6.1)
		2:
			_flood()
			return Vector3(0, 0.02, 10)
		3:
			_duct()
			return Vector3(0, 0.02, 7)
		4:
			_station()
			return Vector3(3.6, 0.02, -8.6)
		_:
			flat = Apartment.new()
			add_child(flat)
			flat.worker.visible = false
			flat.set_home(false)
			_point("knock", tr("Постучать в дверь № 48"), Vector3(0, 1.08, -4.77), Vector3(1.09, 2.16, 0.1))
			return Vector3(1.52, 0.02, 3.8)


func _point(id: String, hint: String, pos: Vector3, size: Vector3) -> void:
	var p := Point.new()
	p.action = id
	p.hint = hint
	p.position = pos
	p.collision_layer = 2
	p.collision_mask = 0
	Geo.collider_box(p, size)
	add_child(p)
	points[id] = p


func consume(id: String) -> void:
	if _switches.has(id):
		var lever: Array = _switches[id]
		lever[0].material_override = ProcTex.emissive(Color("58ffd2"), 2.4)
		create_tween().tween_property(lever[1], "position:y", lever[1].position.y - 0.133, 0.18)
	points[id].collision_layer = 0
	points[id].queue_free()
	points.erase(id)


func _hall(w: float, z: float, h: float, floor_mat: String, wall: String) -> void:
	var ground: StandardMaterial3D
	if floor_mat == "slabs":
		# В депо большие бетонные плиты со швами через 2,5 метра.
		ground = ProcTex.granite().duplicate()
		ground.uv1_scale = Vector3.ONE * 0.1
		ground.roughness = 0.9
		ground.albedo_color = Color("9a958d")
	else:
		ground = ProcTex.kit(floor_mat)
	Geo.box(self, Vector3(0, -0.13, 0), Vector3(w * 2, 0.26, z * 2), ground)
	Geo.box(self, Vector3(0, h + 0.1, 0), Vector3(w * 2, 0.2, z * 2), ProcTex.kit("ceiling_panels"))
	for side in [-1, 1]:
		Geo.box(self, Vector3((w + 0.1) * side, h / 2, 0), Vector3(0.2, h, 2 * z), ProcTex.kit(wall))
		Geo.box(self, Vector3(0, h / 2, (z + 0.1) * side), Vector3(2 * w + 0.4, h, 0.2), ProcTex.kit(wall))
		Geo.cylinder(self, Vector3(side * (minf(w, 3.0) - 0.16), h - 0.15, 0), 0.082, z * 2, _iron, _axis)


func _lamp(pos: Vector3, color: String, reach: float, energy: float, cast := false) -> void:
	var length := clampf(reach * 0.14, 0.36, 1.6)
	Geo.box(self, pos, Vector3(length + 0.12, 0.086, 0.31), _iron, false)
	Geo.box(self, pos - Vector3.UP * 0.063, Vector3(length, 0.058, 0.216), ProcTex.emissive(Color(color), 2.6), false)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(color)
	lamp.position = pos - Vector3.UP * 0.24
	lamp.omni_range = reach
	lamp.light_energy = energy
	if cast:
		lamp.add_to_group("detail_shadow")
		lamp.shadow_enabled = int(Settings.get_value("quality")) >= 2
	add_child(lamp)


func _sign(at: Vector3, width: float, text: String, yaw := 0.0) -> void:
	var board := Geo.box(self, at, Vector3(width, 0.395, 0.055), ProcTex.flat(Color("142224")), false, Basis(Vector3.UP, yaw))
	var lettering := Geo.label(board, Vector3(0, 0, 0.032), text, 0, 52, Color("ffe299"), false, 0.0048)
	lettering.font = HudWidgets.oswald(600)
	Geo.fit_label(lettering, width - 0.089)


static func poster(parent: Node3D, at: Vector3, yaw: float, slogan: String) -> void:
	var cream := ProcTex.flat(Color("e5cf99"))
	var ink := ProcTex.flat(Color("952c21"))
	var paper := Geo.box(parent, at, Vector3(0.974, 1.48, 0.017), cream, false, Basis(Vector3.UP, yaw))
	Geo.box(paper, Vector3(0, 0.149, 0.013), Vector3(0.918, 1.116, 0.006), ink, false)
	var axis := Basis(Vector3.RIGHT, PI / 2)
	Geo.cylinder(paper, Vector3(0, 0.177, 0.022), 0.363, 0.008, cream, axis)
	for s in [-1, 1]:
		Geo.box(paper, Vector3(s * 0.181, 0.164, 0.029), Vector3(0.094, 0.433, 0.009), ink, false, Basis(Vector3.BACK, -s * 0.32))
		Geo.box(paper, Vector3(s * 0.07, 0.224, 0.035), Vector3(0.083, 0.293, 0.008), ink, false, Basis(Vector3.BACK, s * 0.518))
		Geo.box(paper, Vector3(s * 0.231, -0.037, 0.032), Vector3(0.209, 0.074, 0.009), ink, false)
	var label := Geo.label(paper, Vector3(0, -0.563, 0.02), slogan, 0, 56, Color("671c12"), true, 0.003)
	label.font = HudWidgets.oswald(700)
	Geo.fit_label(label, 0.867)


func _exit_door(back: float, title: String) -> void:
	_sign(Vector3(0, 2.58, back + 0.22), 2.47, title)
	Geo.box(self, Vector3(0, 1.14, back + 0.044), Vector3(1.43, 2.28, 0.089), ProcTex.flat(Color("050505")), false)
	for side in [-1, 1]:
		Geo.box(self, Vector3(side * 0.724, 1.15, back + 0.176), Vector3(0.11, 2.3, 0.283), _iron, false)
	door = Node3D.new()
	add_child(door)
	door.position = Vector3(0.66, 0, back + 0.19)
	Geo.box(door, Vector3(-0.66, 1.129, 0), Vector3(1.32, 2.26, 0.12), _steel, false)
	for y in [0.26, 1.97]:
		Geo.box(door, Vector3(-0.66, y, 0.064), Vector3(1.29, 0.064, 0.019), _iron, false)
	Geo.box(door, Vector3(-1.165, 1.09, 0.109), Vector3(0.214, 0.06, 0.122), _gold, false)
	_point("door", tr("Потянуть за ручку"), Vector3(0, 1.13, back + 0.31), Vector3(1.4, 2.26, 0.19))


func _lever(id: String, prompt: String, at: Vector3) -> void:
	Geo.box(self, at, Vector3(0.416, 0.578, 0.178), _iron, false)
	var light := Geo.box(self, at + Vector3.UP * 0.19 + Vector3.BACK * 0.096, Vector3(0.24, 0.064, 0.018), ProcTex.emissive(Color("ff5927"), 3), false)
	Geo.box(self, at + Vector3.BACK * 0.149, Vector3(0.086, 0.24, 0.111), _gold, false)
	var handle := Geo.box(self, at + Vector3.BACK * 0.224 + Vector3.UP * 0.07, Vector3(0.322, 0.084, 0.077), _red, false)
	_switches[id] = [light, handle]
	_point(id, prompt, at + Vector3.BACK * 0.163, Vector3(0.56, 0.76, 0.351))


func _depot() -> void:
	_hall(32, 15, 6.3, "slabs", "brick_soot")
	for side in [-1, 1]:
		Geo.solid(self, Vector3(side * 17.15, 1.96, 0), Vector3(29.85, 3.94, 30))
		Geo.box(self, Vector3(side * 1.94, 0.009, 0), Vector3(0.142, 0.015, 30), _gold, false)
		for j in 6:
			var z := j * 4.68 - 11.7
			for i in 2:
				# Из прохода виден закрытый торец. На карты теней проецируем
				# только корпус, без сидений и поручней внутри всех 24 вагонов.
				var pos := Vector3(side * (9.77 + i * 14.77), 0.95, z)
				var car := ExtModels.fixture(self, "night_car", pos, PI if side < 0 else 0.0, 49)
				car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if i == 1:
					car.lod_bias = 0.5
				var hull := Geo.box(self, pos + Vector3.UP * 1.19, Vector3(14.4, 3.02, 2.77), _iron, false)
				hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			for offset in [-0.75, 0.75]:
				Geo.box(self, Vector3(side * 17.2, 0.064, z + offset), Vector3(29, 0.12, 0.115), _iron, false)
			Geo.box(self, Vector3(side * 2.35, 3.14, z + 1.97), Vector3(0.211, 6.28, 0.31), _steel, false)
			_sign(Vector3(side * 2.34, 3.3, z + 2.17), 0.771, "%02d" % (j * 2 + 2 if side > 0 else j * 2 + 1))
			if side == 1:
				Geo.box(self, Vector3(0, 5.92, z), Vector3(64, 0.42, 0.31), _iron, false)
			_lamp(Vector3(side * 7.9, 5.37, z), "94c6d9", 8, 3.2)
	for z in [-12, -4, 4, 12]:
		_lamp(Vector3(0, 4.14, z), "f6bf7d", 8.6, 3.2, z == -4)
		Geo.box(self, Vector3(0, 4.28, z), Vector3(4.7, 0.17, 0.17), _iron, false)
	AirEffects.emit(self, Vector3(-2, 0.3, -1), AirEffects.Mode.STEAM)
	Geo.box(self, Vector3(1.49, 0.93, -6.8), Vector3(0.88, 1.86, 0.61), _steel)
	_sign(Vector3(1.49, 2.1, -6.8), 1.2, tr("08   /   ПИТАНИЕ"))
	_lever("power", tr("Подать питание на путь 08"), Vector3(1.49, 1.31, -6.41))
	_lamp(Vector3(1.45, 2.52, -6.29), "ff783b", 4, 2.25)
	_exit_door(-15, tr("УБЕЖИЩЕ   48"))


func _shelter() -> void:
	_hall(4, 7, 3.23, "linoleum", "paint_wall")
	for side in [-1, 1]:
		Geo.box(self, Vector3(side * 3.976, 0.631, 0), Vector3(0.048, 1.26, 14), _steel, false)
		Geo.box(self, Vector3(side * 3.955, 1.265, 0), Vector3(0.038, 0.083, 14), _red, false)
		for z in [0.1, 2.65, 5.2]:
			var at := Vector3(side * 2.94, 0, z)
			ExtModels.fixture(self, "shelter_cot", at)
			Geo.solid(self, at + Vector3.UP * 0.81, Vector3(0.93, 1.62, 2.11))
			ExtModels.fixture(self, "respirator", Vector3(side * 2.12, 0.02, z), side * 0.4)
		for z in [-5.64, -3.44]:
			var at := Vector3(side * 3.47, 0, z)
			ExtModels.fixture(self, "archive_shelf", at, -side * PI / 2)
			Geo.solid(self, at + Vector3.UP, Vector3(0.66, 2, 2))
		poster(self, Vector3(side * 2.06, 1.67, -6.968), 0, tr("ГОТОВ К ОБОРОНЕ") if side > 0 else tr("БЕРЕГИ МЕТРО"))
	Geo.box(self, Vector3(0, 0.447, -2.36), Vector3(2.91, 0.894, 0.911), ProcTex.kit("wood"))
	Geo.box(self, Vector3(-0.66, 0.917, -2.23), Vector3(0.58, 0.033, 0.431), ProcTex.kit("paper"), false)
	Geo.label(self, Vector3(-0.66, 0.94, -2.23), tr("ЭВАКУАЦИЯ\n№ 48"), 0, 40, Color("5d1b14"), true, 0.0016).rotation.x = -PI / 2
	_point("list", tr("Прочесть список эвакуированных"), Vector3(-0.66, 1.08, -2.2), Vector3(1.07, 0.39, 0.68))
	mask = ExtModels.fixture(self, "respirator", Vector3(0.68, 0.9, -2.18), -0.2)
	_point("mask", tr("Надеть противогаз"), Vector3(0.68, 1.11, -2.2), Vector3(0.87, 0.49, 0.66))
	_lamp(Vector3(0, 2.82, -2.16), "ffbf63", 5.2, 2.8, true)
	_lamp(Vector3(0, 2.79, 4), "a2cfce", 6.4, 2.26)
	_lamp(Vector3(0, 2.88, -5.7), "ff8752", 4.1, 1.5)
	_exit_door(-7, tr("ВЫХОД   /   ШЛЮЗ"))


func _flood() -> void:
	_hall(5, 12, 4.55, "concrete_wet", "tile_green")
	for side in [-1, 1]:
		for j in 5:
			var at := Vector3(2.46 * side, 2.25, 8.5 - 4.25 * j)
			Geo.box(self, at, Vector3(0.89, 4.5, 0.89), ProcTex.tiles())
			for y in [1.01, 3.87]:
				Geo.box(self, Vector3(at.x, y, at.z), Vector3(0.941, 0.154, 0.941), _steel, false)
		Geo.box(self, Vector3(side * 2.46, 4.28, 0), Vector3(1.21, 0.52, 24), _iron, false)
		AirEffects.emit(self, Vector3(side * 1.2, 4.39, side * 3.2), AirEffects.Mode.WATER)
	for z in [-9.7, -2.1, 5.3]:
		_lamp(Vector3(0, 3.66, z), "70c9d2", 8.5, 3.25, z < -9)
	_sign(Vector3(0, 3.28, 0), 3.49, tr("←   НАСОСНАЯ   02"))
	_lever("pump", tr("Включить откачку"), Vector3(-2.46, 1.42, 0.54))
	_lamp(Vector3(-2.45, 2.48, 0.75), "ff5836", 3.9, 2.41)
	pool = MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(10, 24)
	surface.subdivide_width = 72
	surface.subdivide_depth = 152
	pool.mesh = surface
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.material_override = ShaderMaterial.new()
	pool.material_override.shader = preload("res://scripts/channel/water.gdshader")
	pool.position.y = 0.87
	add_child(pool)
	swimmer = Geo.sphere(self, Vector3.ZERO, 0.34, ProcTex.flat(Color("060b11")))
	swimmer.scale = Vector3(1.94, 0.87, 0.87)
	_exit_door(-12, tr("ВЕНТИЛЯЦИЯ"))


func _duct() -> void:
	_hall(0.78, 8, 1.39, "metal_grate", "metal_dark")
	Geo.box(self, Vector3(0, -0.12, 0), Vector3(1.56, 0.04, 16), _iron, false)
	for z in range(-7, 8, 2):
		for side in [-1, 1]:
			Geo.box(self, Vector3(side * 0.759, 0.687, z), Vector3(0.052, 1.372, 0.071), _steel, false)
		Geo.box(self, Vector3(0, 1.348, z), Vector3(1.54, 0.076, 0.071), _steel, false)
	_lamp(Vector3(0, 1.31, 5.75), "adc8bd", 3.22, 0.79)
	_lamp(Vector3(0, 1.34, 0.82), "ff5727", 4.46, 1.58, true)
	_lamp(Vector3(0, 1.31, -6.26), "f4d38b", 4.6, 0.83)
	fan = ExtModels.fixture(self, "impeller", Vector3(0, 0.685, -0.86))
	fan.scale = Vector3.ONE * 1.29
	barrier = Geo.solid(self, fan.position, Vector3(1.55, 1.37, 0.31))
	_lever("stop", tr("Отключить и поднять решётку"), Vector3(0.539, 0.712, -0.58))
	AirEffects.emit(self, Vector3(-0.73, 0.17, -4.55), AirEffects.Mode.STEAM)
	_sign(Vector3(0, 0.83, -7.84), 1.25, tr("ПУТЬ   01"))
	_point("hatch", tr("Спуститься на платформу"), Vector3(0, 0.7, -7.7), Vector3(1.49, 1.36, 0.24))


func _station() -> void:
	# Пол платформы доходит до края, колея уходит за порталы с обеих сторон.
	var tile := ProcTex.tiles()
	var trim := ProcTex.kit("tile_green", Color("9ab7ab"))
	var stone := ProcTex.kit("concrete_wet")
	Geo.box(self, Vector3(0, -0.48, -5.79), Vector3(26, 0.96, 8.42), ProcTex.granite())
	Geo.box(self, Vector3(0, 5.28, -3.64), Vector3(26, 0.2, 12.72), ProcTex.kit("ceiling_panels"))
	Geo.box(self, Vector3(0, 2.59, -10.1), Vector3(26.4, 5.18, 0.2), tile)
	Geo.box(self, Vector3(0, 2.13, 2.72), Vector3(76, 6.1, 0.2), tile)
	Geo.box(self, Vector3(0, -1.02, 0), Vector3(76, 0.2, 5.4), stone)
	# Керамический цоколь и фриз идут непрерывно через углы станции.
	for y in [0.375, 3.875]:
		var h := 0.75 if y < 1.0 else 0.25
		Geo.box(self, Vector3(0, y, -9.994), Vector3(26, h, 0.012), trim, false)
		Geo.box(self, Vector3(0, y, 2.614), Vector3(26, h, 0.012), trim, false)
		for side in [-1, 1]:
			Geo.box(self, Vector3(side * 12.994, y, -6.17), Vector3(0.012, h, 7.86), trim, false)
	# До открытия створок проём держат коллайдеры поезда.
	Geo.solid(self, Vector3(0, -0.12, 0), Vector3(26, 0.24, 3.2))
	for s in [-1, 1]:
		Geo.box(self, Vector3(s * 13.1, 2.59, -6.17), Vector3(0.2, 5.18, 7.86), tile)
		Geo.box(self, Vector3(s * 13.1, 4.29, 0.19), Vector3(0.2, 1.78, 4.86), stone)
		Geo.box(self, Vector3(25.5 * s, 1.2, -2.34), Vector3(25, 4.4, 0.2), stone, false)
		Geo.box(self, Vector3(25.5 * s, 3.5, 0), Vector3(25, 0.2, 5.4), stone, false)
		Geo.box(self, Vector3(0, -0.69, s * 0.76), Vector3(76, 0.14, 0.093), _steel, false)
	for x in range(-23, 24):
		Geo.box(self, Vector3(0.8 * x, -0.84, 0), Vector3(0.22, 0.16, 2.7), _iron, false)
	Geo.solid(self, Vector3(0, 1.55, 1.69), Vector3(26, 3.14, 0.18))
	for s in [-1, 1]:
		Geo.solid(self, Vector3(s * 10.15, 1.53, 0), Vector3(5.96, 3.1, 3.11))
	for x in range(-10, 11, 4):
		Geo.box(self, Vector3(x, 2.59, -6.48), Vector3(0.77, 5.18, 0.77), ProcTex.kit("tile_green"))
		for y in [0.22, 4.87]:
			Geo.box(self, Vector3(x, y, -6.48), Vector3(1.04, 0.43, 1.04), _gold, false)
		_lamp(Vector3(x, 4.56, -4.67), "ffefbc", 7.8, 2.52, x == 2)
		poster(self, Vector3(x + 1.66, 1.67, -9.98), 0, tr("СЛАВА ТРУДУ") if (x - 2) % 8 == 0 else tr("МИР — ДЕТЯМ"))
	Geo.box(self, Vector3(0, 0.015, -1.98), Vector3(26, 0.019, 0.17), _gold, false)
	Geo.box(self, Vector3(0, 4.12, -2.31), Vector3(26, 0.22, 0.18), _steel, false)
	_sign(Vector3(0, 3.45, -2.31), 5.24, tr("П Р О Л Е Т А Р С К А Я"), PI)
	for s in [-1, 1]:
		_sign(Vector3(s * 5, 3.58, -2.31), 3.05, "07.11.1986     05:48", PI)
		for x in [1.36, 5.47, 7.77]:
			ExtModels.fixture(self, "bench", Vector3(s * x, 0, -3.86), PI)
			Geo.solid(self, Vector3(s * x, 0.44, -3.86), Vector3(1.7, 0.88, 0.62))
			ExtModels.fixture(self, "passenger_coat" if x < 5 else "passenger_hat", Vector3(s * x, 0, -3.86), PI)
	train = NightTrain.new()
	add_child(train)
	train.setup(0.0)
	train.reset()
	train.request()


static func caption(ui: CanvasLayer, row: float, size: int, color := Color("fff3db")) -> Label:
	var label := Label.new()
	label.anchor_top = row
	label.anchor_bottom = row
	label.anchor_left = .065
	label.anchor_right = .935
	label.offset_top = -27
	label.offset_bottom = 27
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", HudWidgets.oswald(500))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 5)
	ui.add_child(label)
	return label
