class_name DutyPost
extends Node3D
## Пост у люка. Локальный ноль в центре крышки, дальняя стена по -Z.
## Показания табло читаются из тех же объектов, которыми управляет игрок.

signal selected(channel: int)


class Terminal extends StaticBody3D:
	var channel := 0

	func get_prompt(_player) -> String:
		return tr("E — пульт дежурного") if channel == 0 else tr("E — смотреть камеры")

	func interact(_player) -> void:
		get_parent().selected.emit(channel)


const IVORY := Color("f6e1aa")
const AMBER := Color("ffbf52")
const LAMP_BLUE := Color("92dce2")

const StepSheet := preload("res://scripts/props/step_sheet.gd")

var sheet: StepSheet
var _cups := Node3D.new()
var _tea := Node3D.new()
var _steam: CPUParticles3D
var _pencil := Node3D.new()
var chair := Node3D.new()
var _level: Level
var _hatch: Hatch
var _power := ProcTex.emissive(Color.WHITE)
var _lid := ProcTex.emissive(Color.WHITE)
var _last_state := -1


func setup(level: Level, hatch: Hatch) -> void:
	_level = level
	_hatch = hatch
	position = Vector3(Level.SHAFT_X, Level.ROOM_Y, Level.SHAFT_Z)
	_console()
	_orders()
	_camera_table()
	_terminal(Vector3(-0.49, 1.35, -3.14), Vector3(3.21, 2.45, 0.97), 0)
	_terminal(Vector3(-3.09, 1.04, -0.218), Vector3(0.53, 0.454, 0.67), 2)
	_update_panel()


func _terminal(pos: Vector3, size: Vector3, channel: int) -> void:
	var button := Terminal.new()
	button.collision_layer = 2
	button.collision_mask = 0
	button.channel = channel
	button.position = pos
	Geo.collider_box(button, size)
	add_child(button)


static func _text(parent: Node3D, at: Vector3, caption: String, height: float, width: float, tint := IVORY) -> Label3D:
	var text := Geo.label(parent, at, caption, 0, 64, tint, false, height / 64.0)
	text.font = HudWidgets.oswald(600)
	Geo.fit_label(text, width)
	return text


func _console() -> void:
	var base := Vector3(-0.49, 0, -3.49)
	var diagram := ExtModels.fixture(self, "route_panel", base)
	ExtModels.fixture(self, "dispatch", base)
	Geo.solid(self, base + Vector3(0, 0.43, 0.46), Vector3(3.30, 0.86, 0.89))
	_text(diagram, Vector3(-1.48, 2.36, 0.267), "08", 0.229, 0.31, AMBER)
	_text(diagram, Vector3(0.199, 2.36, 0.267), tr("ПРОЛЕТАРСКАЯ"), 0.291, 2.63)
	var captions := [tr("ШАХТА № 3"), "08", tr("ПК %d") % 1, tr("ПК %d") % 2, tr("ТОННЕЛЬ")]
	var yellow := ProcTex.emissive(AMBER, 2.6)
	var inactive := ProcTex.flat(Color("56372b"))
	var axis := Basis(Vector3.RIGHT, PI / 2)
	for i in 5:
		var x: float = [-1.29, -0.62, 0.0, 0.62, 1.29][i]
		_text(diagram, Vector3(x, 1.937, 0.245), captions[i], 0.094, 0.471)
		Geo.cylinder(diagram, Vector3(x, 1.75, 0.274), 0.032, 0.012, _lid if i == 0 else _power, axis)
		Geo.cylinder(diagram, Vector3(x, 1.51, 0.274), 0.032, 0.012, yellow if i < 2 else inactive, axis)
	_text(diagram, Vector3(-0.98, 1.255, 0.242), tr("ПОСТ ДЕЖУРНОГО"), 0.115, 1.05, AMBER)
	_text(diagram, Vector3(0.91, 1.386, 0.242), tr("СТАРАЯ ЛИНИЯ"), 0.075, 0.74, AMBER)
	Geo.cylinder(diagram, Vector3(1.232, 1.26, 0.26), 0.033, 0.02, ProcTex.emissive(Color("fb4521")), axis)
	var controls := [tr("ЛЮК"), tr("ПИТАНИЕ"), tr("СВЯЗЬ")]
	for i in 3:
		var x := (i - 1) * 0.67
		_text(diagram, Vector3(x - 0.052, 0.95, 0.482), controls[i], 0.067, 0.399)
		var status: Material = [_lid, _power, yellow][i]
		Geo.sphere(diagram, Vector3(x + 0.21, 0.95, 0.481), 0.028, status)
	var casing := ProcTex.flat(Color("2d3536"), 0.53, 0.35)
	Geo.box(diagram, Vector3(0, 2.665, 0.356), Vector3(2.58, 0.071, 0.232), casing, false)
	Geo.cylinder(diagram, Vector3(0, 2.61, 0.40), 0.025, 2.43, ProcTex.emissive(LAMP_BLUE, 2.0), Basis(Vector3.FORWARD, PI / 2))
	_accent(base + Vector3(0, 1.78, 1.34), Color("aae4e5"), 1.99, 4.12)
	# Стул выдвинут к краю, вдоль ограждения можно пройти.
	add_child(chair)
	chair.position = Vector3(-1.85, 0, -2.132)
	ExtModels.fixture(chair, "operator_chair", Vector3.ZERO, -2.51)
	Geo.solid(chair, Vector3.UP * 0.41, Vector3(0.51, 0.82, 0.5), Basis(Vector3.UP, -2.51))


