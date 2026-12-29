extends Node3D
## Последнее действие остаётся у игрока. Сцена живёт до возврата в титры.
signal finished
var branch: String
var player := Player.new()
var room := EvidenceRoom.new()
var flat: Apartment
var _ui := CanvasLayer.new()
var _line: Label
var _prompt: Label
var _time := 0.0
var _done := false
var _lock: Node3D
var _reflection: Double
var _lamp: OmniLight3D
var _ticket: MeshInstance3D
var _voice: AudioStreamPlayer
var _lace: Node3D
var _dot: Label


func _ready() -> void:
	add_child(room)
	add_child(_ui)
	_ui.layer = 5
	_line = HudWidgets.Caption.new(_ui,.84,Color("fff3db"))
	_prompt = ChannelRoom.caption(_ui, .60, 19, Color("ffd288"))
	_dot = ChannelRoom.caption(_ui, .5, 23)
	_dot.text = "·"
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)
	var start := Vector3(0,.04,3.55)
	match branch:
		"train":
			room.express = true
			start = room.build(7)
			room.points.stop.collision_layer = 0
			_line.text = tr("Моя тетрадь. Оставил её на сиденье слева.")
			_ticket = Geo.box(self, Vector3(-.86,.53,1.52), Vector3(.32,.048,.43), ProcTex.flat(Color("ba6b42")), false)
			Geo.box(_ticket,Vector3(0,.026,0),Vector3(.19,.008,.1),ProcTex.flat(Color("fbe7c4")),false)
			room._point("book", tr("Поднять тетрадь"), _ticket.position, Vector3(.57,.53,.74))
			Game.prepare_voice(_voice, "p_report")
			_reflection = Double.new()
			_reflection.headlamp_on = false
			_reflection.position = Vector3(0,0,-5.51)
			_reflection.rotation.y = PI
			add_child(_reflection)
			_reflection.remove_from_group("day_objects")
			_reflection.hide()
		"seal":
			_gate()
			_line.text = tr("С той стороны кто-то дёргает засов. Моя рука ещё на ключе.")
		_:
			flat = Apartment.new()
			add_child(flat)
			flat.hang_sheet(Game.path_marks)
			flat.worker.visible = branch == "report" or Game.answered_door
			flat.worker.position = Vector3(-1.03,0,.19)
			flat.worker.rotation.y = 1.1
			if branch == "report":
				start = Vector3(0,.04,-3.69)
				_line.text = tr("У Машиной кровати человек в моей куртке. Руки пахнут железом.")
				room._point("shoulder", tr("Коснуться плеча"),flat.worker.position + Vector3.UP*1.22,Vector3(.71,1.46,.65))
			else:
				_pencil()
				_line.text = tr("По полу что-то катится от зелёной двери.")
	room.used.connect(_use)
	add_child(player)
	player.camera.current = true
	player.reset_for_day(to_global(start), PI if branch == "report" else 0.0, 100)
	player.debug_look(-.16, -.25 if branch == "report" else 0.0)
	player.archive_kit = true
	player.bolts = 0
	player.flashlight_on = false
	player.floor_sound = "steel" if branch in ["train","seal"] else "boards"


func _gate() -> void:
	room._hall(1.7,5.6,3.2,"concrete_wet","paint_wall")
	room._lamp(Vector3(0,2.88,2.1),"d9aa70",6,2.8)
	room._lamp(Vector3(0,2.88,-4.2),"6a99a8",5,2.0)
	room._sign(Vector3(0,2.35,-1.89),2.65,tr("ВЫХОД   /   ПУТЬ 08"))
	Geo.solid(self, Vector3(0,1.5,-2.14), Vector3(3.4,3,.18))
	for i in range(-8,9):
		Geo.cylinder(self,Vector3(i*.20,1.5,-2.1),.029,3,room._steel)
	for y in [.24,1.2,2.18,2.94]:
		Geo.box(self,Vector3(0,y,-2.08),Vector3(3.4,.11,.08),room._iron,false)
	Geo.box(self,Vector3(0,1.2,-1.97),Vector3(.68,.35,.13),room._steel,false)
	_lock = Node3D.new()
	add_child(_lock)
	_lock.position = Vector3(0,1.2,-1.88)
	Geo.box(_lock,Vector3(0,0,.085),Vector3(.057,.062,.18),room._gold,false)
	Geo.box(_lock,Vector3(0,0,.18),Vector3(.07,.25,.055),room._gold,false)
	room._point("key",tr("Сломать ключ в замке"),_lock.position,Vector3(.81,.75,.41))
	_reflection = Double.new()
	_reflection.position = Vector3(0,0,-4.64)
	_reflection.rotation.y = PI
	add_child(_reflection)
	_reflection.remove_from_group("day_objects")
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("acdcf1")
	_lamp.position = Vector3(.69,1.95,-3.54)
	_lamp.omni_range = 3.2
	_lamp.light_energy = 2.0
	add_child(_lamp)


