extends Control
## Игрок остаётся в основной сцене. Реконструкция имеет свою камеру,
## свой отсчёт времени и не выдаёт предметов или отметок о прохождении.
signal finished
const Booth := preload("res://scripts/archive/console.gd")
const Location := preload("res://scripts/archive/location.gd")
const Docs := preload("res://scripts/archive/documents.gd")
enum Phase { KNOCK, BREAK, LIGHT, TURN, RELEASE, REPORT, LOOK, DONE }

var incident := false
var rhythm := Vector2.ZERO
var phase := Phase.KNOCK
var stage := Location.new()
var _view := SubViewport.new()
var _voice := AudioStreamPlayer.new()
var _sound := AudioStreamPlayer.new()
var _hint: Label
var _spoken: Label
var _tool: Node3D
var _worker: Double
var panel: Booth
var _flood: MeshInstance3D
var _hits := 0
var _step := 0.0
var _busy := false
var _pov := Vector3(0,1.52,5.8)
var _angle := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.own_world_3d = true
	_view.audio_listener_enable_3d = true
	add_child(_view)
	var screen := TextureRect.new()
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.texture = _view.get_texture()
	add_child(screen)
	resized.connect(_resize)
	_resize()
	_view.add_child(stage)
	add_child(_sound)
	_sound.max_polyphony = 4
	_sound.volume_db = -14
	add_child(_voice)
	_voice.bus = "Voice"
	_voice.finished.connect(func(): _spoken.text = "")
	var caption := HudWidgets.Caption.new(self,.068,StationUI.GOLD)
	caption.text = (tr("17.10.1986    /    Дежурный у выхода") if incident else tr("14.03.1979    /    Бригадир Гусев")) + "     ·     " + tr("Esc — в архив")
	_hint = HudWidgets.Caption.new(self,.925 if incident else .89)
	_spoken = HudWidgets.Caption.new(self,.78,Color("ffdc9b"))
	var dot := ColorRect.new()
	dot.color = Color("fff3cad4")
	dot.size = Vector2(4,4)
	dot.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_KEEP_SIZE)
	add_child(dot)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if incident:
		_booth()
	else:
		stage.pit()
		_hammer()
		_say("pit_move",Docs.PIT.pit_move)
	_motion(0)


func _resize() -> void:
	_view.size = Vector2i(size * minf(1.0,1280.0/maxf(1,size.x)))


func _hammer() -> void:
	_tool = Node3D.new()
	stage.eye.add_child(_tool)
	_tool.position = Vector3(.225,-.277,-.50)
	_tool.rotation.z = -.18
	var edge := ProcTex.flat(Color("aa9f87"),.42,.56)
	var wrap := ProcTex.kit("rubber_mat")
	var axis := Basis(Vector3.RIGHT,PI*.5)
	Geo.cylinder(_tool,Vector3(0,.13,0),.018,.4,stage.wood)
	for i in 9:
		Geo.cylinder(_tool,Vector3(0,-.056+.018*i,0),.022,.017,wrap)
	Geo.cylinder(_tool,Vector3(0,.237,0),.025,.06,stage.iron)
	Geo.box(_tool,Vector3(0,.29,0),Vector3(.072,.078,.133),stage.iron,false)
	Geo.cylinder(_tool,Vector3(0,.29,-.074),.032,.035,stage.iron,axis)
	Geo.cylinder(_tool,Vector3(0,.29,-.103),.046,.034,stage.iron,axis)
	Geo.cylinder(_tool,Vector3(0,.29,-.122),.044,.006,edge,axis)
	Geo.box(_tool,Vector3(0,.29,.087),Vector3(.071,.052,.043),stage.iron,false)
	Geo.box(_tool,Vector3(0,.29,.118),Vector3(.071,.023,.026),edge,false)
	Geo.cylinder(_tool,Vector3(0,.33,0),.016,.008,stage.wood)
	Geo.box(_tool,Vector3(0,.335,0),Vector3(.028,.004,.005),edge,false)
	var palm := WorkHands.make_glove(false)
	_tool.add_child(palm)
	palm.position = Vector3(0,.045,0)


