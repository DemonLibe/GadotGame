extends Node3D
## Пульт аварийного выхода. Настольный микрофон и громкоговоритель на стене
## подключены к разным цепям.
const REST := Vector3(.352,1.004,2.945)
const SOCKET := Vector3(.476,.955,2.724)
var _lead: Array[MeshInstance3D] = []
var glove: Node3D
var plug := Node3D.new()
var send := Node3D.new()
var pilot: MeshInstance3D
var horn: MeshInstance3D
var speaker := AudioStreamPlayer3D.new()
var detached := false
var _off := ProcTex.flat(Color("251b19"),.48)
var _red := ProcTex.emissive(Color("fd401e"),1.3)
var _brass := ProcTex.flat(Color("b4894d"),.37,.67)
var _steel := ProcTex.kit("metal_green")
var _grille := ProcTex.kit("cast_iron")


func _ready() -> void:
	Geo.box(self,Vector3(0,.81,2.88),Vector3(3.2,.19,.53),_steel,false)
	for side in [-1,1]:
		Geo.box(self,Vector3(side*1.52,1.53,2.64),Vector3(.09,3.06,.1),_steel,false)
	# Стойка микрофона, сетка и кнопка передачи.
	Geo.box(self,Vector3(-.42,.98,2.77),Vector3(.39,.16,.3),_grille,false)
	Geo.cylinder(self,Vector3(-.5,1.148,2.71),.017,.21,_brass)
	Geo.box(self,Vector3(-.5,1.31,2.71),Vector3(.127,.185,.079),_brass,false)
	Geo.box(self,Vector3(-.5,1.31,2.746),Vector3(.109,.168,.02),_off,false)
	for i in 8:
		Geo.box(self,Vector3(-.5,1.241+.019*i,2.759),Vector3(.104,.008,.01),_brass,false)
	Geo.box(self,Vector3(-.5,1.31,2.765),Vector3(.013,.176,.008),_brass,false)
	add_child(send)
	send.position = Vector3(-.343,1.075,2.824)
	Geo.cylinder(send,Vector3.ZERO,.045,.049,ProcTex.flat(Color("9c3426"),.42))
	pilot = Geo.sphere(self,Vector3(-.338,1.065,2.688),.023,ProcTex.emissive(Color("72dc93"),1.3))
	# Кабель уходит из гнезда вправо. При выдёргивании виден штырь.
	var along := Basis(Vector3.BACK,PI*.5)
	Geo.cylinder(self,Vector3(-.223,1.003,2.812),.037,.03,_brass,along)
	add_child(plug)
	plug.position = Vector3(-.205,1.003,2.812)
	Geo.cylinder(plug,Vector3(-.036,0,0),.009,.095,_brass,along)
	Geo.cylinder(plug,Vector3(.053,0,0),.027,.11,_off,along)
	for i in 3:
		Geo.cylinder(plug,Vector3(.065+.012*i,0,0),.029,.005,_brass,along)
	Geo.cylinder(self,SOCKET,.019,.036,_brass,along)
	for i in 14:
		_lead.append(Geo.cylinder(self,Vector3.ZERO,.009,1.0,_off))
	_bend_lead(0.0)
	# Нашивка на рукаве остаётся в кадре до появления дежурного.
	glove = WorkHands.make_glove(false)
	add_child(glove)
	glove.position = REST
	glove.rotation = Vector3(.08,-.28,1.1)
	var cuff := Node3D.new()
	glove.add_child(cuff)
	cuff.transform = Transform3D(glove.basis.inverse(),Vector3.ZERO) * Transform3D(Basis.from_euler(Vector3(-1.39,.27,0)),Vector3(.062,.072,.245))
	emblem(cuff,Vector3.ZERO,.60)
	Geo.box(self,Vector3(.66,.963,2.73),Vector3(.36,.113,.18),_grille,false)
	Geo.label(self,Vector3(.66,.967,2.825),tr("ДЕЖУРНЫЙ"),0,29,Color("f4dfb8"),false,.00136).font = HudWidgets.mono()
	Geo.box(self,Vector3(-1.61,1.94,.06),Vector3(.58,.54,.22),_steel,false)
	Geo.box(self,Vector3(-1.61,1.94,.18),Vector3(.49,.446,.048),_off,false)
	for i in 9:
		Geo.box(self,Vector3(-1.61,1.746+.048*i,.207),Vector3(.475,.017,.017),_grille,false)
	horn = Geo.sphere(self,Vector3(-1.61,1.625,.154),.039,_off)
	add_child(speaker)
	speaker.bus = "Voice"
	speaker.position = Vector3(-1.61,1.94,.22)
	speaker.unit_size = 3.5
	speaker.attenuation_filter_cutoff_hz = 3400
	speaker.panning_strength = 1.65


