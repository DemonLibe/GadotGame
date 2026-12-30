extends Node3D
## Единичный размах лап. Ось -Z направлена к хелицерам, Y — от поверхности.
## Два MultiMesh на паука, включая суставы, восемь глаз и полосы на брюшке.
const FEET := [Vector3(.32,0,-.46), Vector3(.49,0,-.21), Vector3(.47,0,.13), Vector3(.36,0,.44)]
var _round: MultiMesh
var _bones: MultiMesh
var _phase := 0.0
var _time := 0.0
var _step := 0.0
var _pounce := 0.0
var _fold := 0.0
var _dead := false
var _size := 1.0
var _shell := Color("402d22")
var _mark := Color("b18c60")
var _flesh := Color("271d1b")
var _hunter := false
var _age := 0.0


func _init(span: float, hunter := false) -> void:
	_size = span
	scale = Vector3.ONE * span
	_hunter = hunter
	if hunter:
		_shell = Color("321f21")
		_mark = Color("df6431")
		_flesh = Color("491e13")


func _ready() -> void:
	var shape := SphereMesh.new()
	shape.radius = 1
	shape.height = 2
	shape.radial_segments = 10
	shape.rings = 5
	var segment := CylinderMesh.new()
	segment.top_radius = .55
	segment.bottom_radius = 1
	segment.height = 1
	segment.radial_segments = 7
	segment.rings = 1
	_round = _batch(shape, 26)
	_bones = _batch(segment, 36)
	_time = float(get_instance_id() % 71) * .1
	_pose()


func _batch(mesh: PrimitiveMesh, count: int) -> MultiMesh:
	var skin := ProcTex.flat(Color.WHITE,.49,.08)
	skin.vertex_color_use_as_albedo = true
	skin.rim_enabled = true
	skin.rim = .24
	mesh.material = skin
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.visibility_range_end = 27.0
	node.visibility_range_end_margin = 2.0
	add_child(node)
	return batch


func _oval(i: int, center: Vector3, radii: Vector3, tint: Color) -> void:
	_round.set_instance_transform(i, Transform3D(Basis.from_scale(radii),center))
	_round.set_instance_color(i,tint)


func _limb(i: int, a: Vector3, b: Vector3, r: float, tint: Color) -> void:
	var dir := b-a
	var along := Basis(Quaternion(Vector3.UP,dir.normalized()))
	_bones.set_instance_transform(i,Transform3D(along*Basis.from_scale(Vector3(r,dir.length()+.009,r)),a.lerp(b,.5)))
	_bones.set_instance_color(i,tint)


func strike() -> void:
	_pounce = .43


func die() -> void:
	_dead = true
	_pounce = 0


func advance(delta: float, speed: float, distance: float) -> void:
	_time += delta
	_pounce = maxf(0,_pounce-delta)
	_fold = move_toward(_fold,1.0 if _dead else 0.0,delta*2.7)
	_step = move_toward(_step,0.0 if _dead else minf(1.0,speed/_size*1.1),delta*9.0)
	_phase = fposmod(_phase + minf(33.0,speed/_size*13.0)*delta, TAU)
	_age += delta
	if distance > 29 or (_age < .09 and distance > 10) or (_age < .066 and speed == 0 and _pounce == 0 and not _dead):
		return
	_age = 0
	_pose()


func _pose() -> void:
	var bite := sin(PI*_pounce/.43)
	var heave := sin(_time*3.1)*.005 + absf(cos(_phase))*_step*.014
	var body := Vector3(0,.122+heave+bite*.055-_fold*.054,-bite*.093)
	var rear := body+Vector3(0,.018,.105)
	_oval(0,rear,Vector3(.102,.09,.14),_shell)
	_oval(1,body+Vector3(0,0,-.08),Vector3(.097,.082,.107),_flesh)
	for h in 2:
		var s := -1.0 if h == 0 else 1.0
		for j in 3:
			var spot := rear + Vector3(s*(.042-.009*j),.078,.056*j-.042)
			_oval(2+h*3+j,spot,Vector3(.022-.003*j,.011,.029),_mark)
		for j in 4:
			var eye := body+Vector3(s*(.016+.014*j),.032+.009*(j%2),-.174+.007*j)
			_oval(8+h*4+j,eye,Vector3.ONE*(.015 if j==0 else .009),Color("ffb55e") if _hunter else Color("96856d"))
		var jaw := body + Vector3(s*(.03+.015*bite),-.012,-.168)
		_oval(16+h,jaw,Vector3(.026,.036,.042),_shell)
		_limb(32+h*2,jaw,jaw+Vector3(0,-.036,-.041),.016,_mark)
		_limb(33+h*2,jaw+Vector3(0,-.036,-.041),jaw+Vector3(-s*.024,-.065,-.03),.01,_mark)
		for j in 4:
			# Две чередующиеся четвёрки. Задние лапы толкают, передние тянутся к цели.
			var k := 4*h+j
			var phase := _phase + PI * ((j+h)%2)
			var foot: Vector3 = FEET[j] * Vector3(s,1,1)
			var hip := body + Vector3(s*.056,0,-.139+j*.043)
			var knee := hip.lerp(foot,.53) + Vector3(0,.176+sin(phase)*.026*_step,0)
			foot.z += cos(phase)*.114*_step
			foot.y += maxf(0,sin(phase))*.095*_step
			if j == 0:
				foot += Vector3(0,bite*.11 + .019*maxf(0,sin(_time*4.8+s)-.67),-bite*.098)
			foot = foot.lerp(body+Vector3(s*.04,.025,.02*j),_fold)
			knee = knee.lerp(hip+Vector3(s*.095,.135,0),_fold)
			var ankle := knee.lerp(foot,.74) + Vector3(s*.032,-.023,0)
			_limb(k*4,hip,knee,.027,_shell)
			_limb(k*4+1,knee,ankle,.023,_flesh)
			_limb(k*4+2,ankle,foot,.012,_shell)
			_limb(k*4+3,knee.lerp(ankle,.16),knee.lerp(ankle,.27),.024,_mark)
			_oval(18+k,knee,Vector3.ONE*.022,_shell)
