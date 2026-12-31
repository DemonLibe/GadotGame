extends Node3D
## Восьмая смена открывается с монитора. Не вызываем start_day, save_day и выдачу наград.
enum Place { DEPOT, SHELTER, FLOOD, DUCT, OLD_STATION, HOME, RECORDS, CAR, HALL, FOOTWAY }
# Первые шесть индексов остаются прежними, путь проходит через архив и вагон.
const NEXT := [1, 6, 3, 4, 7, -1, 2, 8, 5, 4]
# Отдельный снимок истории для этой записи камеры. Новая игра не меняет старую плёнку.
const Casebook := preload("res://scripts/archive/casebook.gd")
const Documents := preload("res://scripts/archive/documents.gd")
const Footway := preload("res://scripts/channel/footway.gd")
var _heard_tape := false
var _walked := false
var _marks := 0
var _tapped := 0
var _last_tap := 0.0
var _rhythm := Vector2.ZERO
var _visitor := false
var _prior := ""
var _records := 3
var _paid := false
var _cut := false
var _signed := false
var photo := false
var stamped := false
var returned := false
var player := Player.new()
var score := ShiftScore.new(8)
var room: ChannelRoom
var place := 0
var ready_to_leave := false
var busy := false
var mask_on := false
var roster := false
var waiting := false
var ending := ""
var _clock := 0.0
var _wait_time := 0.0
var _pattern_time := 0.0
var _prior_fear := 0.0
var _env := Environment.new()
var _menu := Menu.new()
var _ui := CanvasLayer.new()
var _visor := ColorRect.new()
var _fade := ColorRect.new()
var _header: Label
var _goal: Label
var _kit: Label
var _kit_state := Vector2i(-1, -1)
var _wake := 0.0
var _drag := 0.0
var _caption: Label
var _dot: Label
var _prompt: Label
var _roster: Label
var _speaking := 0.0
var _caption_time := 0.0
var _voice := AudioStreamPlayer.new()
var _loop := AudioStreamPlayer.new()
var _noise := AudioStreamPlayer.new()


func _ready() -> void:
	_prior_fear = Game.fear
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("05080a")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("849bad")
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_light_color = Color("15242b")
	_env.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	add_child(player)
	add_child(score)
	player.camera.current = true
	player.reset_for_day(Vector3.ZERO, 0, 100)
	player.has_radio = true
	player.archive_kit = true
	player.dispatcher = self
	player.batteries = 2
	player.bolts = 0
	player.drain_mult = 0.25
	player._crank_seconds = 2.0
	Main.add_postfx(self)
	add_child(_ui)
	_ui.layer = 5
	_cover(_visor)
	_visor.material = ShaderMaterial.new()
	_visor.material.shader = preload("res://scripts/channel/visor.gdshader")
	_header = _label(0.048, 22, Color("ffc366"), true)
	_kit = _label(0.942, 16, Color("baccce"), true)
	_goal = _label(0.098, 19, Color("eee3cf"), true)
	_prompt = _label(0.603, 20, Color("ffce79"))
	_roster = _label(0.69, 19, Color("ffe2aa"))
	_caption = HudWidgets.Caption.new(_ui,.81,Color("fff1d2"))
	_dot = _label(0.5, 23, Color("fff7de"))
	_dot.text = "·"
	_cover(_fade)
	_fade.color = Color.BLACK
	_voice.bus = "Voice"
	add_child(_voice)
	_loop.bus = "Ambience"
	add_child(_loop)
	add_child(_noise)
	add_child(_menu)
	_menu.hide_all()
	_menu.resume.connect(_resume)
	_menu.main_menu.connect(_return)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var entry := Game.read_episode() if Game.resume_archive else {}
	Game.resume_archive = false
	var rhythm = entry.get("rhythm", Game.knock)
	_rhythm = rhythm.clamp(Vector2.ONE*.16,Vector2.ONE*1.8) if rhythm is Vector2 and rhythm.is_finite() else Game.knock
	_visitor = entry.get("visitor",Game.answered_door) == true
	_prior = str(entry.get("prior",Game.outcome))
	# Эпизод может начаться и с найденной плёнки, и после финала кампании.
	var known := Game.LAST_DAY if not _prior.is_empty() else Game.checkpoint_day
	var records = entry.get("records",known)
	_records = clampi(records,3,Game.LAST_DAY) if records is int else 3
	_paid = entry.get("paid",Meta.operation_paid()) == true
	_cut = entry.get("cut",Game.line_cut) == true
	_signed = entry.get("signed",Game.filed_by_hand) == true
	var steps = Game.path_marks if entry.is_empty() else entry.get("marks",0)
	_marks = steps if steps is int and steps >= 0 and steps < 128 else 0
	_walked = entry.get("walked",false) == true
	if not entry.is_empty():
		photo = entry.get("photo", false) == true
		stamped = entry.get("stamped", false) == true
		returned = entry.get("returned", false) == true
		mask_on = entry.place in [Place.RECORDS, Place.FLOOD, Place.DUCT]
		player.battery = clampf(entry.battery, 0, 100)
		player.batteries = clampi(entry.cells, 0, Player.MAX_BATTERIES)
	_load_place(entry.get("place", Place.DEPOT))


