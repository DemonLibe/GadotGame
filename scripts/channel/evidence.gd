class_name EvidenceRoom
extends ChannelRoom
## Помещения на пути из убежища. Все источники, включая экран проявителя, живут одну комнату.
signal tape_glitch

var breakers := 0
var side_door: Node3D
var path_marks := 0
var side_pilot: MeshInstance3D
var screen: MeshInstance3D
var counter: Label3D
var total_known := false
var witness: Double
const Rider := preload("res://scripts/channel/rider.gd")
var passengers: Array[Rider] = []
var car_lamps: Array[OmniLight3D] = []
var _red_light: OmniLight3D
var _needle: Node3D
var _pilot: MeshInstance3D
var reveal_time := 8.5
var _floor_display: Label3D
var _apparition := false
var _clock := 0.0
var _reels: Array[Node3D] = []
var _dial: Label3D
var _playback: Tween
var _blink := 0.0
var _place: int
var express := false
var _streaks: Array[Node3D] = []
var _ripple: MeshInstance3D
var _pulse := 1.0


func build(index: int) -> Vector3:
	_place = index
	match index:
		6:
			_records()
			return Vector3(0, 0.03, 5.3)
		7:
			_carriage()
			return Vector3(0, 0.03, 5.78)
		_:
			_landing()
			return Vector3(0, 0.03, 4.65)


