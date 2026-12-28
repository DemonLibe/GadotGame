extends Node3D
## Малый слив у старой платформы. Не зависит от большого насоса в штольне.
enum Phase { PUMPING, RISING, OPEN }
var phase := Phase.PUMPING
var _hatch := Node3D.new()
var _coin := Node3D.new()
var _motor := AudioStreamPlayer3D.new()
var _water: MeshInstance3D
var _lamp: MeshInstance3D


func _ready() -> void:
	add_to_group("day_objects")
	var metal := ProcTex.kit("metal_dark")
	var brass := ProcTex.flat(Color("c49143"), .36, .65)
	Geo.box(self, Vector3.ZERO, Vector3(.84,.076,.67), metal, false)
	for x in [-.39,.39]:
		Geo.box(self, Vector3(x,.065,0), Vector3(.055,.058,.67), brass, false)
	add_child(_hatch)
	_hatch.position = Vector3(0,.085,-.30)
	for i in 9:
		Geo.box(_hatch, Vector3((i-4)*.079,0,.30), Vector3(.033,.039,.60), metal, false)
	Geo.box(_hatch, Vector3(0,.016,.594), Vector3(.735,.054,.044), brass, false)
	Geo.box(self, Vector3(.29,.11,-.36), Vector3(.26,.205,.135), metal, false)
	_lamp = Geo.sphere(self, Vector3(.29,.21,-.36), .041, ProcTex.emissive(Color("ff5927"),2.0))
	add_child(_coin)
	_coin.position = Vector3(.037,.053,.12)
	Geo.cylinder(_coin, Vector3.ZERO, .059,.013, brass)
	var number := Geo.label(_coin, Vector3.UP*.009, "07", 0, 40, Color("241608"),false,.0016)
	number.rotation.x = -PI/2
	var wet := StandardMaterial3D.new()
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.albedo_color = Color(.13,.41,.42,.71)
	wet.roughness = .16
	_water = Geo.box(self, Vector3(0,-.045,0), Vector3(.73,.01,.58),wet,false)
	add_child(_motor)
	_motor.stream = Sfx.pump()
	_motor.unit_size = 2.4
	_motor.max_distance = 13
	_motor.bus = Settings.spatial_bus(_motor)
	_motor.play()


func stop_motor() -> void:
	if phase != Phase.PUMPING:
		return
	phase = Phase.RISING
	_motor.stop()
	_lamp.material_override = ProcTex.emissive(Color("93deb5"),1.1)
	Game.play_at(Sfx.click(),global_position)
	var lift := create_tween().set_parallel()
	lift.tween_property(_water,"position:y",.137,2.4)
	lift.tween_property(_water,"scale",Vector3(1.92,1,1.96),1.1).set_delay(1.8)
	lift.tween_property(_hatch,"rotation:x",-1.02,1.58).set_delay(.82)
	lift.tween_property(_coin,"position:y",.16,1.3).set_delay(1.1)
	var taps := create_tween()
	for i in 3:
		taps.tween_interval(.33 if i == 0 else Game.knock[i-1])
		taps.tween_callback(Game.play_at.bind(Sfx.door_tap(),global_position))
	taps.tween_interval(.55)
	taps.tween_callback(Game.play_at.bind(Sfx.door_tap(true),global_position))
	taps.tween_interval(.53)
	taps.tween_callback(_underwater)
	lift.chain().tween_callback(func(): phase = Phase.OPEN)


func _underwater() -> void:
	var voice := AudioStreamPlayer3D.new()
	add_child(voice)
	voice.bus = "Voice"
	voice.unit_size = 5.0
	voice.max_distance = 19.0
	voice.stream = load(Game.voice_path("m_drain"))
	voice.play()
	Game.say(tr("Пап, подними ноги. Здесь уже по щиколотку."),WallPhone.MASHA,voice.stream.get_length()+.3)


func take() -> void:
	_coin.hide()