func _exit_tree() -> void:
	Game.fear = _prior_fear
	ExtModels.clear_templates()


func _cover(panel: ColorRect) -> void:
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(panel)


func _label(y: float, size: int, color: Color, left := false) -> Label:
	var label := Label.new()
	label.anchor_top = y
	label.anchor_bottom = y
	label.anchor_left = 0.04
	label.anchor_right = 0.96
	label.offset_top = -16
	label.offset_bottom = 16
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", HudWidgets.oswald(500))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("130f0a"))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(label)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("diary") and not busy and not waiting and not player.hands.inspecting and ending.is_empty():
		get_viewport().set_input_as_handled()
		_open_casebook()
	elif event.is_action_pressed("ui_cancel"):
		get_tree().paused = true
		_ui.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_menu.show_pause(8)
	elif not ending.is_empty() and _clock > 3.4 and _speaking <= 0 and event.is_action_pressed("interact"):
		_return()


func _open_casebook(project := false) -> void:
	var archive := Casebook.new()
	archive.limit = 8 if place not in [Place.DEPOT,Place.SHELTER] else _records
	archive.selected = archive.limit
	archive.rhythm = _rhythm
	add_child(archive)
	if place == Place.RECORDS:
		archive.tree_exited.connect(_read_count, CONNECT_ONE_SHOT)
	if project:
		archive.reconstruct()


func _resume() -> void:
	_kit_state = Vector2i(-1,-1)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ui.show()
	_menu.hide_all()


func _return() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(Main.MENU_SCENE)


