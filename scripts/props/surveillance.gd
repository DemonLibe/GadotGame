class_name Surveillance
extends CanvasLayer
## Один активный ракурс. Вне поста нет второго рендера мира.
const GREEN := Color("bdffe3")
const AMBER := Color("ffcb73")
const EYES := [
	[Vector3(1.95, -11.95, -32.84), Vector3(-0.86, -14.56, -40.32)],
	[Vector3(-3.87, -11.81, -29.33), Vector3(-0.56, -14.37, -23.11)],
	[Vector3(8.42, -17.01, -7.31), Vector3(-1.92, -19.58, -1.27)],
	[Vector3(0.84, 27.22, -32.86), Vector3(-3.12, 26.06, -34.0)]
]
var apartment: Apartment
var _watched := false
var _cut := 0.0
var _daughter := AudioStreamPlayer.new()
var _caption_line: Label
var active := false
var channel := 0
var _camera := Camera3D.new()
var _effect := ShaderMaterial.new()
var _caption: Label
var _status: Label
var _clock: Label
var _flashlight := false
var _interference := 0.0
var _leave := false
var _main: Main
var _hall: Concourse
var _ghost: MeshInstance3D
var _replay: Double
var _positions: Array[Transform3D] = []
var _frame := 0.0
var _stride := 0.0
const SAMPLE := .1
const FRAMES := 30
var _recorded := false
var _last_status := ""
var _second := -1


var _keys: Label


func setup(main: Main, hall: Concourse) -> void:
	_main = main
	_hall = hall
	visible = false
	layer = 3
	_camera.fov = 68
	_camera.far = 64
	main.level.add_child(_camera)
	_ghost = ExtModels.fixture(main.level, "night_operator", Vector3(-3.45, 25, -34.132), -2.51)
	_ghost.visible = false
	_replay = Double.new()
	_replay.headlamp_on = false
	_replay.visible = false
	_replay.position.y = Level.ROOM_Y
	main.level.add_child(_replay)
	_replay.remove_from_group("day_objects")
	_replay.process_priority = 1
	_replay.set_process(false)
	var image := ColorRect.new()
	add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect.shader = preload("res://scripts/props/monitor.gdshader")
	image.material = _effect
	_caption = _label(image, Control.PRESET_TOP_LEFT, Vector2(45, 34), GREEN, 23)
	_clock = _label(image, Control.PRESET_TOP_RIGHT, Vector2(-45, 34), GREEN, 23)
	_status = _label(image, Control.PRESET_BOTTOM_LEFT, Vector2(45, -77), AMBER, 19)
	_keys = _label(image, Control.PRESET_BOTTOM_LEFT, Vector2(45, -37), GREEN, 18)
	_caption_line = _label(image, Control.PRESET_CENTER_BOTTOM, Vector2(0, -138), Color("ffdfbe"), 19)
	_caption_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Game.prepare_voice(_daughter, "m_fifth")
	_daughter.bus = "Voice"
	add_child(_daughter)
	main.level.get_node("DutyPost").selected.connect(open)
	set_process(false)
	set_process_input(false)


func _label(parent: Control, anchor: int, offset: Vector2, color: Color, size_px: int) -> Label:
	var item := HudWidgets.label("", size_px, color, HudWidgets.mono())
	parent.add_child(item)
	item.add_theme_constant_override("outline_size", 5)
	item.add_theme_color_override("font_outline_color", Color("091514"))
	item.set_anchors_and_offsets_preset(anchor)
	item.grow_horizontal = Control.GROW_DIRECTION_BEGIN if anchor == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END
	item.grow_vertical = Control.GROW_DIRECTION_BEGIN if anchor == Control.PRESET_BOTTOM_LEFT else Control.GROW_DIRECTION_END
	item.position += offset
	return item


## Последние три секунды подхода к пульту. Никакой записи видео или звука.
func remember(delta: float) -> void:
	if active or Game.day != 1 or _main.player.position.y < Level.ROOM_Y-.2:
		return
	_frame += delta
	if _frame >= SAMPLE:
		_frame = fmod(_frame,SAMPLE)
		_positions.append(_main.player.global_transform)
		if _positions.size() > FRAMES:
			_positions.pop_front()


