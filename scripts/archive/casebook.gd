extends CanvasLayer
## Время, заряд и голоса основной сцены стоят, пока открыто дело.
const Docs := preload("res://scripts/archive/documents.gd")
const Memory := preload("res://scripts/archive/memory.gd")
const Photo := preload("res://scripts/archive/print.gd")
const INK := Color("242420")
const OXIDE := Color("87392b")
const PAGE := Vector2(1160, 644)

var limit := 1
var selected := 1
var rhythm := Vector2.ZERO
var memory: Control
var _previous_mouse: Input.MouseMode
var _desk := Control.new()
var _voice := AudioStreamPlayer.new()
var _list: Array[int] = []
var _rows := {}
var _source: Label
var _title: Label
var _date: Label
var _body: Label
var _quote: Label
var _photo := Photo.new()
var _listen: Button
var _enter: Button
var _reveal: Button
var _position: ColorRect
var _closing := false


func _ready() -> void:
	name = "Casebook"
	layer = 45
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_previous_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dark := ColorRect.new()
	dark.color = Color("091214f9")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	_voice.bus = "Voice"
	_voice.finished.connect(_refresh_audio)
	add_child(_voice)
	add_child(_desk)
	_desk.size = PAGE
	get_viewport().size_changed.connect(_fit)
	_fit()
	_build()
	_select(selected)


func _fit() -> void:
	var space := get_viewport().get_visible_rect().size
	var k := minf(1.0, minf((space.x - 26) / PAGE.x, (space.y - 20) / PAGE.y))
	_desk.scale = Vector2.ONE * k
	_desk.position = ((space - PAGE * k) * .5).round()


func _bar(at: Vector2, dimensions: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = dimensions
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.add_child(rect)
	return rect


func _label(words: String, at: Vector2, width: float, px: int, color: Color, font: Font = null) -> Label:
	var label := StationUI.label(words, px, color, font)
	label.position = at
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size.x = width
	_desk.add_child(label)
	return label


func _button(words: String, at: Vector2, dimensions: Vector2, action: Callable, primary := false) -> Button:
	var btn := StationUI.button(words, action, primary)
	btn.position = at
	btn.size = dimensions
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_desk.add_child(btn)
	return btn


func _build() -> void:
	_label(tr("АРХИВ ПРОЛЕТАРСКОЙ"), Vector2(0,0), 450, 32, StationUI.WHITE)
	_label(tr("ОПИСЬ  08    /    СЛУЖЕБНЫЕ МАТЕРИАЛЫ"), Vector2(466,15), 485, 15, StationUI.SILVER, HudWidgets.mono())
	_button(tr("Закрыть   Esc"), Vector2(1002,4), Vector2(158,42), close)
	_bar(Vector2(0,61), Vector2(1160,2), StationUI.LINE)
	for id in Docs.FILES:
		if id > limit:
			continue
		var file: Dictionary = Docs.FILES[id]
		var row := _button("%s    %s" % [file.date, tr(file.title)], Vector2(0,82+_list.size()*61), Vector2(294,55), _select.bind(id))
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 17)
		_list.append(id)
		_rows[id] = row
	_label(tr("←  →     Листать по датам"),Vector2(4,583),290,18,StationUI.SILVER)
	_bar(Vector2(318,82),Vector2(842,482),Color("ded2b4"))
	_bar(Vector2(318,82),Vector2(9,482),Color("8d4836"))
	_source = _label("",Vector2(354,107),575,16,OXIDE,HudWidgets.mono())
	_date = _label("",Vector2(984,105),155,18,OXIDE,HudWidgets.mono())
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bar(Vector2(354,143),Vector2(775,1),Color("766953"))
	_title = _label("",Vector2(354,151),525,34,INK,HudWidgets.oswald(600))
	_body = _label("",Vector2(354,207),516,17,INK,HudWidgets.mono())
	_body.add_theme_constant_override("line_spacing", 2)
	_bar(Vector2(890,169),Vector2(240,253),Color("b5a886"))
	_bar(Vector2(887,166),Vector2(240,253),Color("efe5cd"))
	_photo.position = Vector2(897,176)
	_photo.size = Vector2(220,229)
	_desk.add_child(_photo)
	_bar(Vector2(354,461),Vector2(775,1),Color("94866a"))
	_quote = _label("",Vector2(354,475),773,23,OXIDE,HudWidgets.oswald(500))
	_reveal = _button(tr("F2    /    Прочитать итог без просмотра"),Vector2(354,395),Vector2(475,48),_show_result)
	_listen = _button("",Vector2(318,581),Vector2(333,54),_toggle_audio)
	_position = _bar(Vector2(318,632),Vector2(0,3),StationUI.GOLD)
	_enter = _button("",Vector2(665,581),Vector2(495,54),reconstruct,true)