func _records() -> void:
	_hall(4.4, 6.4, 3.65, "linoleum", "paint_wall")
	for side in [-1, 1]:
		for z in [-4.7, -2.72, 0.69, 2.67, 4.65]:
			var shelf := Vector3(side * 3.91, 0, z)
			ExtModels.fixture(self, "records_rack", shelf, -side * PI / 2)
			Geo.solid(self, shelf + Vector3.UP * 1.08, Vector3(0.61, 2.16, 1.54))
		for z in [1.32, 3.96]:
			var shelf := Vector3(side * 1.88, 0, z)
			ExtModels.fixture(self, "archive_shelf", shelf, -side * PI / 2)
			Geo.solid(self, shelf + Vector3.UP, Vector3(0.66, 2.0, 2.0))
		var x: float = side * 2.94
		Geo.cylinder(self, Vector3(x, 3.19, 0), 0.076, 12.8, _iron, _axis)
		if side < 0:
			poster(self, Vector3(x, 1.83, -6.36), 0, tr("НЕ ОСТАВЛЯЙ ПОСТ"))
	_lamp(Vector3(0, 3.21, 3.9), "66868c", 6, 2.2)
	_lamp(Vector3(0, 3.21, -1.32), "ffd59c", 6, 2.5, true)
	_lamp(Vector3(0, 3.21, -5.7), "992d22", 4, 1.85)
	_exit_door(-6.4, tr("ШЛЮЗ  /  НАСОСНАЯ"))
	_sign(Vector3(2.83,2.58,-6.18), 2.26, tr("ПЕШКОМ  /  48"))
	Geo.box(self,Vector3(2.83,1.15,-6.33),Vector3(1.48,2.3,.09),_iron,false)
	side_door = Node3D.new()
	add_child(side_door)
	side_door.position = Vector3(3.49,0,-6.21)
	Geo.box(side_door,Vector3(-.66,1.13,0),Vector3(1.32,2.26,.12),ProcTex.kit("wood",Color("315d4a")),false)
	Geo.box(side_door,Vector3(-1.13,1.05,.11),Vector3(.22,.06,.12),_gold,false)
	var path := preload("res://scripts/props/step_sheet.gd").new()
	path.marks = path_marks
	path.scale = Vector3.ONE*.77
	path.position = Vector3(-.66,1.55,.09)
	side_door.add_child(path)
	side_pilot = Geo.sphere(side_door,Vector3(-1.13,1.21,.09),.043,ProcTex.emissive(Color("f2533b"),1.4))
	_point("walk",tr("Открыть дверь с рисунком"),Vector3(2.83,1.13,-6.08),Vector3(1.4,2.26,.19))
	# Свободные обходы щита справа и слева.
	Geo.box(self, Vector3(0, 1.23, -2.74), Vector3(3.83, 2.46, 0.39), _steel)
	Geo.box(self, Vector3(0, 1.24, -2.523), Vector3(3.63, 2.24, 0.041), _iron, false)
	_sign(Vector3(0, 2.685, -2.59), 3.75, tr("ОТДЕЛ 08    /    УЧЁТ ЭВАКУИРОВАННЫХ"))
	ExtModels.fixture(self, "exit_counter", Vector3(-0.56, 1.97, -2.48))
	counter = Geo.label(self, Vector3(-0.56, 1.965, -2.319), "0 4 6", 0, 54, Color("ffce79"), false, 0.004)
	counter.font = HudWidgets.mono()
	Geo.fit_label(counter, 0.53)
	Geo.label(self, Vector3(-1.355, 1.97, -2.48), tr("ПО СПИСКУ\n047"), 0, 44, Color("e1d3ac"), false, 0.0025).font = HudWidgets.mono()
	var ids := ["main", "gate", "lamp"]
	var captions := [tr("I · ВВОД"), tr("II · ШЛЮЗ"), tr("III · ФОТО")]
	var actions := [tr("I — подать питание"), tr("II — цепь шлюза"), tr("III — проявитель")]
	for i in 3:
		var at := Vector3(-1.43 + 0.745 * i, 1.162, -2.45)
		_lever(ids[i], actions[i], at)
		var tag := Geo.label(self, at + Vector3(0, -0.416, 0.105), captions[i], 0, 38, Color("ffd998"), false, 0.002)
		tag.font = HudWidgets.oswald(600)
		Geo.fit_label(tag, 0.572)
	Geo.box(self, Vector3(1.122, 1.413, -2.457), Vector3(1.053, 1.342, 0.117), _gold, false)
	Geo.box(self, Vector3(1.122, 1.432, -2.388), Vector3(0.96, 1.229, 0.038), _iron, false)
	Geo.label(self, Vector3(1.115, 0.585, -2.392), "17.10.1986    /    05:48", 0, 33, Color("fbd086"), false, 0.002).font = HudWidgets.mono()
	_point("film", tr("Забрать снимок"), Vector3(1.122, 1.41, -2.325), Vector3(0.95, 1.1, 0.14))
	_developer()
	_recorder()
	# Плёнка доступна с лицевой стороны щита, независимо от его питания.
	var sleeve := Geo.box(self,Vector3(-.68,1.667,-2.45),Vector3(.58,.195,.073),ProcTex.kit("paper",Color("d9b98a")),false)
	Geo.label(sleeve,Vector3(0,0,.044),tr("ПЛЁНКА  /  86"),0,28,Color("451f11"),false,.0023).font = HudWidgets.mono()
	_point("reel",tr("Просмотреть плёнку у турникета"),Vector3(-.68,1.667,-2.38),Vector3(.59,.2,.096))
	# Одно питание и две ветви. Амперметр отклоняется при включении нагрузки.
	var wire := ProcTex.flat(Color("c07b3e"))
	Geo.box(self, Vector3(-.69,.55,-2.445),Vector3(1.51,.018,.02),wire,false)
	for x in [-1.43,-.685,.06]:
		Geo.box(self, Vector3(x,.60,-2.445),Vector3(.013,.12,.02),wire,false)
	var gauge := Vector3(-1.39,1.52,-2.43)
	Geo.box(self, gauge, Vector3(.43,.21,.03),ProcTex.flat(Color("e5d6b3")),false)
	_needle = Node3D.new()
	add_child(_needle)
	_needle.position = gauge + Vector3(0,-.088,.023)
	Geo.box(_needle, Vector3(0,.084,0), Vector3(.016,.17,.011), _iron,false)
	_needle.rotation.z = .96
	_pilot = Geo.sphere(self, Vector3(-1.70,1.52,-2.39),.045,ProcTex.emissive(Color("fb4220"),2.0))
	_red_light = OmniLight3D.new()
	_red_light.position = Vector3(1.14, 1.812, -1.75)
	_red_light.light_color = Color("fb3216")
	_red_light.omni_range = 2.5
	add_child(_red_light)
	_red_light.hide()