static func emblem(parent: Node3D, at: Vector3, k := 1.0) -> void:
	var patch := Node3D.new()
	parent.add_child(patch)
	patch.position = at
	patch.scale = Vector3.ONE*k
	Geo.box(patch,Vector3.ZERO,Vector3(.185,.104,.009),ProcTex.flat(Color("edb94b")),false)
	Geo.box(patch,Vector3(-.058,0,.007),Vector3(.024,.102,.006),ProcTex.flat(Color("882413")),false,Basis(Vector3.BACK,-.32))
	Geo.label(patch,Vector3(.026,0,.012),"08",0,48,Color("1d1813"),false,.0014).font = HudWidgets.mono()


# Дальний конец провода закреплён в корпусе. При рывке слабина ложится на стол.
func _bend_lead(progress: float) -> void:
	var start := plug.transform * Vector3(.105,0,0)
	var a := start
	var first := start + Vector3(.18,-.055,.025+.21*progress)
	var last := SOCKET + Vector3(-.22,-.046,-.128*progress)
	for i in _lead.size():
		var b := start.bezier_interpolate(first,last,SOCKET,(i+1.0)/_lead.size())
		var axis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		axis.y *= a.distance_to(b)+.003
		_lead[i].transform = Transform3D(axis,(a+b)*.5)
		a = b


func reach(cut: bool) -> void:
	var hand := create_tween()
	hand.tween_property(glove,"position",Vector3(.035,1.18,2.94),.14).set_trans(Tween.TRANS_SINE)
	var target := Vector3(-.123,1.055,2.853) if cut else Vector3(-.329,1.159,2.852)
	hand.tween_property(glove,"position",target,.14).set_trans(Tween.TRANS_SINE)


func transmit(cut: bool) -> void:
	detached = cut
	var action := create_tween()
	if cut:
		pilot.material_override = _off
		action.tween_property(plug,"position:x",-.09,.15)
		action.parallel().tween_property(glove,"position:x",-.008,.15)
		action.parallel().tween_method(_bend_lead,0.0,.5,.15)
		action.tween_property(plug,"position",Vector3(-.018,.937,2.872),.19).set_trans(Tween.TRANS_BOUNCE)
		action.parallel().tween_property(plug,"rotation:y",.26,.2)
		action.parallel().tween_method(_bend_lead,.5,1.0,.2)
		action.parallel().tween_property(glove,"position",Vector3(.086,1.005,2.926),.16)
	else:
		pilot.material_override = _red
		action.tween_property(send,"position:y",1.047,.09)
		action.parallel().tween_property(glove,"position:y",1.13,.09)
		action.tween_interval(.22)
		action.tween_property(send,"position:y",1.075,.08)
	action.tween_property(glove,"position",Vector3(.17,1.14,2.965),.18)
	action.tween_property(glove,"position",REST,.23).set_trans(Tween.TRANS_SINE)


func relay() -> void:
	horn.material_override = _red


func stop() -> void:
	pilot.material_override = _off
	horn.material_override = _off
	send.position.y = 1.075
