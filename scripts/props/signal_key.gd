class_name SignalKey
extends StaticBody3D
## Ключ путевой связи. Три отдельных нажатия, без ограничения по времени.
signal recorded

const POSITION := Vector3(-1.59, Level.FLOOR_Y + 1.42, Level.TUN_Z0 + 0.035)
const AMBER := Color(1.0, 0.52, 0.13)
var _lamps: Array[StandardMaterial3D] = []
var _button: MeshInstance3D
var _gap := 0.0
var _count := 0
var _face: Label3D
var _intervals := Vector2.ZERO


func _ready() -> void:
	position = POSITION
	var steel := ProcTex.flat(Color(0.13, 0.19, 0.18), 0.6, 0.3)
	var rubber := ProcTex.flat(Color(0.035, 0.046, 0.042))
	var brass := ProcTex.flat(Color(0.74, 0.49, 0.19), 0.4, 0.5)
	var normal := Basis(Vector3.RIGHT, PI / 2)
	Geo.box(self, Vector3(0, 0, 0.07), Vector3(0.62, 0.81, 0.15), steel, false)
	Geo.box(self, Vector3(0, 0.19, 0.15), Vector3(0.53, 0.29, 0.025), rubber, false)
	Geo.box(self, Vector3(0, 0.58, 0.02), Vector3(0.93, 0.2, 0.034), rubber, false)
	Geo.label(self, Vector3(0, 0.58, 0.04), tr("ПУТЕВАЯ СВЯЗЬ"), 0, 36, AMBER, false, 0.0035).font = HudWidgets.oswald(600)
	_face = Geo.label(self, Vector3(0, 0.26, 0.17), tr("КЛЮЧ   08"), 0, 30, AMBER, false, 0.0028)
	_face.font = HudWidgets.mono()
	for i in 4:
		var x := -0.18 + i * 0.115 + (0.024 if i == 3 else 0.0)
		Geo.cylinder(self, Vector3(x, 0.12, 0.17), 0.044, 0.025, brass, normal)
		var mat := ProcTex.emissive(Color(1.0, 0.08, 0.02) if i == 3 else AMBER, 0.0)
		mat.albedo_color = Color(0.08, 0.05, 0.02)
		_lamps.append(mat)
		Geo.sphere(self, Vector3(x, 0.12, 0.18), 0.033, mat)
	for x in [-0.27, 0.27]:
		for y in [-0.36, 0.36]:
			Geo.cylinder(self, Vector3(x, y, 0.15), 0.014, 0.02, brass, normal)
	Geo.cylinder(self, Vector3(0, -0.13, 0.16), 0.125, 0.045, rubber, normal)
	_button = Geo.cylinder(self, Vector3(0, -0.13, 0.21), 0.099, 0.08, brass, normal)
	Geo.label(self, Vector3(0, -0.32, 0.16), "I    II    III", 0, 22, Color.BEIGE, false, 0.0025)
	Geo.cylinder(self, Vector3(0, -0.91, 0.045), 0.021, 1.03, rubber)
	Geo.collider_box(self, Vector3(0.65, 0.86, 0.26), Vector3(0, 0, 0.13))


func _process(delta: float) -> void:
	_gap += delta
	if _count < 3:
		_lamps[_count].emission_energy_multiplier = 0.45 + 0.4 * cos(_gap * 4.0)


func get_prompt(_player) -> String:
	if _count == 3:
		return tr("Ключ отключён")
	return tr("E — стукнуть в своём ритме   %d / 3") % _count


func interact(_player) -> void:
	if _count >= 3:
		return
	if _count > 0:
		_intervals[_count - 1] = clampf(_gap, 0.16, 1.8)
	_gap = 0.0
	_lamps[_count].emission_energy_multiplier = 3.0
	_count += 1
	_button.position.z = 0.18
	create_tween().tween_property(_button, "position:z", 0.21, 0.12)
	Game.play_at(Sfx.door_tap(), global_position, -3.0)
	if _count == 3:
		if not Game.home_signal:
			Game.knock = _intervals
		Game.save_day(Game.day)
		_face.text = "03:40"
		recorded.emit()
	Game.report("knock")


func restore() -> void:
	_count = 3
	for lamp in _lamps:
		lamp.emission_energy_multiplier = 3.0
	_face.text = tr("КВ.   48")


func answer() -> void:
	_lamps[3].emission_energy_multiplier = 5.0
	_face.text = tr("КВ.   48")
	Game.play_at(Sfx.door_tap(true), global_position, 0.0)