func _load_place(index: int) -> void:
	if room:
		remove_child(room)
		room.queue_free()
	player.hands.stop(player)
	place = index
	_heard_tape = false
	if place == Place.FOOTWAY:
		_walked = true
	Game.write_episode({"place": place, "photo": photo, "stamped": stamped, "returned": returned,
		"battery": player.battery, "cells": player.batteries,
		"rhythm": _rhythm, "visitor": _visitor, "prior": _prior, "records": _records, "paid": _paid, "cut": _cut, "signed": _signed, "marks": _marks, "walked": _walked})
	player.floor_sound = ["steel", "tile", "water", "steel", "tile", "boards", "tile", "steel", "boards", "tile"][index]
	_clock = 0
	_wait_time = 0
	_wake = 0
	_drag = 0
	waiting = false
	ready_to_leave = false
	busy = false
	_caption.text = ""
	_roster.text = ""
	_roster.anchor_top = .815 if place == Place.RECORDS else .69
	_roster.anchor_bottom = _roster.anchor_top
	_voice.stop()
	_noise.stop()
	_speaking = 0.0
	_prompt.text = ""
	if place == Place.FOOTWAY:
		room = Footway.new()
	else:
		room = EvidenceRoom.new() if place >= Place.RECORDS else ChannelRoom.new()
	if place == Place.RECORDS:
		room.path_marks = _marks
		room.tape_glitch.connect(_noise_cue.bind(Sfx.sparks(), -18.0))
	add_child(room)
	var start := room.build(index)
	room.used.connect(_use)
	player.input_locked = false
	player.duct = place == Place.DUCT
	var collider := player.get_child(0) as CollisionShape3D
	collider.shape.height = 1.14 if player.duct else 1.75
	collider.position.y = collider.shape.height / 2
	player.head.position.y = Player.HEAD_CROUCH if player.duct else Player.HEAD_STAND
	player.speed_mult = 0.61 if place == Place.FLOOD else 1.0
	player.global_position = start
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.debug_look(-0.035, [0.0, 0.0, 0.0, 0.0, PI, 0.36, 0.0, 0.0, 0.0, 0.0][place])
	_env.fog_density = [0.039, 0.022, 0.041, 0.05, 0.012, 0.012, 0.026, 0.022, 0.027, 0.036][index]
	_env.ambient_light_energy = [0.19, 0.12, 0.21, 0.11, 0.29, 0.14, 0.21, 0.16, 0.23, 0.115][index]
	Game.fear = [19.0, 24.0, 52.0, 67.0, 9.0, 34.0, 38.0, 43.0, 61.0, 45.0][index]
	var names := [tr("ДЕПО"), tr("УБЕЖИЩЕ ГО"), tr("ЗАТОПЛЕННАЯ СТАНЦИЯ"), tr("ВЕНТИЛЯЦИЯ"), tr("ПРОЛЕТАРСКАЯ   /   1986"), tr("КВАРТИРА 48"), tr("АРХИВ СЛУЖБЫ БЕЗОПАСНОСТИ"), tr("ВАГОН 0340"), tr("ДОМ НАД СТАНЦИЕЙ"), tr("ПЕШЕХОДНЫЙ ПЕРЕХОД")]
	var shortcut := tr("J — аварийный акт и реконструкция у турникета") if place == Place.RECORDS else tr("J — архив")
	_header.text = tr("СМЕНА 08") + "    /    " + names[place] + "      ·      " + KeyLayout.hint(shortcut)
	match place:
		Place.DEPOT:
			_goal.text = tr("Подай питание на путь 08. Щиток справа между вагонами.")
			_sound(Sfx.drone())
			match _prior:
				"train": _note(tr("В тетради осталась одна строчка. «Вагон 0340 вернулся в депо без машиниста»."), 6.0)
				"home": _note(tr("В кармане синий карандаш. На нём зубами выведено «08»."), 6.0)
				"seal": _note(tr("В ладони обломок ключа. Вторую половину достали из замка в 1986-м."), 6.0)
				"report": _note(tr("Последний доклад записан дважды. Второй раз звонили из моей квартиры."), 6.0)
		Place.SHELTER:
			_speak("file_8", tr(Documents.FILES[8].line))
			_goal.text = tr("Сверь список эвакуации и надень противогаз.")
			_sound(Sfx.hum())
		Place.FLOOD:
			_goal.text = tr("Включи насос на колонне с красной лампой.")
			player.body.stain(0.75, false)
			_sound(Sfx.drips())
		Place.DUCT:
			_goal.text = tr("Доберись до выключателя справа от вентилятора.")
			_sound(Sfx.engine())
		Place.FOOTWAY:
			mask_on = false
			room.trail(_marks)
			_goal.text = tr("Остановись на жёлтой полосе. Подожди, пока шаги догонят тебя.")
			_sound(Sfx.drips())
			if _marks:
				_roster.text = tr("Синие следы заканчиваются здесь. Красные ведут на платформу.")
		Place.OLD_STATION:
			_goal.text = tr("Дождись поезда. Войди в вагон № 0340.")
			mask_on = false
			if _walked:
				_roster.text = tr("За спиной стукнула решётка. На плитке две пары мокрых следов.")
			elif photo:
				_roster.text = tr("Между снимком и прибытием поезда прошёл 21 день. Минутная стрелка не сдвинулась.")
			_sound(Sfx.hum())
			_speak("d_last", tr("Поезд прибывает на первый путь. Пассажиров с детьми просим выйти через квартиру номер сорок восемь."))
		Place.RECORDS:
			_goal.text = tr("На щите мигает аварийная лампа. За ним — шлюз.")
			_sound(Sfx.hum())
			_roster.text = tr("На полях Машиным почерком. «Пап, послушай плёнку. Потом выключи всё. Пойдём пешком».")
			if _signed or _cut:
				room.trace_report(_signed,_cut)
			_read_count()
		Place.CAR:
			_goal.text = tr("Место 48. В конце вагона светится компостер.")
			_sound(ShiftScore.effect("rolling"))
			if photo:
				_speak("m_paper", tr("Пап, у тебя билетик на двоих. Ты обещал, что поедешь со мной."))
			else:
				_roster.text = tr("На билете два места. Вместо имени второго пассажира рамка для снимка.")
				_speak("d_copy", tr("Дежурный, распишитесь за сменщика. Без подписи состав дальше не пойдёт."))
		Place.HALL:
			_goal.text = tr("На моём этаже четыре квартиры. Откуда ещё четыре?")
			if _visitor:
				room.witness.position.z = -1.7
				room.witness.rotation.y = 0.0
				room.create_tween().tween_property(room.witness, "rotation:y", PI, 2.2).set_delay(2.0)
			_sound(Sfx.wind())
			_speak("m_letter", tr("Папа, у двери двое. Я поставила стакан на пол. Только у одного от шагов вода дрожит."))
			room.reveal_time = _speaking
			room.create_tween().tween_callback(Game.play_at.bind(Sfx.step(),Vector3(0,0,-4),-2.0)).set_delay(5.6)
		Place.HOME:
			room.flat.hang_sheet(_marks)
			_goal.text = tr("На записи Маша спала здесь. Теперь кровать пуста. Постучи в дверь № 48.")
			_sound(Sfx.wind())
			if _visitor:
				_note(tr("Здесь уже открывали. Под ковриком крошка кирпича со старой платформы."), 5.0)
	_visor.visible = mask_on
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.5)