func _orders() -> void:
	var board := ExtModels.fixture(self, "orders", Vector3(2.19, 1.551, -3.48))
	_text(board, Vector3(0, 0.305, 0.095), tr("ПРИКАЗЫ ПО СТАНЦИИ"), 0.089, 1.21)
	_accent(Vector3(2.04, 1.82, -2.52), Color("ffcb83"), 0.53, 2.81)
	var locker := ExtModels.fixture(self, "locker", Vector3(-2.872, 0, -3.178), 0.0)
	Geo.solid(locker, Vector3(0, 0.95, 0), Vector3(0.50, 1.90, 0.54))
	_text(locker, Vector3(0, 1.473, 0.276), "07", 0.057, 0.102)
	# Настенная схема рядом с журналом. Для стола и двери не нужны новые проходы.
	ProcTex.kit_model(self, "common/line_scheme_board", Vector3(3.48, 1.53, -1.60), -PI / 2, false)
	var plaque := Geo.box(self, Vector3(3.47, 2.018, -1.6), Vector3(1.19, 0.203, 0.035), ProcTex.flat(Color("243638")), false)
	plaque.rotation.y = -PI / 2
	_text(plaque, Vector3(0, 0, 0.022), tr("ЖУРНАЛ СМЕН"), 0.119, 1.08)
	var exit_sign := Geo.box(self, Vector3(-2, 2.35, 3.434), Vector3(0.83, 0.246, 0.07), ProcTex.flat(Color("284a3c")), false)
	exit_sign.rotation.y = PI
	_text(exit_sign, Vector3(0, 0, 0.038), tr("ВЫХОД"), 0.147, 0.7, Color("b5f6c6"))
	var notice := Geo.box(self, Vector3(-0.253, 1.731, 3.456), Vector3(1.442, 0.392, 0.028), ProcTex.flat(Color("dbc898")), false)
	notice.rotation.y = PI
	var reminder := _text(notice, Vector3(0, 0, 0.021), tr("ШАХТА № 3 — ГЛУБИНА 40 М\nСПУСК ТОЛЬКО ПО ЛЕСТНИЦЕ"), 0.096, 1.34, Color("4a241b"))
	reminder.shaded = true
	ExtModels.fixture(self, "switchboard", Vector3(1.44, 0, 3.49), PI)
	_accent(Vector3(-2.038, 2.25, 2.693), Color("a1d9bf"), 0.64, 3.25)


