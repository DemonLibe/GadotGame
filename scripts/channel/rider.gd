extends Node3D
## Локальные оси головы и локтя совпадают с точками сборки в evacuation.py.
var face: MeshInstance3D
var sleeve: MeshInstance3D
var _eyes := Node3D.new()
var _lips: MeshInstance3D
var _gaze := Node3D.new()
var _offset := 0.0
var _time := 0.0
var _turned := 0.0
var _lifting := 0.0
var _taking := false
var ticket_half: Node3D


func setup(style: String, seat: int) -> void:
	_offset = seat * 1.37
	var body := ExtModels.fixture(self,"rider_"+style)
	face = ExtModels.fixture(body,"face_"+style,Vector3(0,1.046,.081))
	sleeve = ExtModels.fixture(body,"sleeve_"+style,Vector3(.23,.66,.17))
	face.rotation.x = .56
	face.add_child(_eyes)
	_eyes.position = Vector3(0,.115,.138)
	var ivory := ProcTex.emissive(Color("c2b18f"),.48)
	var iris := ProcTex.flat(Color("231611"),.24)
	_eyes.add_child(_gaze)
	for s in [-1,1]:
		var eye := Geo.sphere(_eyes, Vector3(.043*s,0,0),.008,ivory)
		eye.scale = Vector3(1.52,.7,.7)
		Geo.sphere(_gaze,Vector3(.043*s,0,.004),.0047,iris)
	_lips = Geo.sphere(face,Vector3(0,.041,.129),.006,ProcTex.flat(Color("421d1c")))
	_lips.scale.x = 5.3


func accept(half: Node3D) -> void:
	_taking = true
	ticket_half = half
	half.reparent(sleeve)
	var slide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	slide.tween_property(half,"position",Vector3(-.14,-.035,.311),1.25)
	slide.tween_property(half,"rotation",Vector3(-.7,PI/2,-.18),1.25)
	slide.tween_property(half,"scale",Vector3.ONE*.62,1.25)


func animate(delta: float, eyes: Vector3, wake: float) -> void:
	_time += delta
	var t := _time + _offset
	var direction := face.get_parent_node_3d().to_local(eyes) - face.position
	_turned = move_toward(_turned,wake,delta*1.45)
	var yaw := clampf(atan2(direction.x,direction.z),-1.19,1.19)
	_gaze.position.x = .004*clampf((yaw-face.rotation.y)*2.0,-1.0,1.0)*_turned
	_gaze.position.y = .002*clampf(direction.y,-1.0,1.0)*_turned
	face.rotation.y = lerp_angle(face.rotation.y,yaw*_turned,1-exp(-delta*3.4))
	face.rotation.x = lerpf(.56,-.19,_turned) + .022*sin(2.0*t)
	face.rotation.z = .052*sin(t*.71)
	# На звук компостера замирают. До этого моргают вразнобой.
	_eyes.scale.y = .08 + .92*smoothstep(.01,.105,absf(fposmod(t,5.1)-2.5))
	_lips.scale.y = 1 + _turned * (1.25 + 1.15*sin(t*3.4))
	_lifting = move_toward(_lifting,1.0 if _taking else .15*_turned,delta*1.32)
	sleeve.rotation.x = -1.08*_lifting + .03*sin(t*1.8)
	sleeve.rotation.y = -.25*_lifting