func _effect(sound: AudioStream, volume := 0.0) -> void:
	var source := AudioStreamPlayer.new()
	source.stream = sound
	source.volume_db = volume
	add_child(source)
	source.finished.connect(source.queue_free)
	source.play()


# Один источник на всю смену, чтобы частые нажатия не суммировали треск и шипение.
func _noise_cue(sound: AudioStream, db: float, bus: StringName = &"Ambience") -> void:
	if _noise.playing and _noise.stream == sound:
		return
	_noise.stream = sound
	_noise.bus = bus
	_noise.volume_db = db
	_noise.play()


func _sound(stream: AudioStream) -> void:
	_loop.stream = stream
	_loop.volume_db = -15
	_loop.play()


func _speak(id: String, line: String) -> void:
	# Действие выполняется сразу. Голос и субтитры ждут своей очереди.
	# Длительность очереди учитывается при переходе через дверь.
	var wait := _speaking
	var clip := load(Game.voice_path(id)) as AudioStream
	_speaking += clip.get_length() + .22
	if wait > 0:
		room.create_tween().tween_callback(_play_line.bind(id, line)).set_delay(wait)
	else:
		_play_line(id, line)


func _play_line(id: String, line: String) -> void:
	Game.prepare_voice(_voice, id)
	_voice.play()
	_caption.text = line
	_caption_time = maxf(4.0, _voice.stream.get_length() + .65)


func _note(line: String, seconds := 3.8) -> void:
	if _speaking > 0 and _voice.playing:
		return
	_caption.text = line
	_caption_time = seconds


func _use(action: String) -> void:
	if busy or not room.points.has(action):
		return
	if room is EvidenceRoom and action not in ["door", "hatch"]:
		_evidence(action, room)
		return
	if action == "door" or action == "hatch":
		if ready_to_leave:
			_next()
		else:
			_effect(Sfx.clank(), -9)
			_note(_goal.text, 2.4)
		return
	if action == "glass":
		# В ранней записи камера ещё не слышала домашнего стука.
		_effect(Sfx.door_tap())
		if _tapped > 0:
			_rhythm[_tapped-1] = clampf(_clock - _last_tap,.16,1.8)
		_last_tap = _clock
		_tapped += 1
		if _tapped < 3:
			room.points.glass.hint = tr("Постучать по стеклу") + "   %d / 3" % _tapped
			return
		room.consume("glass")
		Game.play_at(Sfx.door_tap(true), Vector3(-2,1.3,-7))
		ready_to_leave = true
		_goal.text = tr("Открой дверь в убежище в конце депо.")
		return
	if action == "pump" and _drag > 0.0:
		_note(tr("Рука не достаёт до рубильника. Меня тянут под воду."), 2.4)
		return
	if action != "knock":
		room.consume(action)
	match action:
		"power":
			_noise_cue(Sfx.sparks(), -18.0)
			if not Game.has_recorded_knock():
				_goal.text = tr("Свет за стеклом. Повтори свой стук трижды.")
				var panel := Vector3(1.49,1.30,-6.11)
				var cover := StandardMaterial3D.new()
				cover.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				cover.albedo_color = Color(.47,.81,.94,.46)
				Geo.box(room, panel, Vector3(.66,.79,.02),cover,false)
				room._point("glass",tr("Постучать по стеклу"),panel,Vector3(.68,.81,.08))
				return
			Game.play_at(Sfx.door_tap(), Vector3(-2, 1.3, -7))
			ready_to_leave = true
			_goal.text = tr("Открой дверь в убежище в конце депо.")
		"list":
			roster = true
			_effect(Sfx.paper())
			_roster.text = tr("Кв. 48. Маша — вышла с отцом в 05:48.\nКв. 48. Отец — остался на смене до 06:00.")
			_shelter_goal()
		"mask":
			room.mask.hide()
			_visor.show()
			mask_on = true
			_speak("m_air", tr("Пап, не снимай маску. Даже если стекло запотеет."))
			_shelter_goal()
		"pump":
			_noise_cue(Sfx.hiss(), -15.0)
			_goal.text = tr("Дождись, пока вода уйдёт.")
			var lower := room.create_tween()
			lower.tween_property(room.pool, "position:y", -0.16, 4.2)
			lower.tween_callback(func():
				ready_to_leave = true
				player.speed_mult = 1.0
				player.floor_sound = "tile"
				_goal.text = tr("Доберись до двери с надписью «Вентиляция».")
				_effect(Sfx.unlock()))
		"stop":
			_sound(Sfx.wind())
			_effect(Sfx.scrape(), -5)
			var lift := room.create_tween()
			lift.tween_property(room.fan, "position:y", 2.4, 1.24)
			lift.tween_callback(func():
				room.barrier.collision_layer = 0
				ready_to_leave = true
				_goal.text = tr("Ползи к люку в конце воздуховода."))
		"knock":
			if waiting:
				if _wait_time >= _pattern_time:
					_effect(Sfx.door_tap(true))
					_finish(false)
			else:
				waiting = true
				_pattern_time = _rhythm.x + _rhythm.y + 0.36
				# На двери звучит тот же ритм, который запомнила плёнка.
				var knocks := room.create_tween()
				for i in 3:
					if i > 0:
						knocks.tween_interval(_rhythm[i - 1])
					knocks.tween_callback(_effect.bind(Sfx.door_tap(), -3.0))
				knocks.tween_callback(func():
					if waiting:
						_speak("m_home_wait", tr("Он научился стучать. А ждать так и не научился.")))
				_goal.text = tr("В коридоре за спиной что-то сдвинулось.")
				if _visitor:
					knocks.tween_interval(1.0)
					knocks.tween_callback(func():
						if waiting:
							Game.play_at(Sfx.door_tap(true),room.flat.worker.global_position + Vector3.UP))
				room.points.knock.hint = tr("Постучать ещё раз")
				room.flat.shift_hall()
				Game.fear = 94.0
				Game.play_at(Sfx.scrape(), Vector3(0, 1, -1.02), -5)


