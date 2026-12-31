extends Node3D
## Декорации фотолаборатории и двух реконструкций живут только в своём World3D.
var eye := Camera3D.new()
var wall: Array[Node3D] = []
var lamp: MeshInstance3D
var counter: Label3D
var clock: Label3D
var gate: Node3D
var bulb_light: OmniLight3D
var _ceiling: Array[Node3D] = []
var _booth_light: OmniLight3D
var iron := ProcTex.kit("cast_iron")
var wood := ProcTex.kit("wood", Color("86685b"))
var amber := ProcTex.emissive(Color("ffd18b"), 2.0)


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101214")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b0c1cf")
	env.ambient_light_energy = .23
	env.fog_enabled = true
	env.fog_density = .035
	env.fog_light_color = Color("181d22")
	eye.environment = env
	eye.near = .035
	eye.current = true
	add_child(eye)


func light(at: Vector3, color: Color, power: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = power
	l.omni_range = reach
	add_child(l)
	return l


func box(at: Vector3, size: Vector3, surface: Material) -> MeshInstance3D:
	return Geo.box(self, at, size, surface, false)


func worker(at: Vector3, yaw := PI, badge := "08") -> Double:
	var man := Double.new()
	man.headlamp_on = false
	man.badge = badge
	man.position = at
	man.rotation.y = yaw
	add_child(man)
	man.remove_from_group("day_objects")
	return man


func pit() -> void:
	var brick := ProcTex.bricks()
	box(Vector3(0,-.1,1),Vector3(4,.2,14),ProcTex.kit("gravel"))
	box(Vector3(0,3.3,1),Vector3(4,.2,14),ProcTex.kit("brick_soot"))
	for side in [-1,1]:
		box(Vector3(side*1.95,1.6,1),Vector3(.3,3.2,14),brick)
		box(Vector3(side*1.28,1.6,0),Vector3(1.34,3.2,.26),brick)
		Geo.cylinder(self,Vector3(.59*side,.025,1),.033,13,iron,Basis(Vector3.RIGHT,PI/2))
		for y in [2.2,2.38]:
			Geo.cylinder(self,Vector3(1.69*side,y,1),.047,13,iron,Basis(Vector3.RIGHT,PI/2))
	for z in [-4.6, .3, 3.5, 6.7]:
		for side in [-1,1]:
			box(Vector3(1.51*side,1.5,z),Vector3(.21,3,.22),wood)
			box(Vector3(1.24*side,2.67,z),Vector3(.14,1.02,.16),wood).rotation.z = -.79*side
		box(Vector3(0,3,z),Vector3(3.55,.24,.31),wood)
	for z in [-5.7,7.7]:
		box(Vector3(0,1.6,z), Vector3(3.8,3.2,.27),brick)
	box(Vector3(0,2.7,0),Vector3(1.22,1,.26),brick)
	# Четыре отдельные секции вылетают в пустую выработку от ударов.
	for i in 4:
		var course := Node3D.new()
		add_child(course)
		course.position.y = 1.925 - .55*i
		wall.append(course)
		for j in 3:
			var offset := (i+j)%2
			var left := -.61
			for k in 3+offset:
				var width := 1.22/3.0
				if offset and k in [0,3]:
					width *= .5
				Geo.box(course,Vector3(left+width*.5,(j-1)*.55/3.0,0),Vector3(width-.001,.55/3.0-.001,.26),brick,false)
				left += width
	var mark := Geo.label(wall[0],Vector3(0,-.18,.136),"×",0,72,Color("eedbac"),false,.006)
	mark.rotation.z = .13
	box(Vector3(-1,1.8,.15),Vector3(.56,.27,.05),iron)
	Geo.label(self,Vector3(-1,1.8,.19),"1913",0,45,Color("f9ce87")).font = HudWidgets.mono()
	for z in [-3.1, 1.8, 5.75]:
		var y := 1.56 if z < 0 else 2.66
		Geo.cylinder(self,Vector3(0,(3.2+y)*.5,z),.014,3.2-y,iron)
		Geo.cylinder(self,Vector3(0,y+.105,z),.063,.16,iron)
		var bulb := Geo.sphere(self,Vector3(0,y,z),.084,amber)
		var glow := light(Vector3(0,y-.16,z),Color("ffbc7e"),2.25,5)
		glow.shadow_enabled = z < 5
		if z < 0:
			lamp = bulb
			bulb_light = glow
	for side in [-1,1]:
		var print_mark := Geo.sphere(self,Vector3(side*.19,.003,-.53),.14,ProcTex.flat(Color("221e1d"),.18))
		print_mark.scale = Vector3(.84,.07,1.28)
	ExtModels.fixture(self,"lantern",Vector3(-1.09,.04,.57))


func exit_hall() -> void:
	var steel := ProcTex.kit("metal_green")
	box(Vector3(0,-.1,0),Vector3(8,.2,14),ProcTex.granite())
	box(Vector3(0,3.55,0),Vector3(8,.2,14),ProcTex.kit("ceiling_panels"))
	for side in [-1,1]:
		box(Vector3(side*3.97,1.75,0),Vector3(.2,3.5,14),ProcTex.tiles())
		box(Vector3(0,1.75,6.85*side),Vector3(8,3.5,.2),ProcTex.tiles())
		for z in [-4,0,4]:
			box(Vector3(side*2.35,1.72,z),Vector3(.51,3.45,.51),ProcTex.kit("tile_green"))
			_ceiling.append(box(Vector3(side*1.5,3.21,z),Vector3(1.51,.072,.16),amber))
			_ceiling.append(light(Vector3(side*1.5,2.98,z),Color("d8e6e1"),1.25,5.6))
		ExtModels.fixture(self,"turnstile", Vector3(.81*side,0,0))
		box(Vector3(side*1.76,.47,0),Vector3(1.39,.94,.13),steel)
	box(Vector3(0,2.55,0),Vector3(3.94,.61,.21),iron)
	clock = Geo.label(self,Vector3(-.94,2.55,.115),"05:47",0,47,Color("ffce81"),false,.007)
	counter = Geo.label(self,Vector3(.97,2.55,.115),"046",0,47,Color("ffce81"),false,.007)
	for sign_text in [clock,counter]:
		sign_text.font = HudWidgets.mono()
	Geo.label(self,Vector3(0,2.55,.12),"08",0,21,Color("c7d0bc"),false,.006)
	gate = Node3D.new()
	add_child(gate)
	gate.position = Vector3(-.66,1,.1)
	Geo.box(gate,Vector3(.63,0,0),Vector3(1.26,.084,.085),ProcTex.hazard(),false)
	_booth_light = light(Vector3(.43,1.76,1.68),Color("ffb56f"),1.24,4)


func blackout() -> void:
	for item in _ceiling:
		item.hide()
	eye.environment.ambient_light_energy = .105
	_booth_light.light_color = Color("f56346")
	_booth_light.light_energy = .47
	light(Vector3(-.84,2.4,-1.7),Color("6aa9cb"),2.1,6).shadow_enabled = true
