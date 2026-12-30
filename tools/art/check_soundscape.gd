extends SceneTree
## Проверяем маршрутизацию, паузы и громкости. Субъективное прослушивание отдельно.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _run() -> void:
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	game.reset_story()
	game.pending_day = 3
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.6).timeout
	m.director.set_process(false)
	m.dispatcher.stop()
	m.set_process(false)
	var p = m.player
	p.set_physics_process(false)
	p.set_process(false)
	p.position = Vector3(1.2,-15,-67)
	var a = m.ambience
	a.set_process(false)
	a.silence(0.0)
	a._next = 0
	a._drop = 0
	a.leave_space(true,false)
	a._process(.27)
	_check(a._last == -1 and a._mix < -8, "Dialogue masked")
	a._process(2.4)
	var sound: int = a._last
	var side: float = a._side
	_check(sound >= 0 and a._gap >= 4,"No distant sound")
	a._distant.stop()
	a._process(1)
	_check(a._drop < 0 and a._side == side, "Drip overlaps distant sound")
	a._process(3.2)
	_check(a._side != side and a._drop > 0, "Missing water drop")
	a._distant.stop()
	a._next = 0
	a._process(3.2)
	_check(a._last != sound,"Repeated sound")
	a.silence(2)
	a.silence(.3)
	a._process(1)
	_check(a.is_silent() and not a._distant.playing,"Short event broke silence")
	a.silence(0)
	p.hiding = true
	a.leave_space(false,false)
	_check(a._gap > 2 and a._focus > 0, "Noise in cover")
	p.hiding = false
	p.climbing = true
	for tick in 30:
		a._process(1.0/30)
	_check(a._wind.volume_db > a._drone.volume_db, "Shaft wind missing")
	p.climbing = false
	var music = m.score
	music.set_process(false)
	m.stalker.mode = "hunt"
	m.stalker._chasing = true
	music.underground(m,false)
	m.stalker._chasing = false
	music._process(.45)
	music.underground(m,false)
	_check(music.target.z > -22, "Chase cut short")
	m.stalker._listen = 1
	music.underground(m,false)
	_check(music.target.z <= -70 and music._chase_tail == 0,"Music under listening")
	m.stalker.hide_now()
	await _door(m)
	await _calls(m)
	m.queue_free()
	print("SOUNDSCAPE FAILED" if failed else "SOUNDSCAPE OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))


func _door(m) -> void:
	var door = load("res://scripts/props/room_door.gd").new()
	m.add_child(door)
	door.position = Vector3(0,100,0)
	var source := AudioStreamPlayer3D.new()
	m.add_child(source)
	var settings = root.get_node("Settings")
	for side in [-1,1]:
		m.player.position = Vector3(0,100,2*side)
		source.position = Vector3(0,101,-2*side)
		for opened in [false,true]:
			door.set_open(opened)
			await physics_frame
			await physics_frame
			var bus: StringName = settings.spatial_bus(source)
			_check(bus == (&"Room" if opened else &"BehindWall"), "Door acoustics " + str(side))


func _calls(m) -> void:
	var radio = m.dispatcher
	var phone = m.phone
	phone.stop()
	phone.ring([["m_call", "test"]])
	_check(phone.is_ringing(), "Missing ring")
	radio.speak(["b1_0"])
	_check(radio.speaking and not phone.is_ringing() and not phone._ring.playing, "Phone and radio overlap")
	await create_timer(.48).timeout
	_check(not phone.is_ringing() and radio._speech.playing, "Ring during briefing")
	radio.stop()
	await create_timer(.56).timeout
	_check(phone.is_ringing(), "Lost phone call")
	phone.interact(m.player)
	radio.briefing(1)
	await create_timer(.48).timeout
	_check(phone.in_call() and radio.speaking and not radio._speech.playing and not radio._static.playing, "Radio interrupted call")
	phone.stop()
	await create_timer(.6).timeout
	_check(radio._speech.playing, "Lost queued briefing")
	radio.stop()
	phone.ring([["m_call", "test"]])
	phone.interact(m.player)
	radio.briefing(1)
	radio.reset_shift()
	phone.stop()
	await create_timer(.65).timeout
	_check(not radio.speaking and not radio._speech.playing, "Briefing leaked into next shift")