func _recorder() -> void:
	var body := Geo.box(self,Vector3(-.026,1.982,-2.436),Vector3(.383,.38,.17),_steel,false)
	_point("tape",tr("Прослушать запись поста 08"),body.position+Vector3.BACK*.104,Vector3(.39,.39,.09))
	Geo.box(body,Vector3(0,-.074,.09),Vector3(.323,.099,.025),_iron,false)
	_dial = Geo.label(body,Vector3(0,-.074,.106),"03:40",0,38,Color("fbd67c"),false,.0018)
	_dial.font = HudWidgets.mono()
	for x in [-.087,.087]:
		var spool := Node3D.new()
		body.add_child(spool)
		_reels.append(spool)
		spool.position = Vector3(x,.074,.101)
		Geo.cylinder(spool,Vector3.ZERO,.078,.031,_iron,_axis)
		Geo.cylinder(spool,Vector3.BACK*.018,.063,.007,_gold,_axis)
		for i in 3:
			var a := i*TAU/3
			Geo.cylinder(spool,Vector3(.036*cos(a),.036*sin(a),.023),.015,.005,_iron,_axis)
	Geo.box(body,Vector3(0,-.157,.097),Vector3(.16,.033,.044),_red,false)


## Запись воспроизводится на своём питании. Она не меняет рубильники и доступ к шлюзу.
func rewind_log(rhythm: Vector2, signed_by_hand: bool, cut: bool, lead: float) -> float:
	if _playback and _playback.is_running():
		return 0
	var length := lead + rhythm.x + rhythm.y + 1.46
	for spool in _reels:
		spool.create_tween().tween_property(spool,"rotation:z",TAU*2.0,length).as_relative()
	_playback = create_tween()
	if signed_by_hand:
		Game.play_at(Sfx.paper(),_dial.global_position)
	_playback.tween_interval(lead)
	for i in 3:
		if i > 0:
			_playback.tween_interval(rhythm[i-1])
		_playback.tween_callback(_pulse_log.bind(i+1))
	_playback.tween_interval(.39)
	_playback.tween_callback(func():
		if cut:
			_dial.text = "— —"
			tape_glitch.emit()
		else:
			_dial.text = "08")
	_playback.tween_interval(.65)
	_playback.tween_callback(func():
		var reply := Vector3(1.88,1.26,1.4) if cut else _dial.global_position
		Game.play_at(Sfx.door_tap(true),reply)
		_dial.text = "04" if not cut else "— —"
		if cut and total_known:
			counter.text = "0 4 9")
	_playback.tween_interval(.42)
	_playback.tween_callback(func():
		refresh_counter()
		_dial.text = "03:40")
	return length


func _pulse_log(number: int) -> void:
	_dial.text = "0%d" % number
	Game.play_at(Sfx.door_tap(),_dial.global_position)


func _developer() -> void:
	# Фотокарточка сделана той же моделью обходчика в отдельном мире.
	var plate := SubViewport.new()
	plate.size = Vector2i(336, 424)
	plate.own_world_3d = true
	plate.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(plate)
	var cam := Camera3D.new()
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("ada792")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("b0b3bd")
	cam.environment.ambient_light_energy = 0.86
	cam.position = Vector3(0, 1.461, 1.29)
	cam.fov = 43
	plate.add_child(cam)
	var subject := Double.new()
	subject.headlamp_on = false
	subject.rotation.y = PI
	plate.add_child(subject)
	subject.remove_from_group("day_objects")
	subject.set_process(false)
	var lamp := DirectionalLight3D.new()
	lamp.rotation = Vector3(-0.53, 0.5, 0)
	plate.add_child(lamp)
	for j in 10:
		Geo.box(subject, Vector3(0, 1.05 + j * 0.1, 0.345), Vector3(1.2, 0.012, 0.02), _iron, false)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = plate.get_texture()
	material.albedo_color = Color("efd6aa")
	screen = MeshInstance3D.new()
	var frame := QuadMesh.new()
	frame.size = Vector2(0.912, 1.15)
	frame.material = material
	screen.mesh = frame
	screen.position = Vector3(1.122, 1.445, -2.355)
	add_child(screen)
	screen.hide()
	# При продолжении из меню скелет обходчика не готов в первом кадре.
	# Дожидаемся его отрисовки, обновляем снимок ещё раз и замораживаем.
	RenderingServer.frame_post_draw.connect(plate.set_update_mode.bind(SubViewport.UPDATE_ONCE), CONNECT_ONE_SHOT)