func _read_count() -> void:
	if not is_inside_tree() or place != Place.RECORDS or 8 not in Game.opened_reels:
		return
	var area := room as EvidenceRoom
	if area.total_known:
		return
	area.total_known = true
	area.refresh_counter()
	_speak("d_count", tr("Авария на восьмом пути. По списку вывели сорок семь человек. Счётчик у выхода показал сорок восемь."))


func _evidence(action: String, area: EvidenceRoom) -> void:
	match action:
		"reel":
			_open_casebook(true)
		"tape":
			if _speaking > 0:
				return
			var lead := .72
			if _signed:
				_note(tr("Скрип пера. Слышно, как я зачёркиваю время."),3.1)
			else:
				_speak("p_report",tr("Диспетчер, приём. Все поручения выполнены."))
				lead = _speaking
			_speaking = area.rewind_log(_rhythm,_signed,_cut,lead) + .15
			if not _heard_tape:
				area._playback.finished.connect(func():
					_heard_tape = true
					_side_access(area), CONNECT_ONE_SHOT)
		"walk":
			if not _heard_tape:
				_note(tr("Сквозь дерево слышно, как крутятся катушки. На щите есть магнитофон."))
			elif area.breakers != 0:
				_note(tr("Замок держит ток. Все три рубильника должны быть выключены."))
			else:
				_next(Place.FOOTWAY)
		"main", "gate", "lamp":
			area.flip(action)
			_effect(Sfx.click())
			ready_to_leave = area.breakers == 3
			if ready_to_leave:
				_effect(Sfx.unlock())
				_goal.text = tr("За щитом отщёлкнулся замок.")
			elif area.breakers == 5 and not photo:
				_noise_cue(Sfx.hiss(), -17.0)
				_goal.text = tr("На бумаге проступило лицо.")
			elif area.breakers == 7:
				_noise_cue(Sfx.sparks(), -15.0)
				_goal.text = tr("Перегрузка. Стрелка амперметра упёрлась в край.")
			elif photo:
				_goal.text = tr("Фотография в кармане. Где-то за щитом заело дверь.")
			else:
				_goal.text = tr("На щите мигает аварийная лампа. За ним — шлюз.")
			_side_access(area)
		"film":
			if not area.screen.visible:
				_note(tr("Фотобумага холодная. Над рамкой погас красный фонарь."))
				return
			photo = true
			area.consume(action)
			area.screen.hide()
			_effect(Sfx.paper())
			_roster.text = tr("На обороте карандашом. «Негатив один. Лицо меняется с каждым новым дежурным».")
			_speak("p_frame", tr("Снимок восемьдесят шестого года. Вон я, у турникета. Даже скол на каске мой."))
			_goal.text = tr("Фотография в кармане. Где-то за щитом заело дверь.")
		"stamp", "tear":
			stamped = action == "stamp"
			area.consume("stamp")
			area.consume("tear")
			area.ticket(stamped)
			_effect(Sfx.clank() if stamped else Sfx.paper())
			_roster.text = (tr("Билет 048. Двое. Обратный проезд не предусмотрен.") if stamped else tr("Половина билета осталась в чужой руке."))
			_next()
		"post":
			area.consume(action)
			_effect(Sfx.paper())
			returned = stamped and photo
			if returned:
				_roster.text = tr("В конверте два места. Кладу туда билет и снимок.\nНа обороте проступает штамп «ВЫБЫЛИ ОБА».")
			elif photo:
				_roster.text = tr("На обороте снимка моя подпись.\nВ графе «кого оставили» — Маша.")
			else:
				_roster.text = tr("Два места. В конверте только билет. На месте снимка белый прямоугольник.") if stamped else tr("Уведомление о пропаже. Особая примета — сколотая каска.\nВместо фотографии белый прямоугольник.")
			ready_to_leave = true
			_goal.text = tr("Иди к двери квартиры 48 в конце коридора.")


