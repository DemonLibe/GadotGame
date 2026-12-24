class_name HomeDoor
extends StaticBody3D
## Дверь с лестничной площадки. Все размеры и отметки в метрах от пола.
signal used
const WARM := Color(1.0, 0.57, 0.23)
var prompt := ""
var _light: OmniLight3D
var _seam: StandardMaterial3D
var _shadows: Node3D
var _handle: Node3D
var _panel: Node3D
var _pulse: Tween


func _ready() -> void:
	var paint := ProcTex.flat(Color(0.17, 0.29, 0.24), 0.66)
	var recess := ProcTex.flat(Color(0.105, 0.185, 0.155))
	var dark := ProcTex.flat(Color(0.048, 0.036, 0.026))
	var trim := ProcTex.flat(Color(0.34, 0.25, 0.17))
	var brass := ProcTex.flat(Color(0.74, 0.51, 0.2), 0.34, 0.54)
	var face := Basis(Vector3.RIGHT, PI / 2)
	_panel = Node3D.new()
	add_child(_panel)
	Geo.box(self, Vector3(0, 1.075, 0), Vector3(1.12, 2.15, 0.1), dark, false)
	for x in [-0.528, 0.528]:
		Geo.box(self, Vector3(x, 1.07, 0.078), Vector3(0.085, 2.14, 0.105), trim, false)
	Geo.box(self, Vector3(0, 2.115, 0.08), Vector3(1.17, 0.09, 0.11), trim, false)
	Geo.box(_panel, Vector3(0, 1.05, 0.074), Vector3(0.958, 2.035, 0.053), paint, false)
	for y in [0.51, 1.5]:
		Geo.box(_panel, Vector3(0, y, 0.102), Vector3(0.75, 0.83, 0.01), recess, false)
		Geo.box(_panel, Vector3(0, y, 0.108), Vector3(0.7, 0.78, 0.012), paint, false)
	Geo.box(_panel, Vector3(0, 1.79, 0.12), Vector3(0.236, 0.135, 0.016), dark, false)
	Geo.label(_panel, Vector3(0, 1.79, 0.132), "48", 0, 56, Color(1.0, 0.84, 0.56), false, 0.0021).font = HudWidgets.oswald(600)
	Geo.cylinder(_panel, Vector3(0, 1.515, 0.12), 0.025, 0.019, brass, face)
	Geo.cylinder(_panel, Vector3(0, 1.515, 0.133), 0.012, 0.01, dark, face)
	Geo.box(_panel, Vector3(-0.415, 0.96, 0.11), Vector3(0.068, 0.2, 0.02), brass, false)
	_handle = Node3D.new()
	_panel.add_child(_handle)
	_handle.position = Vector3(-0.415, 1.0, 0.142)
	Geo.cylinder(_handle, Vector3.ZERO, 0.021, 0.08, brass, face)
	Geo.box(_handle, Vector3(0.066, 0, 0.04), Vector3(0.16, 0.026, 0.033), brass, false)
	for i in 3:
		var h: float = [1.01, 1.08, 1.16][i]
		Geo.box(self, Vector3(0.527, h, 0.132), Vector3(0.067, 0.004, 0.004), dark, false)
		var mark := Geo.label(self, Vector3(0.529, h + 0.024, 0.135), str(5 + i), 0, 22, Color.BEIGE, false, 0.002)
		mark.font = HudWidgets.hand()
	Geo.box(self, Vector3(0, 0.008, 0.45), Vector3(0.84, 0.014, 0.53), trim, false)
	_seam = ProcTex.emissive(WARM, 2.2)
	Geo.box(self, Vector3(0, 0.024, 0.087), Vector3(0.963, 0.025, 0.023), _seam, false)
	# Две тени ступней медленно пересекают щель под дверью.
	_shadows = Node3D.new()
	add_child(_shadows)
	for x in [-0.12, 0.12]:
		Geo.box(_shadows, Vector3(x, 0.023, 0.103), Vector3(0.13, 0.03, 0.008), dark, false)
	_shadows.visible = false
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.19, 0.4)
	_light.omni_range = 2.5
	_light.light_color = WARM
	_light.light_energy = 0.72
	_light.add_to_group("cull_light")
	_light.add_to_group("fear_light")
	add_child(_light)
	Geo.collider_box(self, Vector3(1.125, 2.15, 0.19), Vector3(0, 1.075, 0.043))


