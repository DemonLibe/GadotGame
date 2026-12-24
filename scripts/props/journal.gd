class_name Journal
extends StaticBody3D
## Журнал смен на поверхности: здесь заканчивается рабочий день.


func _ready() -> void:
	ExtModels.fixture(self, "ledger_desk")
	Geo.box(self, Vector3(0.353, 1.199, -0.084), Vector3(0.303, 0.017, 0.167),
		ProcTex.emissive(Color(1.0, 0.79, 0.41), 2.4), false)
	var title := Geo.label(self, Vector3(0.06, 0.866, -0.018), tr("ЖУРНАЛ СМЕН"), 0, 27, Color("422519"), true, 0.0012)
	title.font = HudWidgets.oswald(600)
	title.rotation.x = -PI / 2
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.323, 1.144, -0.035)
	lamp.light_color = Color(1.0, 0.85, 0.55)
	lamp.omni_range = 2.5
	lamp.light_energy = 0.84
	lamp.add_to_group("cull_light")
	lamp.add_to_group("fear_light")
	add_child(lamp)
	Geo.collider_box(self, Vector3(1.538, 0.809, 0.733), Vector3(0, 0.404, 0))


func get_prompt(_player) -> String:
	if Game.ended:
		return ""
	if Game.day == 2 and Game.all_done() and Game.has_open_task("return"):
		return tr("E — вычеркнуть чужую подпись и расписаться")
	if Game.day == Game.LAST_DAY - 1 and Game.all_done():
		return tr("E — оставить записку и закончить смену")
	return tr("Журнал смен — E: что осталось сделать")


func interact(_player) -> void:
	if Game.day == 2 and Game.all_done():
		if not Game.has_open_task("return"):
			return
		_player.dispatcher.stop()
		Game.filed_by_hand = true
		Game.play_at(Sfx.paper(),global_position)
		Game.write_diary(tr("Зачеркнул 03:40. Подписал своим временем. Рацию так и не включил."))
		Game.report("return")
		Game.end_day_requested.emit()
		return
	if Game.day == 2 and not Game.all_done():
		Game.say_once("shift_two_signature", tr("В журнале: «Смена №2 сдана. 03:40». Подпись моя. Даже вторая буква смазана, как у меня всегда. А я только заступил."), Game.THOUGHT)
	# После пятой смены докладывать некому: смену закрывает запись в журнале.
	if Game.day == Game.FINAL_DAY:
		Game.say(tr("Адрес дома стёрли. Остался номер квартиры. 48. Моя."), Game.THOUGHT)
		return
	if Game.day == Game.LAST_DAY:
		Game.say(tr("Не до журнала — выбираться через тоннель, до конца."), Game.SYSTEM, 4.0)
		return
	if Game.day == Game.LAST_DAY - 1:
		if Game.all_done():
			Game.report("return")
			Game.say(tr("Маш, если за дверью будет страшно, я просто сяду рядом. Как тогда, в больнице."), Game.THOUGHT, 4.0)
			Game.end_day_requested.emit()
		else:
			Game.say(tr("Осталось сделать: ") + Game.remaining_text() + ".", Game.SYSTEM, 5.0)
		return
	if Game.all_done():
		Game.say(tr("Всё сделано. Осталось доложить диспетчеру по рации (рацию в руки — ЛКМ)."), Game.SYSTEM, 5.0)
	else:
		Game.say(tr("Смена не закончена. Осталось: ") + Game.remaining_text() + ".", Game.SYSTEM, 5.0)


func show_wire() -> void:
	var lead := Node3D.new()
	add_child(lead)
	lead.add_to_group("day_objects")
	lead.position = Vector3(-.26,.891,.07)
	var copper := ProcTex.flat(Color("ba5120"),.29,.61)
	var rubber := ProcTex.flat(Color("a02a16"))
	var facing := Basis(Vector3.BACK,PI/2)
	Geo.cylinder(lead,Vector3(-.102,0,0),.014,.29,rubber,facing)
	Geo.cylinder(lead,Vector3(.071,.018,0),.04,.132,rubber,facing)
	Geo.cylinder(lead,Vector3(.16,.018,0),.013,.09,copper,facing)
	for i in 4:
		Geo.cylinder(lead,Vector3(-.27,0,.005*i-.01),.003,.059,copper,facing.rotated(Vector3.UP,(i-1.5)*.24))
