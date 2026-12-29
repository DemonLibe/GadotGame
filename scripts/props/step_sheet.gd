extends StaticBody3D
## Дорожка Маши. Синие следы принадлежат игроку, красные появляются сами.
## На посту лист живёт одну смену. В квартире это только рисунок.
var shift := 0
var morning := false
var marks := 0
var _blue: Array[Node3D] = []
var _red: Array[Node3D] = []
var _copy: Node3D
var _pencil: Node3D
var _ink := Color("1b50aa")
var _rust := Color("902b21")


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	if shift > 0:
		add_to_group("day_objects")
		collision_layer = 2
		Geo.collider_box(self, Vector3(1.23,.8,.075))
	var page := ProcTex.flat(Color("f4e3bb"), .96)
	Geo.box(self, Vector3.ZERO, Vector3(1.23,.8,.014), page, false)
	var pin := ProcTex.flat(Color("942c22"), .41)
	for x in [-.54,.54]:
		Geo.sphere(self, Vector3(x,.347,.018), .022, pin)
	_text(tr("От кровати до двери"), 0,.283,.93,.125,_ink)
	_text(tr("Маша"), -.465,.10,.235,.085,_rust)
	_text(tr("Папа"), -.465,-.054,.235,.085,_ink)
	var dash := ProcTex.flat(Color("86775d"))
	var brick := ProcTex.flat(_rust)
	var blue := ProcTex.flat(_ink)
	for i in 7:
		var x := -.28 + .106 * i
		for row in 2:
			var y := .089 - .15 * row
			Geo.box(self,Vector3(x,y-.05,.011),Vector3(.082,.005,.004),dash,false)
		_red.append(_foot(x, .099, brick, .82))
		_blue.append(_foot(x,-.049,blue,1.08))
		_blue[i].visible = (marks & (1 << i)) != 0
		_red[i].visible = morning or i < shift - 1 or _blue[i].visible
	var green := ProcTex.flat(Color("27645a"))
	Geo.box(self,Vector3(.48,.023,.013),Vector3(.153,.32,.009),green,false)
	_text("48",.48,.105,.113,.075,Color("fff1ba"))
	Geo.sphere(self,Vector3(.529,-.007,.03),.012,ProcTex.flat(Color("f1c054")))
	_text(_message(),0,-.224,1.13,.073,_ink)
	if shift == 0:
		return
	_pencil = Node3D.new()
	add_child(_pencil)
	_pencil.position = Vector3(.38,-.351,.044)
	_pencil.rotation.z = 1.44
	Geo.cylinder(_pencil,Vector3.ZERO,.012,.293,blue)
	Geo.cylinder(_pencil,Vector3.UP*.158,.009,.023,page)
	Geo.cylinder(_pencil,Vector3.UP*.175,.004,.012,blue)
	_copy = _foot(-.28 + .106 * (shift-1),.027,ProcTex.flat(Color("252125")),1.16)
	_copy.visible = _echo() and _marked()
	if shift == 3:
		var time := _text("03:40",-.443,-.339,.17,.058,_rust)
		if Game.filed_by_hand:
			Geo.box(time,Vector3(0,0,.005),Vector3(.21,.006,.003),blue,false,Basis(Vector3.BACK,.13))


func _text(value: String, x: float, y: float, width: float, height: float, tint: Color) -> Label3D:
	var label := Geo.label(self,Vector3(x,y,.026),value,0,64,tint,false,height/64)
	label.font = HudWidgets.hand()
	Geo.fit_label(label,width)
	return label


func _foot(x: float, y: float, mat: Material, size_factor: float) -> Node3D:
	var mark := Node3D.new()
	add_child(mark)
	mark.position = Vector3(x,y,.023)
	mark.rotation.z = .14 * sin(31*x)
	mark.scale = Vector3.ONE * size_factor
	for offset in [-.024,.012]:
		var imprint := Geo.cylinder(mark, Vector3(offset,0,0), .021,.003,mat,Basis(Vector3.RIGHT,PI/2))
		imprint.scale.x = .55 if offset < 0 else 1.1
	return mark


func _marked() -> bool:
	return shift > 0 and (marks & (1 << (shift - 1))) != 0


func _echo() -> bool:
	return (shift == 3 and not Game.filed_by_hand) or (shift == 4 and Game.answered_door) or shift == 5


func _message() -> String:
	if morning:
		return tr("Я дошла. Твой карандаш на подоконнике.") if marks else tr("Пап, я дошла сама.")
	match shift:
		0: return tr("Ты шаг, я шаг. Чур, не обгонять!")
		1: return tr("Пап, рисуй синим. Красный мой.")
		2: return tr("Сегодня до стула сама. Мама видела.")
		3: return tr("Я тоже зачеркнула. Ты же ещё на работе.") if Game.filed_by_hand else tr("Ты уже звонил. Зачем ты звонишь опять?")
		4: return tr("Ты ему ответил. Он теперь ходит за мной.") if Game.answered_door else tr("Он долго ждал. Я тоже молчала.")
		5: return tr("Пап, а кто рисует чёрным?")
		6: return tr("В телефоне тихо. Слышу, как ты идёшь.") if Game.line_cut else tr("В трубке твой голос. Слова не кончаются.")
		_: return tr("Последний шаг я сама. Подожди.")


func get_prompt(_player) -> String:
	return "" if _marked() else tr("E — нарисовать свой шаг рядом с Машиным")


func interact(_player) -> void:
	if shift != Game.day or _marked() or Game.ended:
		return
	var i := shift - 1
	marks |= 1 << i
	Game.path_marks = marks
	Game.write_diary(_message())
	Game.save_day(shift)
	var seq := create_tween()
	var rest := _pencil.position
	seq.tween_property(_pencil, "position", _blue[i].position + Vector3(.17,-.022,.025), .28)
	seq.tween_callback(_blue[i].show)
	seq.tween_callback(Game.play_at.bind(Sfx.paper(),global_position,-6.0))
	seq.tween_property(_pencil, "position", rest, .34)
	seq.tween_interval(.56 if shift != 7 else 2.4)
	seq.tween_callback(_red[i].show)
	seq.tween_callback(Game.play_at.bind(Sfx.step(), global_position, -5.0))
	if _echo():
		# Новые следы появляются на бумаге. Последний шаг звучит в комнате.
		seq.tween_interval(.9)
		seq.tween_callback(_copy.show)
		seq.tween_callback(Game.play_at.bind(Sfx.step(),to_global(Vector3(0,-1.47,2.4)), 3.0))
		seq.tween_callback(func():
			if Game.day == shift and not Game.ended:
				Game.write_foreign(tr("Я за папу."))
				Game.save_day(shift))