func _pencil() -> void:
	_ticket = Geo.box(self,Vector3(0,.05,-4.92),Vector3(.38,.008,.52),ProcTex.flat(Color("fff3dc")),false)
	var blue := ProcTex.flat(Color("213975"))
	var path := PackedVector2Array([Vector2(-.11,-.16),Vector2(.016,-.16),Vector2(.012,-.037),Vector2(.13,.027),Vector2(.136,.076),Vector2(-.12,.08),Vector2(-.11,-.16)])
	for j in 3:
		path.append_array([Vector2(-.032,-.116+.035*j),Vector2(.043,-.092+.035*j)])
	for j in range(1,path.size()):
		if j in [7,9,11]:
			continue
		var a := Vector3(path[j-1].x,.008,path[j-1].y)
		var b := Vector3(path[j].x,.008,path[j].y)
		Geo.cylinder(_ticket,(a+b)*.5,.004,a.distance_to(b),blue,Basis(Quaternion(Vector3.UP,a.direction_to(b))))
	var note := Geo.label(_ticket,Vector3(0,.012,.118),tr("ПАПА"),0,41,Color("193360"),false,.0012)
	note.rotation.x = -PI/2
	note.font = HudWidgets.hand()
	Geo.cylinder(_ticket,Vector3(.04,.021,.167),.014,.29,ProcTex.flat(Color("2649ed")),Basis(Vector3.BACK,1.27))
	create_tween().tween_property(_ticket,"position:z",-3.03,1.7).set_trans(Tween.TRANS_SINE)
	room._point("pencil",tr("Подобрать карандаш"), Vector3(0,.19,-3.03), Vector3(.74,.37,.69))


func _speak(id: String) -> void:
	Game.prepare_voice(_voice, id)
	_voice.play()


func _use(id: String) -> void:
	if _done or not room.points.has(id):
		return
	room.consume(id)
	match id:
		"book":
			_ticket.hide()
			_reflection.show()
			Game.play_ui(Sfx.paper())
			_voice.play()
			player.cover_mouth = true
			_line.text = tr("Из динамика мой голос. Он переводит дыхание вместе со мной.")
			room.points.stop.collision_layer = 2
			return
		"stop":
			_voice.stop()
			_reflection.hide()
			Game.play_ui(Sfx.scrape())
			_speak("d_bedroom")
			_line.text = tr("— Следующая остановка… детская.")
			Game.play_ui(Sfx.rumble(), -5.0)
		"key":
			Game.play_ui(Sfx.clank())
			var turn := create_tween()
			turn.tween_property(_lock,"rotation:z",1.58,.26)
			turn.tween_property(_lock,"position:y",.04,.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			turn.tween_property(_lamp,"light_energy",.0,.38)
			turn.tween_callback(_reflection.hide)
			create_tween().tween_property(_reflection,"position:z",-5.2,1.37)
			_line.text = tr("Он ушёл по рельсам. В его каске горит мой фонарь.")
		"shoulder":
			flat.worker.hide()
			_speak("p_home")
			Game.play_ui(Sfx.door_tap(true))
			_line.text = tr("Принял смену. Можешь идти домой.")
		"pencil":
			_ticket.hide()
			Game.play_ui(Sfx.paper())
			_speak("m_pencil")
			_line.text = tr("«Опять развязался». Сзади щёлкнул выключатель.")
			if Game.answered_door:
				flat.worker.rotation.y = PI
			for child in flat.get_children():
				if child is OmniLight3D and child.position.x > 2:
					child.hide()
			room._point("bed",tr("Сесть у кровати"),Vector3(-2.2,.73,.60),Vector3(.96,1.13,1.82))
			return
		"bed":
			_dot.hide()
			player.hide()
			_lace = preload("res://scripts/channel/shoelace.gd").new()
			_lace.position = Vector3(-.84,.031,.78)
			_lace.visitor = Game.answered_door
			add_child(_lace)
			if Game.answered_door:
				flat.worker.hide()
				Game.play_ui(Sfx.step())
				_speak("m_other")
				_line.text = tr("— Тише. Другой папа в кухне спит.")
			elif Meta.operation_paid():
				_speak("m_race_end")
				_line.text = tr("— После больницы от лифта наперегонки. На этот раз без форы.")
			else:
				_speak("m_morning")
				_line.text = tr("Пап, у тебя опять спина затекла?")
	_done = true
	player.input_locked = true
	player.hands.stop(player)
	var hold := maxf(4.1,_voice.stream.get_length()+.25) if _voice.playing else 4.1
	await get_tree().create_timer(hold, false).timeout
	finished.emit()


func _process(delta: float) -> void:
	_time += delta
	_prompt.text = ""
	if not _done and is_instance_valid(player._target):
		_prompt.text = KeyLayout.hint(player._target.get_prompt(player))
	if branch == "train":
		if not _done:
			room.animate(delta,player)
		if _reflection.visible and not _done:
			if Input.is_action_pressed("jump"):
				_line.text = tr("Под ладонью дрожат губы. В вагоне тишина.")
			elif _time > 12.0:
				_line.text = KeyLayout.hint(tr("[Пробел] Прикрыть рот ладонью"))
			_voice.volume_db = Game.voice_gain(_voice.stream.resource_path) + (-34 if Input.is_action_pressed("jump") else -1)
			if not _voice.playing:
				_voice.play()
			_reflection.visible = player.position.z > -4.0
			if not _reflection.visible:
				_voice.stop()
				player.cover_mouth = false
				_line.text = tr("Стоп-кран у торцевой двери. Справа.")
	elif branch == "seal" and not _done:
		_reflection.position.z = minf(-2.65,-4.64 + _time * .45)
		_lock.rotation.z = .06 * sin(_time*23.0)