func get_prompt(_player) -> String:
	return prompt


func interact(_player) -> void:
	used.emit()


func tap(reply := false) -> void:
	Game.play_at(Sfx.door_tap(reply), global_position + Vector3.UP * 1.1, -1.0)
	if _pulse:
		_pulse.kill()
	_panel.position.z = 0.014
	_light.light_energy = 2.6
	_seam.emission_energy_multiplier = 5.0
	_pulse = create_tween().set_parallel()
	_pulse.tween_property(_panel, "position:z", 0.0, 0.11)
	_pulse.tween_property(_light, "light_energy", 0.72, 0.14)
	_pulse.tween_property(_seam, "emission_energy_multiplier", 2.2, 0.14)


func approach() -> void:
	_shadows.visible = true
	_shadows.position.x = -0.29
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_shadows, "position:x", 0.04, 1.8)
	t.tween_interval(0.35)
	t.tween_callback(func(): Game.play_at(Sfx.creak(), global_position + Vector3.UP, -8.0))
	t.tween_property(_handle, "rotation:z", -0.49, 1.6)
	t.tween_property(_handle, "rotation:z", 0.0, 0.16)


func release() -> void:
	_shadows.visible = false
	_light.light_color = Color(0.45, 0.71, 0.91)
	_seam.emission = _light.light_color


## Каждый следующий след выходит из-под закрытой двери и направлен к игроку.
func wet_steps() -> void:
	var wet := ProcTex.flat(Color("161e20"),.08,.38)
	var trail := create_tween()
	for i in 3:
		var shoe := Node3D.new()
		add_child(shoe)
		var left := i % 2 == 0
		shoe.position = Vector3(-.106 if left else .106,.019,.24+.225*i)
		shoe.rotation.y = -.16 if left else .16
		Geo.box(shoe,Vector3(0,0,-.077),Vector3(.091,.003,.064),wet,false)
		for j in 5:
			Geo.box(shoe,Vector3(0,0,.005+.021*j),Vector3(.099-.009*abs(j-2),.003,.014),wet,false)
		shoe.hide()
		trail.tween_interval(.42)
		trail.tween_callback(shoe.show)
		trail.tween_callback(Game.play_at.bind(Sfx.step(),shoe.global_position,-3.0))


func slide_pencil() -> void:
	var blue := ProcTex.flat(Color("184d8e"),.54)
	var pencil := Geo.cylinder(self,Vector3(-.084,.033,.08),.013,.29,blue,Basis(Vector3.BACK,1.51))
	Geo.cylinder(pencil,Vector3(0,.141,0),.014,.016,ProcTex.flat(Color("efd67a")))
	Geo.cylinder(pencil,Vector3(0,-.154,0),.009,.02,ProcTex.flat(Color("efc389")))
	var roll := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	roll.tween_property(pencil,"position:z",.57,1.75)
	roll.tween_property(pencil,"rotation:y",TAU*3,1.75)
	roll.chain().tween_callback(Game.play_at.bind(Sfx.click(),global_position,-6.0))


func remember(crouched: bool, dark: bool) -> void:
	# Луч закрывает щель. В темноте ребёнок снова подходит к двери.
	_shadows.visible = dark
	_light.light_energy = .16 if not dark else (1.55 if crouched else .72)
	_seam.emission_energy_multiplier = .38 if not dark else (4.6 if crouched else 2.2)
	_handle.rotation.z = -.37 if dark and crouched else 0.0


func pulse_seam() -> void:
	_seam.emission_energy_multiplier = 8.0
	var state := _light.light_energy
	create_tween().tween_callback(func():
		if is_equal_approx(state,_light.light_energy):
			_seam.emission_energy_multiplier = 4.6).set_delay(.13)