func flip(id: String) -> void:
	var bit: int = {"main": 1, "gate": 2, "lamp": 4}[id]
	breakers ^= bit
	var lever: Array = _switches[id]
	var on := (breakers & bit) != 0
	lever[0].material_override = ProcTex.emissive(Color("58ffd2") if on else Color("ff5927"), 2.4)
	create_tween().tween_property(lever[1], "position:y", 1.099 if on else 1.232, 0.145)
	var live := (breakers & 1) != 0
	var load_angle := -1.02 if breakers == 7 else (0.0 if breakers in [3,5] else .69)
	create_tween().tween_property(_needle,"rotation:z",load_angle if live else .96,.14)
	_pilot.visible = not live or breakers == 7
	_red_light.visible = breakers == 5
	screen.visible = breakers == 5 and points.has("film")
	refresh_counter()


func refresh_counter() -> void:
	# Щит с плёнкой не должен выдавать последнюю цифру при входе.
	counter.text = "0 4 7" if breakers == 3 else ("0 4 8" if total_known else "0 4 6")


func _carriage() -> void:
	ExtModels.fixture(self, "night_car", Vector3.ZERO, PI / 2, 35)
	Geo.solid(self, Vector3(0, -0.096, 0), Vector3(2.85, 0.192, 14.4))
	for side in [-1, 1]:
		Geo.solid(self, Vector3(side * 1.342, 1.1, 0), Vector3(0.125, 2.2, 14.48))
		Geo.solid(self, Vector3(0, 1.1, side * 7.12), Vector3(2.85, 2.2, 0.13))
		for z in [-3.6, 3.6]:
			for d in [-0.365, 0.365]:
				ExtModels.fixture(self, "night_leaf", Vector3(side * 1.43, 0, z + d), -side * PI / 2)
		# В окнах проносятся лампы тоннеля. Фон не зависит от окружения сцены.
		Geo.box(self,Vector3(side*2.35,1.45,0),Vector3(.1,2.1,40),ProcTex.flat(Color("070e14")),false)
		for j in 4:
			var strip := Geo.box(self,Vector3(side*2.15,1.54,j*5.0-10),Vector3(.05,.12,1.47),ProcTex.emissive(Color("bf8152"),1.15),false)
			_streaks.append(strip)
		for z in [-5.62, -1.81, -0.45, 1.55, 5.4]:
			var at := Vector3(side * 1.015, 0, z)
			Geo.solid(self, at + Vector3.UP * 0.576, Vector3(0.88, 1.15, 0.56))
			if express:
				continue
			var style: String = ["cap","scarf","clerk","nurse"][passengers.size() % 4]
			var rider := Rider.new()
			add_child(rider)
			rider.position = at
			rider.rotation.y = -side * PI / 2
			rider.setup(style,passengers.size())
			passengers.append(rider)
	for z in [-5, -2.5, 0, 2.5, 5]:
		var light := OmniLight3D.new()
		light.light_color = Color("9bdee5")
		light.position = Vector3(0, 2.06, z)
		light.omni_range = 3.1
		light.light_energy = 1.9
		add_child(light)
		car_lamps.append(light)
	Geo.box(self, Vector3(0, 1.03, -6.77), Vector3(1.9, 2.06, 0.086), _iron, false)
	if express:
		_sign(Vector3(0, 1.96, -6.624), 1.832, tr("СТОП-КРАН"))
		_lever("stop",tr("Потянуть стоп-кран"),Vector3(.46,1.21,-6.63))
		Geo.box(self,Vector3(.46,1.23,-6.45),Vector3(.45,.063,.071),_red,false)
		return
	_sign(Vector3(0, 1.96, -6.624), 1.832, tr("БИЛЕТ НА ДВОИХ"))
	_lever("stamp", tr("Пробить билет № 48"), Vector3(0.46, 1.21, -6.63))
	_lever("tear", tr("Разорвать билет № 48"), Vector3(-0.46, 1.21, -6.63))
	for s in [-1, 1]:
		var label := Geo.label(self, Vector3(s * 0.46, 0.72, -6.54), tr("РАЗОРВАТЬ") if s < 0 else tr("ПРОБИТЬ"), 0, 38, Color("fadb82"), false, 0.003)
		label.font = HudWidgets.oswald(600)
		Geo.fit_label(label, 0.715)


