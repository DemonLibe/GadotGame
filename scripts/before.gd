extends Node3D
## До смены. Игрок оставляет свой ритм дома, а затем слышит его под землёй.
var player := Player.new()
var room := ChannelRoom.new()
var flat := Apartment.new()
var _ui := CanvasLayer.new()
var _task: Label
var _answer: Label
var _prompt: Label
var _fade := ColorRect.new()
var _taps := 0
var _gap := 0.0
var _intervals := Vector2.ZERO
var _supper := false
var _ready_to_leave := false
var _leaving := false
var _bowl := Node3D.new()
var _lamp: OmniLight3D
var _call := AudioStreamPlayer3D.new()
var _reply_left := 0.0


func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_energy = 0.32
	world.environment.ambient_light_color = Color("dfc9aa")
	add_child(world)
	add_child(flat)
	flat.worker.hide()
	add_child(_call)
	_call.bus = "Voice"
	_call.position = Vector3(-2.16,.85,.58)
	_call.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_call.panning_strength = .64
	Game.prepare_voice(_call, "m_call")
	_call.play()
	for side in [-1,1]:
		ExtModels.fixture(flat,"work_boot",Vector3(.85+side*.12,.008,-4.33),PI + .17*side)
	add_child(room)
	add_child(player)
	player.camera.current = true
	player.reset_for_day(Vector3(0, 0.03, 3.46), 0.28, 100)
	player.flashlight_on = false
	player.archive_kit = true
	player.bolts = 0
	player.batteries = 0
	player.debug_look(-0.15, 0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Main.add_postfx(self)
	add_child(_ui)
	_ui.layer = 5
	# Тёплая тарелка и ложка. У кровати остаётся свободный проход.
	Geo.box(self, Vector3(-1.18, 0.34, 1.12), Vector3(0.7, 0.68, 0.64), ProcTex.kit("wood"))
	add_child(_bowl)
	_bowl.position = Vector3(1.95, 0.84, -0.40)
	var china := ProcTex.flat(Color("c3dbcd"))
	Geo.cylinder(_bowl, Vector3.UP*0.055, 0.164, 0.103, china)
	Geo.cylinder(_bowl, Vector3.UP*0.113, 0.184, 0.022, china)
	Geo.cylinder(_bowl, Vector3.UP*0.125, 0.157, 0.005, ProcTex.flat(Color("d47729")))
	Geo.box(_bowl, Vector3(0.129,0.154,0), Vector3(0.25,0.014,0.025), ProcTex.flat(Color("b2b7c1")), false, Basis(Vector3.BACK,0.36))
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(-1.65, 1.31, 1.15)
	_lamp.light_color = Color("ffd97c")
	_lamp.light_energy = 0.26
	_lamp.omni_range = 2.45
	add_child(_lamp)
	room._point("dinner", _bowl_hint(), _bowl.position + Vector3.UP*0.12, Vector3(.56,.36,.48))
	room._point("bed", tr("Поговорить с Машей"), Vector3(-2.16,.85,.58), Vector3(1.15,1.52,2.1))
	room._point("exit", tr("К двери"), Vector3(0,1.08,-4.75), Vector3(1.06,2.16,.14))
	room.used.connect(_use)
	ChannelRoom.caption(_ui, .055, 21, Color("f5bc63")).text = tr("21:10     /     ДОМА     /     КВАРТИРА 48")
	_task = ChannelRoom.caption(_ui, .122, 18)
	_task.text = tr("Отнеси Маше ужин. Тарелка на комоде у лампы.")
	_prompt = ChannelRoom.caption(_ui, .61, 19, Color("ffcd84"))
	_answer = HudWidgets.Caption.new(_ui,.81,Color("fff3db"))
	_answer.text = tr("Папа?.. Папа, ты где?")
	_call.finished.connect(func():
		if room.points.has("dinner") and not _leaving and _call.stream.resource_path.ends_with("m_call.ogg"):
			_reply("m_shoe",tr("— Пап, у тебя опять шнурок развязался. Я вижу.")))
	ChannelRoom.caption(_ui, .5, 23).text = "·"
	ChannelRoom.caption(_ui, .946, 15, Color("bbc0bb")).text = KeyLayout.hint(tr("WASD — идти    /    E — действие    /    Esc — сразу на смену"))
	_ui.add_child(_fade)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_fade, "color:a", 0.0, .8)


