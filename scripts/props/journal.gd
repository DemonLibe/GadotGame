class_name Journal
extends StaticBody3D
## Журнал смен на поверхности: здесь заканчивается рабочий день.


func _ready() -> void:
	var wood := ProcTex.flat(Color(0.3, 0.22, 0.14), 0.85)
	Geo.box(self, Vector3(0, 0.78, 0), Vector3(1.2, 0.05, 0.6), wood, false)
	for x in [-0.55, 0.55]:
		for z in [-0.25, 0.25]:
			Geo.box(self, Vector3(float(x), 0.38, float(z)), Vector3(0.05, 0.76, 0.05), wood, false)
	Geo.box(self, Vector3(-0.1, 0.825, 0), Vector3(0.34, 0.04, 0.25), ProcTex.flat(Color(0.45, 0.08, 0.06), 0.7), false)
	Geo.box(self, Vector3(0.4, 0.95, -0.15), Vector3(0.05, 0.3, 0.05), ProcTex.flat(Color(0.1, 0.3, 0.15), 0.5, 0.5), false)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.35, 1.15, -0.05)
	lamp.light_color = Color(1.0, 0.85, 0.55)
	lamp.omni_range = 2.5
	lamp.light_energy = 0.6
	lamp.add_to_group("fear_light")
	add_child(lamp)
	Geo.collider_box(self, Vector3(1.2, 0.85, 0.6), Vector3(0, 0.42, 0))


func get_prompt(_player) -> String:
	if Game.ended:
		return ""
	if Game.day == Game.LAST_DAY - 1 and Game.all_done():
		return tr("E — оставить записку и закончить смену")
	return tr("Журнал смен — E: что осталось сделать")


func interact(_player) -> void:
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
