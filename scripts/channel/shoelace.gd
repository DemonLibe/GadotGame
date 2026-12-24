extends Node3D
## Камера отца, сидящего у кровати. Оси ботинок направлены к Маше (-Z).
const KNOT := Vector3(.126,.201,-.033)
const LINKS := 22
var visitor := false
var tied := false
var _arms: Array[Node3D] = []
var _strings: Array[MeshInstance3D] = []
var _time := 0.0
var _extra := Node3D.new()
var _camera := Camera3D.new()


func _ready() -> void:
	var pants := ProcTex.flat(Color("253030"))
	var braid := ProcTex.flat(Color("f0d7a2"))
	add_child(_extra)
	for i in 2:
		var s := float(i*2-1)
		var x := .126*s
		ExtModels.fixture(self,"work_boot",Vector3(x,0,0),PI)
		Geo.cylinder(self,Vector3(x,.35,.135),.069,.36,pants,Basis(Vector3.RIGHT,.44))
		if visitor:
			ExtModels.fixture(_extra,"work_boot",Vector3(.46,0,-.26+x*.83),-1.6)
			Geo.cylinder(_extra,Vector3(.55,.41,-.26+x*.83),.071,.47,pants,Basis(Vector3.BACK,-.14))
		_arms.append(_hand(s))
		for j in LINKS:
			_strings.append(Geo.cylinder(self,Vector3.ZERO,.0043,1,braid))
	_extra.hide()
	var night := OmniLight3D.new()
	night.position = Vector3(.33,.51,-.36)
	night.light_color = Color("ffc477")
	night.light_energy = .73
	night.omni_range = 1.46
	night.shadow_enabled = int(Settings.get_value("quality")) >= 2
	add_child(night)
	add_child(_camera)
	_camera.fov = 49
	_camera.near = .025
	_camera.position = Vector3(.076,.806,-.028)
	_camera.look_at(to_global(Vector3(.069,.165,-.105)))
	_camera.make_current()
	_process(0)


func _hand(side: float) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var wool := ProcTex.flat(Color("526c89"))
	var skin := ProcTex.flat(Color("dda984"))
	var cuff := ProcTex.flat(Color("ebccb2"))
	# Кончики пальцев в начале координат, запястье со стороны кровати.
	Geo.cylinder(root,Vector3(side*.037,.047,-.306),.047,.426,wool,Basis(Vector3.RIGHT,1.63))
	for j in 3:
		Geo.cylinder(root,Vector3(side*.034,.035,-.12-j*.009),.047,.006,cuff if j == 1 else wool,Basis(Vector3.RIGHT,PI*.5))
	var palm := Geo.sphere(root,Vector3(side*.028,.026,-.074),.04,skin)
	palm.scale = Vector3(1,.51,1.34)
	for j in 4:
		var finger := Geo.capsule(root,Vector3(side*j*.015,.014,-.027-.005*j),.009,.069-.004*j,skin,Basis(Vector3.RIGHT,1.23))
		finger.rotate_y(-side*.1)
	Geo.capsule(root,Vector3(-side*.009,.011,-.023),.011,.057,skin,Basis(Vector3.UP,side*.36)*Basis(Vector3.RIGHT,1.79))
	return root


func _shape(u: float, side: float, lift: float, bow: float) -> Vector3:
	var root := Vector3(side*.032,0,0)
	var loose := root + Vector3(side*.143*u,-.181*smoothstep(.2,.87,u),-.071*u)
	var stretched := root.lerp(Vector3(side*.157,.087,-.069),u)
	var knot: Vector3
	if u < .18:
		knot = root.lerp(Vector3(0,.01,0),u/.18)
	elif u < .79:
		var t := (u-.18)/.61
		knot = Vector3(side*.097*sin(PI*t),.013+.038*sin(PI*t),.026*sin(TAU*t))
	else:
		knot = Vector3(0,.01,0).lerp(Vector3(side*.086,-.043,-.092),(u-.79)/.21)
	return KNOT + loose.lerp(stretched,lift).lerp(knot,bow)


func _process(delta: float) -> void:
	_time += delta
	var reach := smoothstep(.18,1.01,_time) - smoothstep(2.94,3.8,_time)
	var lift := smoothstep(.89,1.57,_time)
	var bow := smoothstep(1.59,2.77,_time)
	_extra.visible = visitor and _time > 1.22 and _time < 2.85
	_extra.position.x = -.108*smoothstep(1.21,1.56,_time)
	for i in 2:
		var s := float(i*2-1)
		var point := _shape(0,s,lift,bow)
		for j in LINKS:
			var end := _shape(float(j+1)/LINKS,s,lift,bow)
			var direction := end-point
			var segment := _strings[i*LINKS+j]
			segment.position = (point+end)*.5
			if direction.length_squared() > .0000001:
				segment.basis = Basis(Quaternion(Vector3.UP,direction.normalized())) * Basis.from_scale(Vector3(1,direction.length()+.002,1))
			point = end
		var grasp := _shape(.54,s,lift,bow)
		grasp.x -= .068*s*sin(bow*PI)
		grasp.y += .017*i*sin(bow*PI)
		_arms[i].position = Vector3(.12+s*.18,.24,-.64).lerp(grasp,reach)
	if _time >= 3.86:
		tied = true
		set_process(false)