func _bowl_hint() -> String:
	return tr("Взять тарелку")


func _process(delta: float) -> void:
	_reply_left = maxf(0.0,_reply_left - delta)
	_gap += delta
	_prompt.text = ""
	if not _leaving and is_instance_valid(player._target):
		_prompt.text = KeyLayout.hint(player._target.get_prompt(player))


func _reply(id: String, line: String) -> void:
	_answer.text = line
	Game.prepare_voice(_call, id)
	_call.panning_strength = .64 if id.begins_with("m_") else 0.0
	_reply_left = _call.stream.get_length()
	_call.play()


func _use(id: String) -> void:
	if _leaving:
		return
	match id:
		"dinner":
			room.consume(id)
			_bowl.reparent(player.camera, false)
			_bowl.position = Vector3(.26,-.32,-.57)
			room.points.bed.hint = tr("Поставить ужин у кровати")
			_task.text = tr("Отнеси тарелку к кровати.")
			_reply("m_bell",tr("— А если я усну? Звонок ведь опять сломан."))
		"bed":
			if room.points.has("dinner"):
				_reply("m_dinner",tr("— Суп ещё тёплый? Он там, у лампы."))
				return
			if _supper:
				return
			_supper = true
			room.consume(id)
			_bowl.reparent(self, false)
			_bowl.position = Vector3(-1.18,.68,1.12)
			_reply("m_three",tr("— Давай так. Ты три раза. Я один. Только дай мне дойти."))
			room.points.exit.hint = tr("Постучать")
			var paper := flat.divider.get_node("Steps") as Node3D
			room._point("drawing", tr("Взять Машин рисунок на смену"), room.to_local(paper.global_position) + Vector3.BACK*.04, Vector3(1.24,.81,.11))
			_task.text = tr("Можно взять рисунок над кроватью. Покажи свой стук на зелёной двери.")
		"drawing":
			if not room.points.has(id):
				return
			room.consume(id)
			flat.divider.get_node("Steps").hide()
			Game.took_sheet = true
			Game.play_ui(Sfx.paper())
			if Game.home_signal:
				Game.save_day(1)
			else:
				_task.text = tr("Покажи Маше свой стук на зелёной двери.")
		"exit":
			if not _supper:
				_reply("p_supper",tr("Сначала ужин. Обещал."))
			elif _ready_to_leave:
				_leave()
			elif _taps < 3:
				_tap()


func _tap() -> void:
	if _taps > 0:
		_intervals[_taps-1] = clampf(_gap,0.16,1.8)
	_gap = 0
	_taps += 1
	Game.play_at(Sfx.door_tap(), room.points.exit.position)
	room.points.exit.hint = tr("Постучать") + "   %d / 3" % _taps
	if _taps != 3:
		return
	Game.knock = _intervals
	Game.home_signal = true
	Game.save_day(1)
	_task.text = ""
	# Даже при быстрых нажатиях Маша успевает договорить про четвёртый удар.
	room.points.exit.hint = "…"
	create_tween().tween_callback(_answer_knock).set_delay(maxf(2.4, _reply_left + .18))


func _answer_knock() -> void:
	if _leaving:
		return
	Game.play_at(Sfx.door_tap(true), _lamp.position)
	var glow := create_tween()
	glow.tween_property(_lamp,"light_energy",1.3,.12)
	glow.tween_property(_lamp,"light_energy",.34,.5)
	_reply("m_race",tr("— Слышал? А утром от лифта наперегонки. Я дам тебе фору."))
	_ready_to_leave = true
	room.points.exit.hint = tr("Уйти на смену")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	_call.stop()
	player.input_locked = true
	Game.pending_day = 1
	await create_tween().tween_property(_fade,"color:a",1.0,.62).finished
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _exit_tree() -> void:
	ExtModels.clear_templates()