func ticket(stamped: bool) -> void:
	var ticket_root := Node3D.new()
	add_child(ticket_root)
	ticket_root.position = Vector3(0,1.42,-6.50)
	var paper := ProcTex.flat(Color("f3dfa8"))
	for i in [-1,1]:
		var half := Geo.box(ticket_root,Vector3(i*.143,0,0),Vector3(.284,.18,.012),paper,false)
		Geo.label(half, Vector3(0,.01,.01), "048", 0, 40, Color("451f14"), false, .0024)
		if stamped:
			Geo.sphere(half, Vector3(.10,.047,.006), .021, _iron)
		elif i == 1:
			passengers[passengers.size()/2].accept(half)
	if stamped:
		# В одном окне гаснет свет. Когда он вернётся, соседнего пассажира уже нет.
		var blink := create_tween()
		blink.tween_callback(passengers[0].hide).set_delay(.4)
		blink.tween_callback(Game.play_at.bind(Sfx.step(),passengers[0].global_position)).set_delay(.26)
		var vacant := Geo.box(self,Vector3(-.88,.54,-5.62),Vector3(.24,.016,.155),paper,false)
		Geo.sphere(vacant,Vector3(.075,.012,.02),.018,_iron)
		vacant.hide()
		blink.tween_callback(vacant.show)
		_blink = .72


func _glass() -> void:
	var base := Vector3(-1.04,.04,-.73)
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(.71,.95,1,.28)
	Geo.cylinder(self,base + Vector3.UP*.13,.09,.26,clear)
	Geo.cylinder(self,base + Vector3.UP*.096,.086,.19,ProcTex.flat(Color("6097ac")))
	for rim in [true,false]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = .09 if rim else .082
		torus.inner_radius = torus.outer_radius - .006
		ring.mesh = torus
		ring.material_override = ProcTex.emissive(Color("b0ecff"),1.1)
		add_child(ring)
		ring.position = base + Vector3.UP * (.26 if rim else .194)
		if not rim:
			_ripple = ring