func _playback(delta: float) -> void:
	if _positions.is_empty() or not _replay.visible:
		return
	_frame += delta
	while _frame >= SAMPLE and _positions.size() > 1:
		_frame -= SAMPLE
		_positions.pop_front()
	var pose := _positions[0]
	var angle := 0.0
	if _positions.size() > 1:
		var velocity := pose.origin.distance_to(_positions[1].origin) / SAMPLE
		_stride += delta * minf(velocity, 4.0) * 2.13
		angle = sin(_stride) * .45 * smoothstep(.05,1.4,velocity)
		pose = pose.interpolate_with(_positions[1],_frame / SAMPLE)
	else:
		_replay.reach = move_toward(_replay.reach,1,delta)
		# Обходчик поворачивается к камере, когда игрок уже не может двигаться.
		var to_eye := (_camera.global_position - pose.origin).slide(Vector3.UP)
		if to_eye.length_squared() > .01:
			var stop := Basis.looking_at(to_eye)
			pose.basis = pose.basis.slerp(stop,smoothstep(.8,2.7,_frame))
	_replay.global_transform = pose
	_replay.playback_step(angle)


func reset() -> void:
	_positions.clear()
	_frame = 0
	_stride = 0
	_replay.reach = 0
	if active:
		close()
	_recorded = false
	_watched = false
	_cut = 0.0
	_daughter.stop()
	_main.level.station_lights = true
	_main.level.post_lights = true


func open(first: int) -> void:
	if active or _main.busy or _main.collapsing or _main.player.input_locked:
		return
	active = true
	_leave = false
	visible = true
	_flashlight = _main.player.flashlight_on
	_main.player.flashlight_on = false
	_main.player.input_locked = true
	_main.player.body.hide()
	_main.player.camera.hide()
	_main.hud.set_ingame(false)
	_camera.make_current()
	select(first)
	set_process_input(true)
	set_process(true)


func close() -> void:
	if apartment:
		apartment.hide()
	_daughter.stop()
	_cut = 0
	active = false
	visible = false
	_ghost.hide()
	_replay.hide()
	_replay.set_process(false)
	_main.player.camera.make_current()
	_main.player.camera.show()
	_main.player.body.show()
	_main.player.flashlight_on = _flashlight
	_main.player.input_locked = false
	_main.hud.set_ingame(true)
	set_process_input(false)
	set_process(false)


func select(index: int) -> void:
	if _cut > 0.0:
		_daughter.stop()
		_cut = 0.0
	# После встречи с дверью пропадает синхронизация. В описи по-прежнему четыре камеры.
	var anomaly := not _watched and not Game.tape_found and (Game.day > 3 or (Game.day == 3 and Game.tasks_progress("door") > 0))
	channel = wrapi(index, 0, EYES.size() + int(anomaly))
	var hint := tr("A / D  КАМЕРЫ      E / ESC  ВЫХОД")
	if channel != 4:
		hint = tr("A / D  КАМЕРЫ      F  СВЕТ      E / ESC  ВЫХОД")
		if _hall.accessible:
			hint = tr("A / D  КАМЕРЫ      F  СВЕТ      R  ВЫЗОВ ПОЕЗДА      E / ESC  ВЫХОД")
	_keys.text = KeyLayout.hint(hint)
	_caption_line.text = ""
	_second = -1
	_replay.visible = channel == 3 and Game.day == 1 and not _positions.is_empty()
	_replay.set_process(_replay.visible)
	_ghost.visible = channel == 3 and not _replay.visible
	_playback(0)
	if apartment:
		apartment.visible = channel == 4
	if channel == 4:
		_show_flat()
		return
	var names := [tr("СТАНЦИЯ «ПРОЛЕТАРСКАЯ»"), tr("ВЕСТИБЮЛЬ"), tr("ПУТЬ 02"), tr("ПОСТ ДЕЖУРНОГО")]
	_camera.global_position = EYES[channel][0]
	_camera.look_at(EYES[channel][1])
	_camera.fov = [67.0, 68.0, 60.0, 55.0][channel]
	_caption.text = "●  0%d  /  %s" % [channel + 1, names[channel]]
	if channel == 3 and not _recorded:
		_recorded = true
		if not _replay.visible:
			Game.say(tr("На четвёртой камере я всё ещё сижу у пульта. Видно даже зашитый рукав."))
	_interference = 1.0
	Game.play_ui(Sfx.click(), -9.0)


