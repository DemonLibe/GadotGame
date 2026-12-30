extends Node3D
## Динамо Д-08. Ось вращения вынесена влево, чтобы ладонь не закрывала шкалу.
const AXLE := Vector3(-.105, 0, .058)
const RADIUS := .063
var rotor := Node3D.new()
var needle := Node3D.new()
var _pin := Vector3(0, RADIUS, .054)
var _phase := 0.0


func _ready() -> void:
	var enamel := ProcTex.paint(Color("32625d"), "dynamo_enamel")
	var steel := ProcTex.flat(Color("414546"), .47, .66)
	var brass := ProcTex.flat(Color("d09c52"), .34, .58)
	var rubber := ProcTex.flat(Color("241e1a"), .72)
	var axis := Basis(Vector3.RIGHT, PI / 2)
	Geo.box(self, Vector3.ZERO, Vector3(.198,.132,.093), enamel, false)
	for side in [-1,1]:
		Geo.box(self, Vector3(0,.064*side,0), Vector3(.205,.012,.098), steel, false)
		Geo.box(self, Vector3(.111*side,0,0), Vector3(.026,.13,.073), steel, false)
		for y in [-.052,.052]:
			Geo.cylinder(self, Vector3(.087*side,y,.047), .004, .005, brass, axis)
	# Защитная скоба и рифлёная рукоять.
	for y in [-.058,.058]:
		Geo.box(self, Vector3(.145,y,0), Vector3(.066,.012,.02), brass, false)
	Geo.cylinder(self, Vector3(.17,0,0), .017,.121,rubber)
	for i in 7:
		Geo.cylinder(self, Vector3(.17,i*.014-.042,0), .019,.004,steel)
	# Вольтметр. Стрелка следует за зарядом и подрагивает на каждом обороте.
	var dial := Vector3(.014,.006,.05)
	Geo.cylinder(self,dial,.044,.014,brass,axis)
	Geo.cylinder(self,dial+Vector3.BACK*.008,.039,.004,ProcTex.emissive(Color("eec985"),.27),axis)
	needle.position = dial + Vector3(0,-.013,.012)
	add_child(needle)
	for i in 11:
		var a := -.86 + .172*i
		Geo.box(self, needle.position + Vector3(-sin(a),cos(a),0)*.044, Vector3(.0016,.008 if i%5==0 else .004,.001), rubber, false, Basis(Vector3.BACK,a))
	Geo.box(needle,Vector3(0,.019,.001),Vector3(.002,.04,.002),ProcTex.flat(Color("a22b15")),false)
	Geo.cylinder(self,needle.position,.005,.006,steel,axis)
	for i in 5:
		Geo.box(self,Vector3(.071,.024-i*.012,.047),Vector3(.022,.005,.005),rubber,false)
	for i in 2:
		Geo.cylinder(self, Vector3(-.03+i*.05,.075,0),.009,.014,brass)
	Geo.cylinder(self,AXLE-Vector3.BACK*.015,.039,.047,steel,axis)
	rotor.position = AXLE
	add_child(rotor)
	Geo.cylinder(rotor,Vector3.ZERO,.03,.021,brass,axis)
	Geo.box(rotor,Vector3(0,RADIUS*.5,.014),Vector3(.014,RADIUS+.01,.011),brass,false)
	Geo.cylinder(rotor,Vector3.BACK*.017,.01,.009,steel,axis)
	Geo.cylinder(rotor,_pin,.013,.081,rubber,axis)
	Geo.cylinder(rotor,_pin+Vector3.BACK*.041,.016,.005,brass,axis)
	for mesh in find_children("*","MeshInstance3D",true,false):
		mesh.layers = 1 | Player.HAND_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


func spin(delta: float, battery: float) -> void:
	_phase = fposmod(_phase + delta * 11.6, TAU)
	rotor.rotation.z = _phase
	needle.rotation.z = lerpf(.86, -.86, battery * .01) + sin(_phase * 2.0) * .028
	rotation = Vector3(-.18 + .022 * cos(_phase), -.11, -.045 + .028 * sin(_phase))


func handle() -> Vector3:
	return transform * (rotor.transform * _pin)
