extends StaticBody3D
## Три самописца вдоль узкоколейки. Ленту можно перечитать, стук слышен лишь в первый раз.
var index := 0
var printed := false
var _tape := Node3D.new()
var _lever := Node3D.new()
var _lamp: MeshInstance3D
var _text := ""


func _ready() -> void:
	add_to_group("old_recorders")
	var iron := ProcTex.flat(Color("353734"), .44, .54)
	var red := ProcTex.paint(Color("93412a"), "recorder")
	var brass := ProcTex.flat(Color("d3a15a"), .43, .56)
	var paper := ProcTex.flat(Color("eddeb9"))
	var axis := Basis(Vector3.RIGHT, PI/2)
	Geo.box(self,Vector3(0,0,.065),Vector3(.62,.85,.13),iron,false)
	Geo.box(self,Vector3(0,0,.14),Vector3(.56,.78,.06),red,false)
	Geo.box(self,Vector3(0,.27,.18),Vector3(.5,.14,.026),iron,false)
	var title := Geo.label(self,Vector3(0,.27,.197),tr("ПОСТ  %02d") % (index+1),0,44,Color("ffe5a8"),false,.0021)
	title.font = HudWidgets.oswald(600)
	# Два барабана в лентопротяжном механизме.
	for x in [-.127,.127]:
		Geo.cylinder(self,Vector3(x,.071,.18),.099,.044,brass,axis)
		Geo.cylinder(self,Vector3(x,.071,.204),.045,.022,iron,axis)
		Geo.cylinder(self,Vector3(x,.071,.217),.012,.013,brass,axis)
	Geo.box(self,Vector3(-.052,-.132,.193),Vector3(.34,.058,.068),iron,false)
	_tape.position = Vector3(-.052,-.152,.21)
	add_child(_tape)
	Geo.box(_tape,Vector3(0,-.116,0),Vector3(.244,.232,.006),paper,false)
	for i in 8:
		Geo.box(_tape,Vector3(-.016,-.025-.023*i,.004),Vector3(.118 if i%3==0 else .17,.006,.003),iron,false)
	_tape.scale.y = .14
	_lever.position = Vector3(.188,-.13,.207)
	add_child(_lever)
	Geo.cylinder(_lever,Vector3(0,-.055,0),.013,.11,brass)
	Geo.sphere(_lever,Vector3(0,-.11,0),.04,iron)
	_lamp = Geo.sphere(self,Vector3(0,.435,.1),.044,ProcTex.emissive(Color("ff8735"),3))
	Geo.collider_box(self, Vector3(.66,.93,.29),Vector3(0,0,.135))


func get_prompt(_player) -> String:
	return tr("E — перечитать ленту") if printed else tr("E — протянуть ленту самописца")


func interact(_player) -> void:
	if not printed:
		printed = true
		_text = _record()
		Game.write_foreign(_text)
		_lamp.material_override = ProcTex.flat(Color("56372d"))
		var seq := create_tween()
		seq.tween_property(_lever, "rotation:x", -.95, .15)
		seq.tween_property(_tape, "scale:y", 1.0, .51)
		seq.tween_property(_lever, "rotation:x", 0.0, .16)
		seq.tween_interval(.47)
		seq.tween_callback(func(): Game.play_at(Sfx.door_tap(true),global_position - basis.z*1.1,-7.0))
		Game.play_at(Sfx.clank(),global_position,-12.0)
	Game.say(_text,Game.WHISPER,6.0)


func _record() -> String:
	if index == 0:
		return tr("01 · Снял с линии последний вагон. За стеной всё ещё щёлкает счётчик осей.")
	if index == 1:
		return tr("02 · Из вагона вышли двое. Я узнал свою куртку. Девочка держала его за рукав.")
	if Game.day > 3:
		return tr("03 · Дверь открыли изнутри. Оба вышли на поверхность.") if Game.answered_door else tr("03 · Девочка ждала у двери до утра. Обратно ушёл один.")
	return tr("03 · Она велела передать отцу. Если услышишь четвёртый стук с этой стороны, не отвечай.")
