class_name Apartment
extends Node3D
## Квартира 48 на мониторе и в последней комнате восьмой смены.
const EYE := Vector3(2.77, 2.38, 4.27)
const AIM := Vector3(-0.15, 1.08, -1.34)
var worker: Double
var divider := Node3D.new()
var bed: MeshInstance3D
var empty_bed: MeshInstance3D
var _timber := ProcTex.kit("wood", Color("b08568"))
var _paper := ProcTex.kit("paint_wall", Color("d6bd93"))
var _dark := ProcTex.flat(Color("271c19"))
var _time := 0.0


func _ready() -> void:
	var floor_mat := ProcTex.kit("wood_planks_dark")
	Geo.box(self, Vector3(0, -0.13, 0), Vector3(7, 0.26, 10), floor_mat)
	Geo.box(self, Vector3(0, 3.04, 0), Vector3(7, 0.2, 10), _paper)
	for s in [-1, 1]:
		Geo.box(self, Vector3(3.55 * s, 1.5, 0), Vector3(0.1, 3, 10), _paper)
		Geo.box(self, Vector3(0, 1.5, 5.05 * s), Vector3(7.2, 3, 0.1), _paper)
		Geo.box(self, Vector3(s * 3.47, 0.12, 0), Vector3(0.08, 0.24, 10), _timber, false)
		Geo.box(self, Vector3(s * 3.47, 2.76, 0), Vector3(0.08, 0.09, 10), _timber, false)
		for j in 17:
			Geo.box(self, Vector3(s * 3.494, 1.46, -4.8 + j * 0.59), Vector3(0.012, 2.51, 0.028), _timber, false)
	add_child(divider)
	divider.position.z = -1.02
	for s in [-1, 1]:
		Geo.box(divider, Vector3(s * 2.15, 1.5, 0), Vector3(2.7, 3, 0.14), _paper)
		Geo.box(divider, Vector3(s * 0.838, 1.15, 0), Vector3(0.108, 2.3, 0.205), _timber, false)
	Geo.box(divider, Vector3(0, 2.625, 0), Vector3(1.64, 0.75, 0.14), _paper)
	Geo.box(divider, Vector3(0, 2.26, 0), Vector3(1.83, 0.14, 0.206), _timber, false)
	Geo.box(self, Vector3(0, 1.08, -4.943), Vector3(1.07, 2.16, 0.11), ProcTex.flat(Color("244538")))
	for i in [0.55, 1.55]:
		Geo.box(self, Vector3(0, i, -4.88), Vector3(0.81, 0.79, 0.04), ProcTex.flat(Color("375346")), false)
	Geo.label(self, Vector3(0, 1.64, -4.845), "48", 0, 46, Color("ffe7bb")).font=HudWidgets.oswald()
	Geo.sphere(self, Vector3(-0.417, 1.07, -4.814), 0.052, ProcTex.flat(Color("cc9251")))
	Geo.box(self, Vector3(0, 0.035, -4.855), Vector3(0.97, 0.035, 0.027), ProcTex.emissive(Color("fbd592"), 2.6), false)
	ExtModels.fixture(self, "coat_stand", Vector3(1.64, 0, -3.85))
	Geo.solid(self, Vector3(1.64, 0.78, -3.85), Vector3(0.63, 1.56, 0.63))
	worker = Double.new()
	worker.position = Vector3(0.07, 0, -1.87)
	worker.headlamp_on = false
	add_child(worker)
	worker.remove_from_group("day_objects")
	# Половик, лунный свет из окна, рисунки у кровати.
	var rug := ProcTex.flat(Color("762824"))
	Geo.box(self, Vector3(0, 0.008, 0.1), Vector3(1.57, 0.016, 6.65), rug, false)
	for s in [-1, 1]:
		Geo.box(self, Vector3(s * 0.687, 0.019, 0.1), Vector3(0.035, 0.005, 6.39), _timber, false)
	for j in 11:
		Geo.box(self, Vector3(0, 0.02, j * 0.58 - 2.85), Vector3(0.34, 0.008, 0.34), _timber, false, Basis(Vector3.UP, PI / 4))
		Geo.box(self, Vector3(0, 0.028, j * 0.58 - 2.85), Vector3(0.244, 0.008, 0.244), rug, false, Basis(Vector3.UP, PI / 4))
	bed = ExtModels.fixture(self, "blue_bed", Vector3(-2.21, 0, 0.61))
	empty_bed = ExtModels.fixture(self, "empty_bed", bed.position)
	empty_bed.hide()
	Geo.solid(self, bed.position + Vector3.UP * 0.34, Vector3(0.96, 0.68, 1.92))
	var panel := Geo.box(self, Vector3(-3.458, 1.713, 1.15), Vector3(0.067, 1.86, 2.32), _dark, false)
	var pane := MeshInstance3D.new()
	pane.mesh = QuadMesh.new()
	pane.mesh.size=Vector2(2.185, 1.72)
	pane.material_override = ShaderMaterial.new()
	pane.material_override.shader=preload("res://scripts/props/post_window.gdshader")
	pane.rotation.y = PI / 2
	pane.position.x = 0.044
	panel.add_child(pane)
	for z in [-0.96, 0, 0.96]:
		Geo.box(panel, Vector3(0.064, 0, z), Vector3(0.058, 1.77, 0.05), _dark, false)
	var paper := ProcTex.flat(Color("fff0d6"))
	for i in 3:
		var picture := Geo.box(divider, Vector3(-2.44 + i * 0.47, 1.504 + 0.1 * sin(i), 0.095), Vector3(0.418, 0.5, 0.014), paper, false)
		picture.rotation.z = sin(i - 1) * 0.13
		var text := Geo.label(picture, Vector3(0, 0, 0.014), [tr("МАМА"), tr("ПАПА"), "08"][i], 0, 58, Color("64452c"), true, 0.0019)
		text.font=HudWidgets.hand()
		Geo.sphere(picture, Vector3(0, 0.187, 0.021), 0.018, rug)
	Geo.box(self, Vector3(2.42, 0.427, -0.52), Vector3(1.67, 0.835, 0.64), _timber)
	for j in 3:
		Geo.box(self, Vector3(2.42, 0.18 + j * 0.24, -0.184), Vector3(1.5, 0.208, 0.037), _dark, false)
		Geo.sphere(self, Vector3(2.42, 0.18 + j * 0.24, -0.154), 0.04, _timber)
	Geo.cylinder(self, Vector3(2.36, 1.095, -0.5), 0.022, 0.5, _dark)
	Geo.cylinder(self, Vector3(2.36, 1.4, -0.5), 0.226, 0.32, ProcTex.emissive(Color("ff9c43"), 1.45))
	_light(Vector3(2.36, 1.47, -0.206), Color("ffb064"), 2.3, 4.8, true)
	_light(Vector3(-2.7, 1.86, 1.1), Color("739fcc"), 1.9, 5.6)
	_light(Vector3(-0.21, 2.2, -3.35), Color("ffa54d"), 2.45, 5.1)
	_light(Vector3(0, 0.3, -4.53), Color("ffaf49"), 0.9, 2.1)


func set_home(home: bool) -> void:
	bed.visible = home
	empty_bed.visible = not home


func shift_hall() -> void:
	# Проём уходит вправо ровно до комода. Рисунки остаются на стене.
	divider.position.x = 0.78
	Geo.box(self, Vector3(-3.11, 1.5, divider.position.z), Vector3(0.78, 3, 0.14), _paper)
	worker.position = Vector3(0.78, 0, -0.45)
	worker.show()


func _light(pos: Vector3, tint: Color, power: float, reach: float, cast := false) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = tint
	light.light_energy = power
	light.omni_range = reach
	if cast:
		light.add_to_group("detail_shadow")
		light.shadow_enabled = int(Settings.get_value("quality")) >= 2
	add_child(light)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	worker.rotation.y = 0.046 * sin(_time * 1.6)