func _camera_table() -> void:
	var wood := ProcTex.flat(Color("6a422c"), 0.8)
	var steel := ProcTex.flat(Color("384444"), 0.55, 0.55)
	var body := ProcTex.flat(Color("ada693"), 0.78)
	var desk := Node3D.new()
	add_child(desk)
	desk.position = Vector3(-3.10, 0, 0.01)
	desk.rotation.y = PI / 2
	Geo.box(desk, Vector3(0, 0.71, 0), Vector3(1.31, 0.06, 0.693), wood)
	for x in [-0.56, 0.56]:
		for z in [-0.297, 0.297]:
			Geo.box(desk, Vector3(x, 0.34, z), Vector3(0.05, 0.68, 0.05), steel, false)
	Geo.solid(desk, Vector3(0, 0.34, 0), Vector3(1.20, 0.68, 0.59))
	Geo.box(desk, Vector3(0.218, 0.783, -0.02), Vector3(0.409, 0.085, 0.36), steel, false)
	Geo.box(desk, Vector3(0.218, 1.031, -0.012), Vector3(0.63, 0.426, 0.478), body)
	Geo.box(desk, Vector3(0.174, 1.04, 0.23), Vector3(0.496, 0.357, 0.013), steel, false)
	Geo.box(desk, Vector3(0.174, 1.04, 0.24), Vector3(0.447, 0.309, 0.009), ProcTex.emissive(Color("316457"), 0.75), false)
	for y in [0.96, 1.032]:
		Geo.cylinder(desk, Vector3(0.472, y, 0.24), 0.028, 0.042, steel, Basis(Vector3.RIGHT, PI / 2))
	for i in 5:
		Geo.box(desk, Vector3(0.47, 1.102 + i * 0.019, 0.229), Vector3(0.062, 0.007, 0.007), steel, false)
	desk.add_child(_cups)
	_cup(_cups,Vector3(-.356,.741,.141),Color("ccbc90"))
	_cups.add_child(_tea)
	_cup(_tea,Vector3(-.44,.741,-.13),Color("86b9ab"))
	_steam = AirEffects.emit(_tea,Vector3(-.44,.871,-.13),AirEffects.Mode.STEAM)
	(_steam.mesh as QuadMesh).size = Vector2(.091,.124)
	_steam.gravity = Vector3(.01,.09,0)
	_steam.direction = Vector3.UP
	_steam.initial_velocity_min = .064
	_steam.initial_velocity_max = .11
	_cups.add_child(_pencil)
	_pencil.position = Vector3(-.235,.748,.11)
	Geo.cylinder(_pencil,Vector3.ZERO,.008,.191,ProcTex.flat(Color("204c9c")),Basis(Vector3.RIGHT,PI*.5))
	Geo.cylinder(_pencil,Vector3(0,0,.101),.005,.014,ProcTex.flat(Color("e7c894")),Basis(Vector3.RIGHT,PI*.5))
	_text(desk, Vector3(0.174, 1.04, 0.25), tr("КАМЕРА 3 — ПУТЬ 02\nВИДЕОНАБЛЮДЕНИЕ"), 0.041, 0.404, Color("a6ffcb"))
	_accent(Vector3(-2.56, 1.025, -0.138), Color("87e4c4"), 0.46, 1.93)


func _cup(parent: Node3D, at: Vector3, tint: Color) -> void:
	var enamel := ProcTex.flat(tint,.28)
	Geo.cylinder(parent,at+Vector3.UP*.057,.064,.113,enamel)
	Geo.cylinder(parent,at+Vector3.UP*.115,.065,.006,ProcTex.flat(Color("303839")))
	Geo.cylinder(parent,at+Vector3.UP*.119,.059,.003,ProcTex.flat(Color("48210e"),.13))
	for y in [.033,.091]:
		Geo.box(parent,at+Vector3(.079,y,0),Vector3(.041,.013,.017),enamel,false)
	Geo.box(parent,at+Vector3(.097,.062,0),Vector3(.013,.061,.017),enamel,false)


func tea_position() -> Vector3:
	return _tea.to_global(Vector3(-.44,.874,-.13))


func hang_sheet(day: int) -> void:
	sheet = StepSheet.new()
	sheet.shift = day
	sheet.marks = Game.path_marks
	sheet.position = Vector3(3.43,1.51,-.14)
	sheet.rotation.y = -PI / 2
	add_child(sheet)


func shift(day: int) -> void:
	_pencil.visible = day >= 3
	_pencil.rotation.y = .4 if day < 5 else -.38
	_tea.visible = day >= 3
	_steam.emitting = day >= 6
	if _level._window_glass:
		_level._window_glass.set_shader_parameter("visitor",float(day >= 5))


func _accent(at: Vector3, tint: Color, strength: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = strength
	lamp.omni_range = reach
	lamp.add_to_group("cull_light")
	add_child(lamp)


func _process(_delta: float) -> void:
	_update_panel()


func _update_panel() -> void:
	var powered := _level.power_on and not _level.blackout
	var state := int(powered) + 2 * int(_hatch.is_open)
	if state == _last_state:
		return
	_last_state = state
	_power.emission = Color("5bffc2") if powered else Color("de432a")
	_power.albedo_color = _power.emission
	_lid.emission = AMBER if _hatch.is_open else Color("60ffd1")
	_lid.albedo_color = _lid.emission