func _booth() -> void:
	phase = Phase.RELEASE
	_pov = Vector3(0,1.47,3.75)
	_angle.y = -.045
	stage.exit_hall()
	_worker = stage.worker(Vector3(0,0,-2.16),PI,"47")
	_worker.dress_passenger()
	panel = Booth.new()
	stage.add_child(panel)
	panel.speaker.finished.connect(func(): _spoken.text = "")
	_flood = MeshInstance3D.new()
	var water := PlaneMesh.new()
	water.size = Vector2(7.8,11)
	water.subdivide_width = 64
	water.subdivide_depth = 92
	_flood.mesh = water
	_flood.position = Vector3(0,-.04,-.7)
	_flood.material_override = ShaderMaterial.new()
	_flood.material_override.shader = preload("res://scripts/channel/water.gdshader")
	_flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flood.hide()
	stage.add_child(_flood)
	_hint.text = KeyLayout.hint(tr("E — пропустить последнего. В списке 47 человек."))


func _say(id: String, words: String) -> void:
	Game.prepare_voice(_voice,id)
	_voice.play()
	_spoken.text = tr(words)


func _fx(stream: AudioStream) -> void:
	_sound.stream = stream
	_sound.play()


func control(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var amount := Player.MOUSE_SENS * float(Settings.get_value("mouse_sens"))
		_angle.x -= motion.relative.x * amount
		_angle.y = clampf(_angle.y + motion.relative.y * amount * (1 if Settings.get_value("invert_y") else -1),-1.3,1.3)
		return
	if _busy:
		return
	if phase == Phase.REPORT and event.is_action_pressed("inspect"):
		_report(true)
		return
	if not event.is_action_pressed("interact"):
		return
	match phase:
		Phase.KNOCK, Phase.BREAK:
			if _at_wall():
				_strike()
		Phase.LIGHT:
			if _at_lamp():
				_take()
		Phase.RELEASE: _release()
		Phase.REPORT: _report(false)
		Phase.DONE: finished.emit()


func _at_wall() -> bool:
	return _pov.z <= 1.48 and _facing(Vector3(0,1.36,0),.68)


func _at_lamp() -> bool:
	return _pov.z < -1.65 and _facing(stage.lamp.position,.55)


func _facing(pos: Vector3, threshold: float) -> bool:
	return -stage.eye.basis.z.dot(stage.eye.position.direction_to(pos)) > threshold


func _process(delta: float) -> void:
	_motion(delta)
	if _busy:
		return
	match phase:
		Phase.KNOCK, Phase.BREAK:
			if not _at_wall():
				_hint.text = tr("%s — подойди к кладке и посмотри прямо на неё") % KeyLayout.movement()
			elif phase == Phase.KNOCK:
				_hint.text = KeyLayout.hint(tr("E — постучать")) + "   %d / 3" % _hits
			else:
				_hint.text = KeyLayout.hint(tr("E — разбить кладку")) + "   %d / 4" % _hits
		Phase.LIGHT:
			_hint.text = KeyLayout.hint(tr("E — выкрутить лампу")) if _at_lamp() else tr("Пройди через пролом к горящей лампе.")
		Phase.TURN, Phase.LOOK:
			if _facing(_worker.position+Vector3.UP*1.52,.83):
				if phase == Phase.TURN:
					_say("pit_back",Docs.PIT.pit_back)
				phase = Phase.DONE
				_hint.text = KeyLayout.hint(tr("E — вернуть плёнку в архив"))


func _motion(delta: float) -> void:
	var bob := 0.0
	if not incident:
		var axis := Input.get_vector("move_left","move_right","move_forward","move_back")
		var v := Vector3(axis.x,0,axis.y).rotated(Vector3.UP,_angle.x)
		var prev := _pov
		_pov += v * minf(delta,.08) * 2.45
		_pov.x = clampf(_pov.x,-1.2,1.2)
		_pov.z = minf(_pov.z,6.53)
		if phase in [Phase.KNOCK,Phase.BREAK]:
			_pov.z = maxf(_pov.z,.64)
		elif phase == Phase.LIGHT:
			_pov.z = maxf(_pov.z,-2.71)
			if absf(_pov.z) < .44 and absf(_pov.x) > .42:
				if absf(prev.z) >= .44:
					_pov.z = signf(prev.z)*.44
				else:
					_pov.x = clampf(_pov.x,-.42,.42)
		else:
			_pov.z = clampf(_pov.z,-4.75,-1.44)
		_step += _pov.distance_to(prev)
		if _step >= .83:
			_step -= .83
			_fx(Sfx.step())
		bob = sin(_step*TAU/.83) * .023
		stage.eye.position = _pov + Vector3.UP*bob
	else:
		stage.eye.position = _pov
		_angle.x = clampf(_angle.x,-.52,.52)
		_angle.y = clampf(_angle.y,-.46,.39)
	stage.eye.rotation = Vector3(_angle.y,_angle.x,0)


func _strike() -> void:
	_busy = true
	_hits += 1
	var rest := _tool.position
	var hammer := create_tween()
	hammer.tween_property(_tool,"rotation:x",.46,.11)
	hammer.tween_property(_tool,"rotation:x",-1.27,.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hammer.parallel().tween_property(_tool,"position",rest+Vector3(-.10,.03,-.08),.10)
	hammer.tween_callback(func():
		if phase == Phase.KNOCK:
			_fx(Sfx.door_tap())
		else:
			_fx(Sfx.clank())
			_break_course(stage.wall[_hits-1]))
	hammer.tween_property(_tool,"rotation:x",0,.23)
	hammer.parallel().tween_property(_tool,"position",rest,.23)
	if phase == Phase.KNOCK and _hits == 3:
		_hint.text = tr("Слушай.")
		hammer.tween_interval(.69)
		hammer.tween_callback(func():
			_fx(Sfx.door_tap(true))
			stage.lamp.hide())
		hammer.tween_interval(.51)
		hammer.tween_callback(func():
			phase = Phase.BREAK
			_hits = 0
			stage.lamp.show()
			_say("pit_break",Docs.PIT.pit_break))
	elif phase == Phase.BREAK and _hits == 4:
		hammer.tween_interval(.38)
		hammer.tween_callback(func():
			phase = Phase.LIGHT
			_tool.hide())
	hammer.tween_callback(func(): _busy = false)


func _break_course(row: Node3D) -> void:
	# Высота определяет время падения. Осколки летят от удара за стену.
	for piece: MeshInstance3D in row.find_children("*","MeshInstance3D",false,false):
		var p := piece.position
		var h := maxf(.01,piece.global_position.y-.125)
		var duration := sqrt(2.0*h/9.81)
		var slide := Vector3(p.x*.9,0,-1.7-p.y*1.6)
		var turn := p.x*1.69+p.y
		var drop := create_tween()
		drop.tween_method(func(t: float):
			piece.position = p + slide*t - Vector3.UP*4.905*t*t
			piece.rotation = Vector3(t/duration*PI*.5,turn*t,0),0.0,duration,duration)
		drop.tween_property(piece,"position",p + slide*duration - Vector3.UP*h + Vector3.FORWARD*.11,.12)
	for label in row.find_children("*","Label3D",false,false):
		label.hide()


func _take() -> void:
	phase = Phase.TURN
	stage.lamp.hide()
	stage.bulb_light.hide()
	_fx(Sfx.click())
	_say("pit_bulb",Docs.PIT.pit_bulb)
	_spoken.text = tr("Петров за стеной") + "   /   " + _spoken.text
	_hint.text = ""
	_worker = stage.worker(Vector3(0,0,.91),0.0,"П")
	_worker.hide()
	var knock := AudioStreamPlayer3D.new()
	stage.add_child(knock)
	knock.position = Vector3(.23,1.22,.91)
	knock.unit_size = 3
	knock.volume_db = -10
	knock.stream = Sfx.door_tap()
	knock.max_polyphony = 3
	_busy = true
	var echo := create_tween()
	echo.tween_interval(_voice.stream.get_length()+.27)
	echo.tween_callback(func():
		_worker.show()
		knock.play()
		_hint.text = tr("[Стук за спиной]"))
	for pause in [rhythm.x, rhythm.y]:
		echo.tween_interval(clampf(pause,.12,1.8))
		echo.tween_callback(knock.play)
	echo.tween_interval(.4)
	echo.tween_callback(func(): _busy = false)
	echo.tween_interval(3.0)
	echo.tween_callback(func():
		if phase == Phase.TURN:
			_hint.text = tr("Обернись."))


func _release() -> void:
	_busy = true
	_hint.text = tr("Следи за счётчиком.")
	var t := create_tween()
	t.tween_property(stage.gate,"rotation:y",PI*.5,.34)
	t.tween_method(_pass,0.0,1.0,2.4)
	t.tween_callback(func():
		stage.counter.text = "047"
		_fx(Sfx.tick()))
	t.tween_property(stage.gate,"rotation:y",0.0,.41)
	t.tween_callback(func():
		phase = Phase.REPORT
		_busy = false
		_hint.text = KeyLayout.hint(tr("E — доложить о выходе 47    /    Q — вынуть штекер")))


func _pass(progress: float) -> void:
	_worker.position.z = lerpf(-2.16,1.95,progress)
	_worker.position.x = smoothstep(.56,1.0,progress)*3.54
	_worker.rotation.y = PI - smoothstep(.55,.93,progress)*1.5
	(_worker as Double).playback_step(sin(progress*TAU*3)*.51)


func _broadcast(disconnect: bool) -> void:
	var words := "Вышли все сорок семь. Закрывайте выход."
	_hint.text = ""
	if disconnect:
		panel.relay()
		Game.prepare_voice(panel.speaker,"gate_count")
		panel.speaker.play()
		_spoken.text = tr("[Громкоговоритель слева]") + " " + tr(words)
	else:
		_say("gate_count",words)


func _report(disconnect: bool) -> void:
	_busy = true
	_worker.queue_free()
	_worker = stage.worker(Vector3(0,0,-3.3))
	var tag := Node3D.new()
	_worker.add_child(tag)
	tag.position = Vector3(.098,1.34,-.177)
	tag.rotation.y = PI
	Booth.emblem(tag,Vector3.ZERO,.87)
	_worker.hide()
	_hint.text = ""
	panel.reach(disconnect)
	var t := create_tween()
	t.tween_interval(.28)
	t.tween_callback(func():
		panel.transmit(disconnect)
		_fx(Sfx.click())
		_hint.text = tr("Микрофон отключён.") if disconnect else tr("Канал открыт."))
	if disconnect:
		t.tween_interval(1.22)
	t.tween_callback(_flood.show)
	t.tween_property(_flood,"position:y",.17,1.5)
	t.parallel().tween_callback(_broadcast.bind(disconnect)).set_delay(.3)
	t.tween_callback(func():
		_worker.show()
		stage.blackout()
		stage.clock.text = "05:48"
		_fx(Sfx.unlock()))
	t.tween_property(stage.gate,"rotation:y",PI*.5,.31)
	t.tween_method(func(w: float):
		_worker.position.z = lerpf(-3.3,1.34,w)
		_flood.material_override.set_shader_parameter("wake",Vector2(0,_worker.position.z))
		(_worker as Double).playback_step(sin(w*TAU*3)*.45),0.0,1.0,2.75)
	t.tween_callback(func():
		panel.stop()
		stage.counter.text = "048"
		stage.counter.modulate = Color("ff7043")
		_fx(Sfx.clank())
		_say("gate_who","Вижу вас наверху. А кто тогда у вас в будке?")
		phase = Phase.LOOK
		_hint.text = tr("Посмотри на человека у стекла.")
		_busy = false)
	t.tween_property(stage.gate,"rotation:y",0.0,.39)
	t.parallel().tween_property(_worker,"reach",.83,.57)