func _side_access(area: EvidenceRoom) -> void:
	var opened := _heard_tape and area.breakers == 0
	area.side_pilot.material_override = ProcTex.emissive(Color("9dffbc") if opened else Color("f2533b"), 1.8)
	if opened:
		Game.play_at(Sfx.unlock(),area.side_pilot.global_position)
		_goal.text = tr("Справа за щитом открылась дверь с рисунком. Через неё можно выйти к поезду.")
	elif _heard_tape and area.breakers == 3:
		_goal.text = tr("Шлюз открыт. Чтобы пойти пешком, выключи все три рубильника.")


func _shelter_goal() -> void:
	ready_to_leave = roster and mask_on
	if ready_to_leave:
		_goal.text = tr("Выйди через шлюз за столом.")
	elif roster:
		_goal.text = tr("Надень противогаз со стола.")
	else:
		_goal.text = tr("Прочти список на столе.")


func _next(alternate := -1) -> void:
	busy = true
	player.hands.stop(player)
	player.input_locked = true
	# До последнего слова можно оглядываться. В вагоне оставляем время на билет.
	var wait := maxf(_speaking, 3.4 if place == Place.CAR else 0.0)
	if wait > 0:
		player.input_locked = false
		await get_tree().create_timer(wait, false).timeout
		player.hands.stop(player)
		player.input_locked = true
	var change := create_tween()
	var door := (room as EvidenceRoom).side_door if alternate == Place.FOOTWAY else room.door
	if door:
		_effect(Sfx.creak(), -6)
		change.tween_property(door, "rotation:y", 1.33, 0.59).set_trans(Tween.TRANS_SINE)
	else:
		_effect(Sfx.clank(), -7)
	change.tween_property(_fade, "color:a", 1.0, 0.48)
	change.tween_callback(_load_place.bind(alternate if alternate >= 0 else NEXT[place]))


func _finish(waited: bool) -> void:
	busy = true
	waiting = false
	player.hands.stop(player)
	player.input_locked = true
	_clock = 0
	ending = ("released" if returned else "home") if waited else "relief"
	Game.write_episode({})
	_ui.move_child(_fade, 1)
	room.flat.worker.visible = not waited
	room.flat.set_home(waited)
	room.flat.hang_sheet(_marks, waited)
	if ending == "released":
		_roster.text = tr("Я вернул снимок вместе с пробитым билетом и дождался её шага.")
	elif waited:
		_roster.text = tr("Я дождался, пока она сама откроет дверь.")
	else:
		_roster.text = tr("Я постучал ещё раз. За спиной повернулся ключ.")
	_kit.hide()
	_header.text = tr("05:48    /    ОБА ДОМА") if waited else tr("06:00    /    СМЕНА ПРИНЯТА")
	_goal.text = tr("Маша завязала мне шнурок. В списке эвакуации осталась одна строка на двоих.") if waited else tr("В 06:00 за меня расписались. Из прихожей слышно, как Маша называет его папой.")
	if ending == "released":
		_header.text = tr("05:49    /    ВЫБЫЛИ ОБА")
		_goal.text = tr("Впервые за тридцать лет часы прошли 05:48. У выхода щёлкнул счётчик. Сорок семь.")
		_speak("m_return", tr("Пап, я его больше не слышу. Давай сегодня дойдём до школы пешком?"))
	elif waited:
		_speak("m_home", tr("Папа. Я сама дошла."))
		if _paid:
			_goal.text = tr("Первое утро после больницы. У лифта она уже на два шага впереди.")
	else:
		_speak("p_home", tr("Принял смену. Можешь идти домой."))
	# С того же места, что в прологе, видны и кровать, и дверь. Можно подойти.
	room.consume("knock")
	var reveal := create_tween()
	reveal.tween_property(_fade, "color:a", 1.0, .35)
	reveal.tween_callback(_morning)
	reveal.tween_property(_fade, "color:a", 0.0, .8)
	reveal.tween_callback(func(): player.input_locked = false)


