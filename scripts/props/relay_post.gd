extends Node3D
## Возникшая при обвале копия поста. Провод со стороны платформы разрывает связь с шахтой.
signal disconnected

class Plug extends StaticBody3D:
	signal pulled
	var live := true

	func get_prompt(_player) -> String:
		return tr("E — выдернуть штекер 08") if live else ""

	func interact(_player) -> void:
		if live:
			live = false
			collision_layer = 0
			pulled.emit()


var jack := Plug.new()
var worker := Double.new()
var _wire := Node3D.new()
var _voice := AudioStreamPlayer3D.new()
var _light := OmniLight3D.new()
var _screen: Label3D
var _lamp: StandardMaterial3D
var _radio := Node3D.new()
var _started := false
var _replied := false
var _reaching: Tween


func _ready() -> void:
	position = Vector3(2.31,Level.FLOOR_Y,-43.1)
	rotation.y = PI
	var trim := ProcTex.flat(Color("123632"),.53,.2)
	var dark := ProcTex.flat(Color("151d1d"))
	var edge := ProcTex.flat(Color("b7a577"),.38,.58)
	var red := ProcTex.flat(Color("b62b12"))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.22,.46,.39,.17)
	glass.roughness = .12
	Geo.solid(self,Vector3(0,1.19,0),Vector3(1.22,2.38,1.88))
	Geo.box(self,Vector3(0,1.2,-.92),Vector3(1.22,2.4,.08),trim,false)
	Geo.box(self,Vector3(0,2.29,0),Vector3(1.29,.35,1.93),trim,false)
	Geo.box(self,Vector3(0,.46,0),Vector3(1.22,.92,1.86),trim,false)
	for x in [-.58,.58]:
		for z in [-.88,.88]:
			if x > 0 and z > 0:
				continue
			Geo.box(self,Vector3(x,1.51,z),Vector3(.066,1.24,.07),trim,false)
	Geo.box(self,Vector3(.58,1.51,0),Vector3(.016,1.2,1.7),glass,false)
	Geo.box(self,Vector3(0,1.51,.9),Vector3(1.12,1.2,.015),glass,false)
	Geo.box(self,Vector3(0,.96,.6),Vector3(1.33,.08,.72),edge,false)
	for i in 12:
		Geo.box(self,Vector3(-.55+i*.1,.46,.934),Vector3(.025,.84,.025),dark,false)
	for y in [1.18,1.95]:
		Geo.box(self,Vector3(0,y,.91),Vector3(1.24,.018,.02),edge,false)
	Geo.label(self,Vector3(0,2.32,.976),tr("ДЕЖУРНЫЙ   08"),0,42,Color("ffe394"),false,.0034).font = HudWidgets.oswald(600)
	_screen = Geo.label(self,Vector3(.66,2.31,0),"03:40",90,42,Color("ffb160"),false,.004)
	_screen.font = HudWidgets.mono()
	if Game.filed_by_hand:
		# Вторая смена. Время над постом перечёркнуто так же, как в журнале.
		Geo.box(self,Vector3(.677,2.31,0),Vector3(.012,.017,.64),red,false,Basis(Vector3.RIGHT,.15))
	worker.position = Vector3(.025,0,.105)
	worker.rotation.y = PI
	worker.headlamp_on = false
	add_child(worker)
	worker.remove_from_group("day_objects")
	add_child(_light)
	_light.position = Vector3(.15,1.56,.74)
	_light.omni_range = 2.4
	_light.light_color = Color("8afae4")
	_light.light_energy = 1.65
	Geo.box(self,Vector3(-.18,1.1,.65),Vector3(.53,.19,.3),dark,false)
	_lamp = ProcTex.emissive(Color("ffa41a"),2.8)
	for i in 6:
		Geo.box(self,Vector3(-.36+i*.05,1.1,.805),Vector3(.03,.05,.01),_lamp,false)
	add_child(_radio)
	_radio.position = Vector3(.28,1.18,.52)
	Geo.box(_radio,Vector3.ZERO,Vector3(.086,.192,.075),dark,false)
	Geo.cylinder(_radio,Vector3(.024,.158,0),.007,.14,dark)
	Geo.box(_radio,Vector3(0,.04,.04),Vector3(.052,.03,.013),_lamp,false)
	jack.position = Vector3(.41,1.04,1.02)
	jack.collision_layer = 2
	add_child(jack)
	Geo.collider_box(jack,Vector3(.51,.68,.38),Vector3(0,0,.08))
	jack.pulled.connect(_pull)
	Geo.box(self,jack.position,Vector3(.29,.26,.12),dark,false)
	Geo.label(self,jack.position+Vector3(0,.079,.063),"08",0,30,Color("ffdc9a"),false,.0028)
	Geo.box(self,jack.position+Vector3(0,-.099,.067),Vector3(.15,.024,.016),_lamp,false)
	add_child(_wire)
	_wire.position = jack.position + Vector3(0,0,.14)
	Geo.cylinder(_wire,Vector3.ZERO,.058,.19,red,Basis(Vector3.RIGHT,PI/2))
	Geo.cylinder(_wire,Vector3(0,-.37,.078),.019,.76,red)
	add_child(_voice)
	_voice.position = _radio.position
	_voice.unit_size = 5
	_voice.max_distance = 15
	_voice.bus = "Voice"


func approach(reported: bool) -> void:
	if not jack.live:
		return
	if reported and not _replied:
		_replied = true
		_voice.stop()
		_lamp.emission = Color("ed2a11")
		_screen.text = "08   ↑"
		_light.light_color = Color("ff926b")
	if _started:
		return
	_started = true
	_reaching = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_reaching.tween_property(worker,"reach",1.0,1.15)
	_reaching.tween_property(_radio,"position",Vector3(.185,1.51,.354),.8).set_delay(.35)
	_reaching.tween_property(_radio,"rotation:z",-.33,.8).set_delay(.35)
	_reaching.chain().tween_callback(_repeat)


func _repeat() -> void:
	if _replied or not jack.live:
		return
	var phrase := "p_where" if Game.filed_by_hand else "p_report"
	_voice.stream = load(Game.voice_path(phrase))
	_voice.play()
	var words := tr("Диспетчер! Тоннель рушится! Я бегу к станции!") if Game.filed_by_hand else tr("Диспетчер, приём. Все поручения выполнены.")
	Game.say(tr("Из-за стекла моим голосом — «%s»") % words,Game.WHISPER,_voice.stream.get_length()+.4)


func _pull() -> void:
	if _reaching:
		_reaching.kill()
	_voice.stop()
	_screen.text = "— —"
	_light.light_energy = .04
	_lamp.emission_energy_multiplier = 0
	Game.play_at(Sfx.click(),jack.global_position)
	var fall := create_tween().set_parallel()
	fall.tween_property(_wire,"position:y",.09,.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_wire,"rotation:z",PI*.5,.41)
	fall.tween_property(_wire,"position:z",1.36,.41)
	fall.tween_property(worker,"reach",0.0,.38)
	fall.tween_property(_radio,"position:y",1.1,.29)
	fall.chain().tween_callback(worker.hide)
	disconnected.emit()