func _landing() -> void:
	_glass()
	_hall(1.94, 5.8, 3.25, "linoleum", "paint_wall")
	for s in [-1, 1]:
		Geo.box(self, Vector3(s * 1.91, 0.613, 0), Vector3(0.045, 1.226, 11.6), ProcTex.flat(Color("265851")), false)
		Geo.box(self, Vector3(s * 1.87, 1.257, 0), Vector3(0.066, 0.059, 11.6), _gold, false)
		for z in [-3.94, 1.35, 3.98]:
			ExtModels.fixture(self, "maintenance_leaf", Vector3(s * 1.849, 0, z - s * 0.62), -s * PI / 2)
			ExtModels.fixture(self, "latch", Vector3(s * 1.797, 1.066, z + s * 0.474), -s * PI / 2)
			Geo.label(self, Vector3(s * 1.765, 1.697, z), str(41 + [-3.94, 1.35, 3.98].find(z) * 2 + (1 if s > 0 else 0)), -s * 90, 50, Color("f4d099"))
	_lamp(Vector3(0, 3.07, 3.98), "ffc87b", 5, 1.8)
	_lamp(Vector3(0, 3.07, -3.72), "e96b4a", 5.7, 2.63, true)
	Geo.box(self, Vector3(0, 0.018, 0), Vector3(1.14, 0.024, 11.5), ProcTex.flat(Color("85382a")), false)
	for x in [-0.49, 0.49]:
		Geo.box(self, Vector3(x, 0.034, 0), Vector3(0.026, 0.005, 11.5), _gold, false)
	_sign(Vector3(-1.718, 2.26, -0.92), 2.6, tr("ПОЧТА   /   8 ЭТАЖ"), PI / 2)
	for i in 8:
		var at := Vector3(-1.728, 1.726 - (i / 4) * 0.53, -1.87 + (i % 4) * 0.558)
		var slot := Geo.box(self, at, Vector3(0.25, 0.48, 0.515), _steel, false)
		Geo.box(slot, Vector3(0.128, 0.092, 0), Vector3(0.012, 0.054, 0.357), _iron, false)
		Geo.label(slot, Vector3(0.135, -0.083, 0), str(41 + i), 90, 45, Color("fae3b2"))
		if i == 7:
			Geo.box(slot, Vector3(0.159, 0.082, 0), Vector3(0.089, 0.025, 0.272), _gold, false)
			_point("post", tr("Открыть ящик № 48"), at + Vector3.RIGHT * 0.188, Vector3(0.25, 0.51, 0.55))
	_exit_door(-5.8, tr("КВАРТИРА 48"))
	Geo.box(self,Vector3(0,2.994,-5.58),Vector3(.92,.33,.09),_iron,false)
	_floor_display = Geo.label(self,Vector3(0,2.994,-5.51),"↑  04",0,46,Color("ffb64c"),false,.004)
	_floor_display.font = HudWidgets.mono()
	witness = Double.new()
	witness.headlamp_on = false
	witness.position = Vector3(0, 0.034, -4.46)
	witness.rotation.y = PI
	add_child(witness)


func animate(delta: float, p: Player) -> void:
	_clock += delta
	if _place == 6 and _pilot.visible:
		_pilot.scale = Vector3.ONE * (0.79 + 0.21 * sin(_clock * 8))
	if _place == 7:
		for strip in _streaks:
			strip.position.z = fposmod(strip.position.z + 10 + delta*8.6,20) - 10
		var eyes := p.camera.global_position
		for i in passengers.size():
			var k := smoothstep(.25,1.26,3.4 - p.position.z - i*.21)
			passengers[i].animate(delta,eyes,k)
		_blink = maxf(0,_blink-delta)
		for lamp in car_lamps:
			lamp.light_energy = 0.07 if p.position.z < lamp.position.z - 1.6 or (_blink > 0 and lamp.position.z < -2) else 1.88 + 0.09 * sin(_clock * 8.0)
	elif _place == 8:
		_pulse += delta * 2.6
		if _pulse >= 1.0 and p.velocity.length() > .5 and p.is_on_floor():
			_pulse = .04
		_ripple.visible = _pulse < 1
		_ripple.scale = Vector3.ONE * minf(1, _pulse)
		if _clock >= 1.68 and _floor_display.text != "↑  08":
			_floor_display.text = "↑  08"
			Game.play_at(Sfx.unlock(), _floor_display.global_position,-3.0)
		if _apparition or _clock < reveal_time or p.position.z >= .78:
			return
		_apparition = true
		p.flicker(0.41)
		witness.hide()
		Game.play_at(Sfx.creak(), Vector3(0, 1.5, 3.8))


func trace_report(signed_by_hand: bool, cut: bool) -> void:
	var note := Geo.box(self,Vector3(.46,2.02,-2.31),Vector3(.535,.41,.014),ProcTex.flat(Color("e5cf99")),false)
	note.name = "Report"
	note.rotation.z = -.07
	Geo.label(note,Vector3(0,.122,.01),"17.10.1986",0,35,Color("442515"),false,.0019)
	Geo.label(note,Vector3(0,0,.01),"03:40",0,42,Color("442515"),false,.0026).font = HudWidgets.hand()
	if signed_by_hand:
		Geo.box(note,Vector3(0,0,.013),Vector3(.32,.016,.005),_red,false,Basis(Vector3.BACK,.13))
	var status := Geo.label(note,Vector3(0,-.122,.01),tr("ОБРЫВ") if cut else tr("ЛИНИЯ 08"),0,34,Color("7e1d10"),false,.0021)
	status.font = HudWidgets.mono()