func _morning() -> void:
	player.position = Vector3(0,.04,3.46)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.debug_look(-.15,.28)
	player.flashlight_on = false
	if ending == "relief":
		room.flat.worker.position = Vector3(-1.04,0,.26)
		room.flat.worker.rotation.y = 1.18
	else:
		var light := Color("ffce88") if ending == "released" else Color("96b4e8")
		room.flat._light(Vector3(-2.87,2.1,1.15),light,3.6,6.6)
		if stamped and not photo:
			# Имя второго пассажира осталось пустым. До квартиры доехал тот, кто сел рядом.
			room.flat.worker.position = Vector3(.1,0,-3.94)
			room.flat.worker.rotation.y = PI
			room.flat.worker.show()
			Game.play_at(Sfx.step(),room.flat.worker.global_position)
			var stub := Geo.box(room.flat.worker,Vector3(.23,.82,-.145),Vector3(.175,.09,.009),ProcTex.flat(Color("f0da96")),false)
			Geo.label(stub,Vector3(0,0,-.006),"048",180,32,Color("421612"),false,.0015)
			_goal.text = tr("Маша у меня за спиной. А кто тогда у двери с моим билетом?")
		if ending == "released":
			# Вернувшийся билет с одним отверстием, как на компостере в вагоне.
			var paper := Geo.box(room, Vector3(-1.97,.83,1.25),Vector3(.34,.012,.2),room._gold,false)
			Geo.sphere(paper,Vector3(.126,.01,0),.021,room._iron)
			var mark := Geo.label(paper,Vector3(-.03,.01,0),"047",0,46,Color("3c2214"),false,.0028)
			mark.rotation.x = -PI/2


