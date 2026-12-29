extends ChannelRoom
## Пешеходный переход. Три затвора реагируют на остановку, тьму и взгляд.
## Ждём рядом с полосой. При ошибке сбрасывается только текущий ответ.
const LINES := [6.8, 0.0, -6.8]
var passed := 0
var _hold := 0.0
var _beats := 0
var _bars: Array[StaticBody3D] = []
var _signals: Array[Label3D] = []
var _lights: Array[OmniLight3D] = []
var _dots: Array[Array] = []
var _dark := ProcTex.flat(Color("182321"))
var _gold_lit := ProcTex.emissive(Color("ffc155"), 2.2)
var _go := ProcTex.emissive(Color("8ff6bf"), 1.7)
var _instructions: Array[String] = []


func build(_index: int) -> Vector3:
	_hall(1.81,12.0,3.18,"concrete_wet","tile_green")
	_exit_door(-12, tr("НА ПЛАТФОРМУ"))
	_lamp(Vector3(0,2.95,10.6),"e9c987",5,2.6)
	_lamp(Vector3(0,2.95,-10.9),"749da8",5,2.2)
	_instructions = [tr("СТОЙ"),tr("БЕЗ СВЕТА"),tr("НЕ ОГЛЯДЫВАЙСЯ")]
	for side in [-1,1]:
		Geo.box(self,Vector3(side*1.79,1.43,0),Vector3(.04,.21,24),_steel,false)
		Geo.cylinder(self,Vector3(side*1.58,.87,0),.044,23.9,_gold,_axis)
		for z in range(-11,12,2):
			Geo.box(self,Vector3(side*1.69,.87,z),Vector3(.23,.044,.04),_iron,false)
	for i in LINES.size():
		_build_gate(i)
	return Vector3(0,.04,10.9)


func trail(marks: int) -> void:
	# Синие следы у первого затвора повторяют пропуски на рисунке.
	var blue := ProcTex.flat(Color("468de9"))
	var red := ProcTex.flat(Color("e54b37"))
	for i in 7:
		if marks & (1 << i):
			_print_step(i, -.49, 9.18 - i * .395, blue, 1.0)
	for i in 36:
		_print_step(i, .46, 10.74 - i * .62, red, .74)


func _print_step(i: int, x: float, z: float, ink: Material, factor: float) -> void:
	var pos := Vector3(x + (.09 if i % 2 else -.09), .019, z)
	var toe := Geo.cylinder(self,pos,.065*factor,.005,ink)
	toe.scale.z = 1.45
	var heel := Geo.cylinder(self,pos+Vector3.BACK*.154*factor,.047*factor,.005,ink)
	heel.scale.z = 1.12


func _build_gate(index: int) -> void:
	var z: float = LINES[index] - 1.55
	var gate := StaticBody3D.new()
	add_child(gate)
	gate.position.z = z
	_bars.append(gate)
	Geo.collider_box(gate, Vector3(3.55,2.42,.09), Vector3.UP*1.21)
	for j in range(-9,10):
		Geo.cylinder(gate,Vector3(.18*j,1.20,0),.018,2.40,_iron)
	for y in [.11,.92,2.29]:
		Geo.box(gate, Vector3(0,y,0),Vector3(3.5,.075,.09),_steel,false)
	Geo.box(gate, Vector3(0,.92,.055),Vector3(1.34,.064,.03),ProcTex.hazard(),false)
	for side in [-1,1]:
		Geo.box(self,Vector3(side*1.7,1.49,z),Vector3(.21,3.03,.22),_steel,false)
	Geo.box(self,Vector3(0,2.69,z),Vector3(3.53,.61,.35),_iron,false)
	var text := Geo.label(self,Vector3(0,2.75,z+.19),_instructions[index],0,58,Color("ffcc81"),false,.004)
	text.font = HudWidgets.oswald(600)
	Geo.fit_label(text,2.95)
	_signals.append(text)
	var row := []
	for i in 3:
		row.append(Geo.sphere(self,Vector3((i-1)*.19,2.50,z+.19),.046,_dark))
	_dots.append(row)
	var light := OmniLight3D.new()
	light.position = Vector3(0,2.21,z+.82)
	light.light_color = Color("ff9356")
	light.light_energy = 1.66
	light.omni_range = 4.65
	add_child(light)
	_lights.append(light)
	var stripe := ProcTex.flat(Color("f3bb64"))
	for offset in [-.47,.47]:
		Geo.box(self,Vector3(0,.008,LINES[index]+offset),Vector3(3.28,.014,.074),stripe,false)
	for foot in [-1,1]:
		var shoe := Vector3(.123*foot,.021,LINES[index]+.064*foot)
		Geo.box(self,shoe,Vector3(.11,.01,.17),stripe,false)
		Geo.box(self,shoe+Vector3.BACK*.153,Vector3(.103,.01,.073),stripe,false)


func _reset() -> void:
	if _beats > 0:
		for dot in _dots[passed]:
			dot.material_override = _dark
		Game.play_at(Sfx.click(),_lights[passed].global_position,-6)
	_hold = 0.0
	_beats = 0


func advance(p: Player, rhythm: Vector2, delta: float) -> void:
	if passed >= LINES.size():
		return
	var z: float = LINES[passed]
	var still := Vector2(p.velocity.x,p.velocity.z).length() < .13 and p.is_on_floor()
	var correct := absf(p.position.z - z) < .85 and still
	if passed == 1:
		correct = correct and not p.has_light() and not p.cranking
	elif passed == 2:
		correct = correct and p.forward_flat().dot(Vector3.FORWARD) > .6
	if not correct:
		_reset()
		return
	_hold += delta
	var finish := .32 + rhythm.x + rhythm.y
	var times := [.32,.32 + rhythm.x,finish]
	while _beats < 3 and _hold >= times[_beats]:
		_dots[passed][_beats].material_override = _gold_lit
		var behind := Vector3(.45, .05, z + 4.9 - _beats * 1.85)
		Game.play_at(Sfx.step(), behind, -3.0 + _beats)
		_beats += 1
	if _hold >= finish + (1.55 if passed == 2 else .82):
		_open()


func _open() -> void:
	var gate := _bars[passed]
	_signals[passed].text = tr("ИДИ")
	_signals[passed].modulate = Color("a6ffd7")
	_lights[passed].light_color = Color("7dfad5")
	for dot in _dots[passed]:
		dot.material_override = _go
	Game.play_at(Sfx.door_tap(true), gate.global_position + Vector3.UP, 1)
	var slide := gate.create_tween()
	slide.tween_property(gate,"position:y",2.5, .76).set_trans(Tween.TRANS_SINE)
	slide.tween_callback(func(): gate.collision_layer = 0)
	passed += 1
	_hold = 0.0
	_beats = 0
