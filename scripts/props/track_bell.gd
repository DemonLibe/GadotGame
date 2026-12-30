extends StaticBody3D
## Дежурный звонок. Кнопка даёт время уйти, болт сразу ударяет в чашку.
const DELAY := 4.0
const RADIUS := 32.0
const COOLDOWN := 16.0
var _delay := 0.0
var _cooldown := 0.0
var _bell := Node3D.new()
var _hammer := Node3D.new()
var _face: Label3D
var _lit := ProcTex.emissive(Color("ffb24c"), 2.0)
var _bulb: MeshInstance3D
var _dim := ProcTex.flat(Color("37221a"))


func _ready() -> void:
	add_to_group("day_objects")
	add_to_group("track_bells")
	var red := ProcTex.flat(Color("832d24"), .51, .33)
	var rim := ProcTex.flat(Color("373e3b"), .42, .65)
	var brass := ProcTex.flat(Color("b9874c"), .34, .58)
	Geo.box(self, Vector3(0,0,.13), Vector3(.51,.81,.26), rim, false)
	Geo.box(self, Vector3(0,0,.27), Vector3(.46,.76,.045), red, false)
	_bell.position = Vector3(0,.15,.29)
	add_child(_bell)
	var axis := Basis(Vector3.RIGHT, PI / 2)
	Geo.cylinder(_bell, Vector3.ZERO, .178, .052, brass, axis)
	Geo.sphere(_bell, Vector3.ZERO, .172, red).scale.z = .54
	Geo.cylinder(_bell, Vector3(0,0,.093), .025, .02, rim, axis)
	_hammer.position = Vector3(.12,-.17,.32)
	add_child(_hammer)
	Geo.cylinder(_hammer, Vector3(0,.05,0), .008, .11, brass)
	Geo.sphere(_hammer, Vector3(0,.106,0), .032, rim)
	Geo.box(self, Vector3(0,-.264,.305), Vector3(.41,.146,.03), rim, false)
	_face = Geo.label(self, Vector3(.045,-.265,.323), "04", 0, 40, Color("f5da99"), false, .0028)
	_bulb = Geo.sphere(self, Vector3(-.12,-.268,.33), .035, _lit)
	Geo.collider_box(self, Vector3(.54,.84,.39), Vector3(0,0,.2))
	set_process(false)


func get_prompt(_player) -> String:
	if _delay > 0:
		return tr("Звонок через %d с") % ceili(_delay)
	if _cooldown > 0:
		return tr("Звонок остывает · %d с") % ceili(_cooldown)
	return tr("E — звонок через 4 с · попади болтом для мгновенного звона")


func interact(_player) -> void:
	if _delay > 0 or _cooldown > 0:
		return
	_delay = DELAY
	Game.play_at(Sfx.click(), global_position, -5)
	set_process(true)


func _process(delta: float) -> void:
	if _delay > 0:
		_delay = maxf(0, _delay - delta)
		_face.text = "%02d" % ceili(_delay)
		_bulb.material_override = _lit if fmod(_delay, .5) < .25 else _dim
		if _delay <= 0:
			ring_now()
	elif _cooldown > 0:
		_cooldown = maxf(0, _cooldown - delta)
		if _cooldown <= 0:
			_face.text = "04"
			_bulb.material_override = _lit
			set_process(false)


func ring_now() -> void:
	if _cooldown > 0:
		return
	_delay = 0
	_cooldown = COOLDOWN
	set_process(true)
	_face.text = "--"
	var sequence := create_tween()
	for gap in [0.0, .35, .35, 1.15]:
		sequence.tween_interval(gap)
		sequence.tween_callback(_strike)


func _strike() -> void:
	var source := global_position + global_basis.z * .65
	Game.play_at(Sfx.clank(), source, -3.0)
	Game.make_noise(source, RADIUS)
	_bulb.material_override = _lit
	_hammer.rotation.z = .64
	_bell.rotation.x = -.16
	var spring := create_tween().set_parallel()
	spring.tween_property(_hammer, "rotation:z", 0, .18)
	spring.tween_property(_bell, "rotation:x", 0, .28).set_trans(Tween.TRANS_ELASTIC)
	spring.chain().tween_callback(func(): _bulb.material_override = _dim)