func _process(delta: float) -> void:
	score.archive(place, _voice.playing, waiting, _wake, ending)
	_clock += delta
	_caption_time -= delta
	_speaking = maxf(0, _speaking - delta)
	if _caption_time <= 0:
		_caption.text = ""
	_dot.visible = not player.hands.inspecting and ending.is_empty()
	_roster.visible = place != Place.RECORDS or _caption.text.is_empty()
	if not ending.is_empty():
		_prompt.text = KeyLayout.hint(tr("[E]  Вернуться в меню") if _clock > 3.4 and _speaking <= 0 else "")
		return
	_kit.visible = _speaking <= 0.0
	var kit := Vector2i(roundi(player.battery), player.batteries)
	if kit != _kit_state:
		_kit_state = kit
		_kit.text = KeyLayout.hint(tr("F  Фонарь %d%%    R  Динамо    3  Батарейки ×%d    4 + ЛКМ  Рация") % [kit.x, kit.y])
	_prompt.text = ""
	_prompt.anchor_top = 0.78 if player.hands.inspecting else 0.603
	_prompt.anchor_bottom = _prompt.anchor_top
	if player.hands.inspecting:
		_prompt.text = KeyLayout.hint(tr("Мышь — вращать   /   Q — убрать"))
	elif not busy and (not waiting or _wait_time >= _pattern_time) and is_instance_valid(player._target):
		if place == Place.RECORDS and player._target == room.points.get("tape") and _speaking > 0:
			_prompt.text = tr("Канал 08 занят…")
		else:
			_prompt.text = KeyLayout.hint(player._target.get_prompt(player))
	if mask_on:
		_visor.material.set_shader_parameter("breath", 0.26 + sin(_clock * 2.7) * 0.18)
	if room is Footway and not busy:
		var old: int = room.passed
		room.advance(player,_rhythm,delta)
		if room.passed != old:
			match room.passed:
				1:
					_roster.text = ""
					_goal.text = KeyLayout.hint(tr("На второй полосе погаси фонарь (F). Стой и слушай."))
				2:
					_goal.text = tr("На третьей полосе смотри в сторону выхода. Не оборачивайся.")
				3:
					ready_to_leave = true
					_goal.text = tr("Все три решётки открыты. Иди на платформу.")
					_note(tr("Маш, я стоял. Кто тогда сделал последний шаг?"))
	elif room is EvidenceRoom:
		room.animate(delta, player)
	elif place == Place.FLOOD:
		_water_noise(delta)
		var z := clampf(player.position.z - 3.1, -11, 11)
		var patrol := Vector3(sin(_clock * 1.52) * 1.85, room.pool.position.y - 0.236, z + cos(_clock))
		var below := Vector3(player.position.x, room.pool.position.y - 0.19, player.position.z - 0.39)
		room.swimmer.position = patrol.lerp(below, _wake)
		room.swimmer.rotation.y = sin(_clock) * 0.62
		room.pool.material_override.set_shader_parameter("wake", Vector2(room.swimmer.position.x, room.swimmer.position.z))
	elif place == Place.DUCT and room.points.has("stop"):
		room.fan.rotate_z(delta * 7.7)
	elif place == Place.OLD_STATION and not busy:
		if room.train.phase == NightTrain.Phase.BOARDING and player.position.z > -1.24:
			_next()
		else:
			room.train.tick(delta, player)
	elif waiting:
		if player.global_position.distance_to(Vector3(0, 0, -4.8)) > 2.6:
			_goal.text = tr("Шаги стихли. Вернись к двери № 48.")
			return
		if _wait_time >= _pattern_time:
			_goal.text = tr("За дверью скрипнула половица.")
		_wait_time += delta
		var elapsed := _wait_time - _pattern_time
		if elapsed >= 8.0:
			_finish(true)
		elif elapsed >= 4.0 and elapsed - delta < 4.0:
			Game.play_at(Sfx.door_tap(true), Vector3(0, 1, -4.9))
		elif elapsed >= 2.0 and elapsed - delta < 2.0:
			Game.play_at(Sfx.step(), Vector3(0, 0, -5.7), -4.0)


func radio_pressed(_day: int) -> void:
	if busy or _voice.playing:
		return
	_noise_cue(Sfx.radio(), -18.0, &"Voice")
	if waiting:
		_note(tr("В эфире слышно, как ты дышишь. С той стороны двери дышат в такт."))
	elif place == Place.RECORDS and _heard_tape:
		_note(tr("Без питания откроется дверь справа. С питанием на шлюзе можно идти через насосную."))
	elif place == Place.RECORDS:
		_note(tr("Один ввод. Хватит либо на свет в фотолаборатории, либо на замок."))
	elif place == Place.FLOOD and room.points.has("pump"):
		_note(tr("Насос слева, на средней колонне. Вода проводит звук. Не беги и не крути динамо."))
	else:
		_note(_goal.text)


func _water_noise(delta: float) -> void:
	if not room.points.has("pump"):
		_wake = move_toward(_wake, 0.0, delta)
		player.speed_mult = 1.0 if ready_to_leave else 0.61
		return
	if _drag > 0.0:
		_drag -= delta
		player.speed_mult = 0.06
		_wake = move_toward(_wake, 0.0, delta)
		return
	player.speed_mult = 0.61
	var running := Input.is_action_pressed("run") and not player.crouching and player.velocity.length() > 1.8
	# Треск динамо передаётся по воде. Медленный шаг со светом
	# приближает силуэт, но до захвата его одного недостаточно.
	var previous := _wake
	var lit := player.has_light() and player.velocity.length() > .35
	var target := 1.0 if running or player.cranking else (.42 if lit else 0.0)
	_wake = move_toward(_wake, target, delta * (1.0 if player.cranking else .66))
	var threshold := .52 if running or player.cranking else .26
	if previous < threshold and _wake >= threshold:
		_effect(Sfx.drip(), 2.0)
		if player.cranking:
			_note(tr("Под водой затрещало в такт динамо."), 3.2)
		elif running:
			_note(tr("Всплески за спиной повторяют мой бег. Надо идти тише."), 3.2)
		else:
			_note(tr("Тень движется за пятном света."), 2.5)
	if _wake >= 1.0:
		player.flicker(0.8)
		_effect(Sfx.scrape(), -6.0)
		_drag = 2.65
		player.battery = maxf(0, player.battery - 9)
		_note(tr("Рука не достаёт до рубильника. Меня тянут под воду."), 2.4)