func _select(id: int) -> void:
	if not _list.has(id):
		return
	selected = id
	_voice.stop()
	var file: Dictionary = Docs.FILES[id]
	for key in _list:
		var row: Button = _rows[key]
		row.add_theme_stylebox_override("normal", StationUI.panel(StationUI.GOLD if key == id else Color("1e2d2e"), 10))
		row.add_theme_color_override("font_color", StationUI.INK if key == id else StationUI.WHITE)
	_source.text = tr(file.source).to_upper()
	_date.text = file.date
	_title.text = tr(file.title)
	_reveal.visible = file.has("preview") and id not in Game.opened_reels
	_body.text = tr(file.preview) if _reveal.visible else tr(file.body)
	_quote.text = tr("Расшифровка появится при прослушивании.") if _reveal.visible else "«%s»" % tr(file.line)
	_photo.develop(id, _reveal.visible)
	_enter.visible = id in [2,8]
	_enter.text = tr("Enter    /    Вспомнить проходку 1979 года") if id == 2 else tr("Enter    /    Вернуться к турникету 1986 года")
	Game.prepare_voice(_voice, "file_%d" % id)
	_refresh_audio()


func _process(_delta: float) -> void:
	if _voice.playing:
		_position.size.x = clampf(_voice.get_playback_position() / _voice.stream.get_length(),0,1) * _listen.size.x


func _refresh_audio() -> void:
	_listen.text = tr("Пробел    /    Остановить") if _voice.playing else tr("Пробел    /    Слушать запись")
	_position.size.x = 0


func _toggle_audio() -> void:
	if _voice.playing:
		_voice.stop()
	else:
		_quote.text = "«%s»" % tr(Docs.FILES[selected].line)
		_voice.play()
	_refresh_audio()


func _show_result() -> void:
	if _reveal.visible:
		Game.reveal_reel(selected)
		_select(selected)


func reconstruct() -> void:
	if selected not in [2,8] or memory:
		return
	_voice.stop()
	_refresh_audio()
	_desk.hide()
	memory = Memory.new()
	memory.incident = selected == 8
	memory.rhythm = rhythm
	memory.finished.connect(_back)
	add_child(memory)


func _back() -> void:
	if memory.phase == Memory.Phase.DONE:
		_show_result()
	memory.queue_free()
	memory = null
	_desk.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if memory:
		if event.is_action_pressed("ui_cancel"):
			_back()
		else:
			memory.control(event)
		get_viewport().set_input_as_handled()
		return
	var step := 0
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("diary"):
		close()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		step = -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_UP, KEY_PAGEUP: step = -1
			KEY_RIGHT, KEY_DOWN, KEY_PAGEDOWN: step = 1
			KEY_SPACE: _toggle_audio()
			KEY_F2: _show_result()
			KEY_ENTER, KEY_KP_ENTER: reconstruct()
			_: return
	else:
		return
	if step:
		_select(_list[posmod(_list.find(selected)+step,_list.size())])
	get_viewport().set_input_as_handled()


func close() -> void:
	if _closing:
		return
	_closing = true
	_voice.stop()
	# Не позволяем клавише закрытия сработать ещё раз в игре.
	await get_tree().process_frame
	await get_tree().process_frame
	Input.mouse_mode = _previous_mouse
	get_tree().paused = false
	queue_free()
