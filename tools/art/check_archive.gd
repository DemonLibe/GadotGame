extends SceneTree
## Обе реконструкции через игровой ввод, в отдельном профиле.
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _press(key) -> void:
	var event
	if key is String:
		event = InputEventAction.new()
		event.action = key
	else:
		event = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _walk(seconds: float) -> void:
	Input.action_press("move_forward")
	await create_timer(seconds).timeout
	Input.action_release("move_forward")
	await process_frame


func _run() -> void:
	root.size = Vector2i(1280,720)
	await process_frame
	var game = root.get_node("Game")
	for path in [game.SAVE_PATH,game.EPISODE_FILE,root.get_node("Meta").SAVE_PATH]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(1)
			return
	var settings = root.get_node("Settings")
	settings.persist = false
	settings.set_value("language","ru")
	game.reset_story()
	game.pending_day = 2
	game.active_run = true
	game.network_seed = 57318
	game.knock = Vector2(.42,.71)
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(1.0).timeout
	_check(is_instance_valid(m.hud._record), "Missing opening tape")
	await _press(KEY_ENTER)
	var desk = m.hud.get_node_or_null("Casebook")
	if not paused or not desk or not desk.memory:
		push_error("Cannot enter 1979 from the opening tape")
		quit(1)
		return
	_check(desk._list == [1,2], "Future records available")
	_check(desk.memory.rhythm == game.knock, "Knock not transferred")
	await create_timer(5.5).timeout
	_check(m.busy and is_instance_valid(m.hud._record), "Shift started while reading")
	await _press(KEY_ESCAPE)
	_check(paused and not desk.memory, "Escape did not return to dossier")
	_check(desk._reveal.visible and not game.opened_reels.has(2), "Early exit revealed the ending")
	await _press("diary")
	_check(not paused and not m.hud.is_diary_open(), "J leaked into the diary")
	await create_timer(5.5).timeout
	m.director.set_process(false)
	m.dispatcher.stop()
	m.player.input_locked = false
	await _press("diary")
	_check(m.hud.is_diary_open(), "Diary not opened")
	await _press(KEY_ENTER)
	desk = m.hud.get_node_or_null("Casebook")
	if not paused or not desk:
		push_error("Cannot open casebook from diary")
		quit(1)
		return
	var charge: float = m.player.battery
	var clock: float = game.shift_seconds
	await _press(KEY_SPACE)
	_check(desk._voice.playing, "Recording not started")
	await _press(KEY_LEFT)
	_check(desk.selected == 1 and not desk._voice.playing, "Recording overlaps next document")
	await _press(KEY_ENTER)
	_check(not desk.memory, "Unexpected reconstruction")
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	var pit = desk.memory
	_check(pit._hint.size.y < 85, "Movement hint covers the view")
	await _press("interact")
	_check(pit._hits == 0, "Able to break wall from a distance")
	await _walk(2.4)
	for i in 7:
		await _press("interact")
		await create_timer(2.2 if i == 2 else 1.0).timeout
	_check(pit.phase == pit.Phase.LIGHT, "Wall did not break")
	for row in pit.stage.wall:
		for piece in row.get_children():
			_check(piece.transform.is_finite(), "Invalid rubble transform")
	await _walk(2.0)
	await _press("interact")
	_check(pit.phase == pit.Phase.TURN and not pit.stage.lamp.visible, "Cannot take lamp")
	_check(pit._hint.text.is_empty() and not pit._worker.visible, "Echo telegraphed before the sound")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(PI/load("res://scripts/player.gd").MOUSE_SENS,0)
	root.push_input(motion,true)
	await create_timer(8).timeout
	_check(pit.phase == pit.Phase.DONE, "Double did not appear")
	await _press("interact")
	_check(not desk.memory and paused, "Film did not return to dossier")
	_check(not desk._reveal.visible and game.opened_reels.has(2), "Completed reel not revealed")
	_check(clock == game.shift_seconds and charge == m.player.battery, "Reading consumed shift time or charge")
	await _press(KEY_ESCAPE)
	_check(not paused and m.state == "playing", "Pause menu leaked through")
	m.queue_free()
	await process_frame
	var episode = load("res://scenes/archive.tscn").instantiate()
	root.add_child(episode)
	current_scene = episode
	await create_timer(.8).timeout
	await _press("diary")
	desk = episode.get_node_or_null("Casebook")
	if not desk or not paused:
		push_error("Cannot access depot records")
		quit(1)
		return
	_check(desk._list.size() == 3, "Incident revealed before the records room")
	await _press(KEY_ESCAPE)
	episode._load_place(episode.Place.RECORDS)
	await create_timer(.8).timeout
	var saved := FileAccess.get_file_as_bytes(game.EPISODE_FILE)
	for lang in ["ru","en"]:
		settings.set_value("language",lang)
		await _press("diary")
		desk = episode.get_node("Casebook")
		_check(desk.selected == 8 and desk._list.size() == 8, "Missing incident file")
		for i in 8:
			await _press(KEY_RIGHT)
			var id: int = desk.selected
			var entry: Dictionary = desk.Docs.FILES[id]
			var expected: String = entry.preview if desk._reveal.visible else entry.body
			_check((desk._body.text != expected) == (lang == "en"), "Wrong language %d" % id)
			_check(desk._body.get_minimum_size().y < 249 and desk._quote.get_minimum_size().y <= 83, "Text overflow %s %d" % [lang,id])
			_check(desk._rows[id].size.x <= 307, "Title overflow %s %d" % [lang,id])
			_check(desk._voice.stream.resource_path.contains("/en/") == (lang == "en"), "Wrong voice %d" % id)
		_check(desk._reveal.visible == (lang == "ru"), "Incident page has wrong disclosure state")
		await _press(KEY_ENTER)
		var hall = desk.memory
		_check(hall.incident and hall.stage.counter.text == "046", "Wrong film")
		await _press("interact")
		await create_timer(3.6).timeout
		_check(hall.phase == hall.Phase.REPORT and hall.stage.counter.text == "047", "Missing last passenger")
		await _press("inspect" if lang == "en" else "interact")
		var cut: bool = lang == "en"
		await create_timer(.42).timeout
		_check(hall.panel.detached == cut, "Microphone choice lost")
		_check(hall.panel.glove.position.x < .15, "Hand did not reach the console")
		await create_timer(.56).timeout
		_check(hall._flood.visible != cut, "No silence after disconnect")
		_check((hall.panel.plug.position.x > -.1) == cut, "Plug did not match player action")
		await create_timer(1.25).timeout
		_check((hall.panel.speaker.stream != null) == cut and (hall._voice.stream != null) != cut, "Wrong source for report")
		await create_timer(5.0).timeout
		_check(hall.phase == hall.Phase.DONE and hall.stage.counter.text == "048" and hall.stage.clock.text == "05:48", "Missing 48")
		await _press("interact")
		await _press("diary")
		_check(not paused and episode.place == episode.Place.RECORDS, "Episode not resumed")
		_check(episode.room.counter.text == "0 4 8" and episode.room.total_known, "Count did not follow disclosure")
		_check(saved == FileAccess.get_file_as_bytes(game.EPISODE_FILE), "Episode save changed")
	episode.queue_free()
	await process_frame
	if not failed:
		print("ARCHIVE OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))