func _show_flat() -> void:
	if not apartment:
		apartment = Apartment.new()
		apartment.position = Vector3(0, 128, 0)
		_main.level.add_child(apartment)
	_camera.global_position = apartment.to_global(Apartment.EYE)
	_camera.look_at(apartment.to_global(Apartment.AIM))
	_camera.fov = 66
	_caption.text = tr("●  05  /  АРХИВ · ДВЕРЬ № 48")
	_interference = 1.0
	if not _watched:
		_cut = _daughter.stream.get_length() + 1.0
		_daughter.play()
		_caption_line.text = tr("Папа, а почему ты стоишь в коридоре, если ты сейчас на работе?")


func _light_on() -> bool:
	if channel == 4:
		return false
	if channel == 0:
		return _main.level.station_lights
	if channel == 3:
		return _main.level.post_lights
	return _hall.circuits[channel - 1]


func toggle_lights() -> void:
	if channel == 4:
		Game.play_ui(Sfx.radio(), -14.0)
		return
	var enabled := not _light_on()
	match channel:
		0: _main.level.station_lights = enabled
		3: _main.level.post_lights = enabled
		_: _hall.set_lights(channel - 1, enabled)
	Game.play_ui(Sfx.clank(), -11.0)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		# Игрок обрабатывает E опросом в _process. Закрываем после этого опроса.
		_leave = true
	elif event.is_action_pressed("move_left"):
		select(channel - 1)
	elif event.is_action_pressed("move_right"):
		select(channel + 1)
	elif event.is_action_pressed("flashlight"):
		toggle_lights()
	elif event.is_action_pressed("crank"):
		if channel != 4 and _hall.accessible:
			select(2)
			_hall.train.request()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _leave or _main.busy or _main.collapsing:
		close()
		return
	_playback(delta)
	_interference = maxf(0.0, _interference - delta * 5.0)
	_effect.set_shader_parameter("retune", _interference)
	var elapsed := int(Game.shift_seconds)
	if elapsed != _second:
		_second = elapsed
		if _replay.visible:
			elapsed = maxi(0,elapsed-ceili(_positions.size()*SAMPLE))
		_clock.text = "REC   %02d:%02d:%02d" % [elapsed / 3600, (elapsed / 60) % 60, elapsed % 60]
	if channel == 4:
		_status.text = tr("ЗАПИСЬ НЕ ИЗ СЕТИ СТАНЦИИ")
		_clock.text = "--:--:--"
		_last_status = ""
		if _cut > 0:
			_cut -= delta
			if _cut < 0.44:
				_interference = 1.0
			if _cut <= 0:
				_watched = true
				Game.trace_channel()
				close()
				_main.phone.channel_call()
		return
	var state := tr("СВЕТ ВКЛ") if _light_on() and not _main.level.blackout else tr("СВЕТ ВЫКЛ")
	if not _hall.accessible:
		state += tr("     /     ПУТЬ 02 ЗАКРЫТ")
	elif _hall.train.phase == NightTrain.Phase.WAITING:
		state += tr("     /     02   НЕТ ДВИЖЕНИЯ")
	elif _hall.train.phase in [NightTrain.Phase.BRAKING, NightTrain.Phase.OPENING]:
		state += tr("     /     02   ПРИБЫВАЕТ")
	elif _hall.train.phase == NightTrain.Phase.BOARDING:
		state += tr("     /     02   ДВЕРИ ОТКРЫТЫ")
	else:
		state += tr("     /     02   РЕЙС ЗАВЕРШЁН")
	if state != _last_status:
		_last_status = state
		_status.text = state
