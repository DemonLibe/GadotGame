extends Node3D
## Семь секунд движения за стеной. Без физики и второго рендера станции.
const DURATION := 7.2
var _passing := ShaderMaterial.new()
var _motor := AudioStreamPlayer3D.new()
var _light := OmniLight3D.new()
var _cable := Node3D.new()
var _dust: CPUParticles3D
var vibration := 0.0
var _time := -1.0
var _next := 0.0
var _reverse := 1
var _joint := 0


func _ready() -> void:
	position = Vector3(2.86,Level.FLOOR_Y,-39.1)
	rotation.y = -PI / 2
	var steel := ProcTex.paint(Color("394749"), "siding")
	var edge := ProcTex.flat(Color("886042"),.69,.53)
	var dark := ProcTex.flat(Color("202929"))
	_passing.shader = preload("res://scripts/props/siding.gdshader")
	Geo.box(self, Vector3(0,2.1,0),Vector3(4.39,1.38,.16),steel,false)
	var panel := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(4.17,1.18)
	panel.mesh = screen
	panel.position = Vector3(0,2.1,.084)
	panel.material_override = _passing
	add_child(panel)
	for x in [-2.1,-.7,.7,2.1]:
		Geo.box(self,Vector3(x,2.1,.099),Vector3(.065,1.33,.044),edge,false)
	for i in 9:
		Geo.box(self,Vector3(0,1.51+i*.132,.11),Vector3(4.22,.029,.088),dark,false,Basis(Vector3.RIGHT,.31))
	add_child(_cable)
	_cable.position = Vector3(0,3.24,.12)
	var prev := Vector3(-2,0,0)
	for i in range(1,13):
		var q := Vector3(i/3.0 - 2.0,-.55*sin(PI*i/12.0),0)
		Geo.cylinder(_cable,(q+prev)*.5,.024,q.distance_to(prev)+.007,dark,Basis(Quaternion(Vector3.UP,(q-prev).normalized())))
		prev = q
	_dust = AirEffects.emit(self,Vector3(0,3.05,.45),AirEffects.Mode.DUST)
	_dust.emitting = false
	_dust.gravity = Vector3(0,-.77,.29)
	_dust.emission_box_extents = Vector3(1.93,.055,.14)
	_dust.lifetime = 2.3
	_light.light_color = Color("ffcb8d")
	_light.omni_range = 5.9
	add_child(_light)
	_motor.stream = ShiftScore.effect("rolling")
	_motor.unit_size = 6.4
	_motor.max_distance = 21
	add_child(_motor)
	_motor.add_to_group("echo_source")
	reset()


func reset() -> void:
	_next = 2.3
	_end()


func _end() -> void:
	vibration = 0.0
	_time = -1
	_passing.set_shader_parameter("power",0.0)
	_cable.rotation.x = 0
	_light.hide()
	_dust.emitting = false
	_motor.stop()


func tick(delta: float, main: Main) -> void:
	var near := main.player.global_position.distance_squared_to(global_position) < 13.0*13.0
	if not near or main.collapsing or main.story_quiet() or main.stalker.visible or main.ambience.is_silent():
		if _time >= 0:
			_end()
		return
	if _time < 0:
		_next -= delta
		if _next > 0:
			return
		_next = randf_range(64,105)
		_time = 0.0
		_joint = 0
		_reverse *= -1
		_passing.set_shader_parameter("reverse",float(_reverse))
		_light.show()
		_motor.play()
		_dust.restart()
		_dust.emitting = true
	_time += delta
	if _time >= DURATION:
		_end()
		return
	var power := smoothstep(.15,1.55,_time)*(1.0-smoothstep(5.54,7.17,_time))
	vibration = power * .0045
	main.player.rail_shake = maxf(main.player.rail_shake,vibration)
	var x := _time * 4.25
	_passing.set_shader_parameter("power",power)
	_passing.set_shader_parameter("offset",x)
	_light.position = Vector3(_reverse*sin(x*1.26)*1.61,2.17,.48)
	_light.light_energy = power*(.87+.16*cos(x*TAU))
	_motor.volume_db = lerpf(-33,-6,power)
	_motor.position = Vector3(_reverse*(_time-3.6)*2.4,.4,-.4)
	_cable.rotation.x = power*(.161*sin(_time*7.8)+.03*cos(_time*19))
	if _joint < int(x/5.0):
		_joint += 1
		Game.play_at(ShiftScore.effect("joint"), global_position + Vector3.UP, -11.0)
