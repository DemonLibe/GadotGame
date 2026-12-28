class_name SettingsPanel
extends VBoxContainer
## Экран настроек: общий для главного меню и паузы. Значения сразу применяются и сохраняются.

signal closed

const AMBER := StationUI.GOLD
const TEXT := StationUI.WHITE
const DIM := StationUI.SILVER

var _rows: Dictionary = {}  # ключ настройки → элемент управления
var _back: Button
var _language_row: HBoxContainer
var _language: OptionButton
var _quality := OptionButton.new()


var _tabs: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _content: VBoxContainer
var _preview: Label


func _ready() -> void:
	add_theme_constant_override("separation", 15)
	custom_minimum_size.x = 698
	add_child(StationUI.label("НАСТРОЙКИ",32,TEXT))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",4)
	add_child(tabs)
	for title in ["Игра", "Звук", "Изображение", "Интерфейс"]:
		var b := StationUI.button(title,_select_tab.bind(_tabs.size()))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		tabs.add_child(b)
		_tabs.append(b)
		var page := VBoxContainer.new()
		page.custom_minimum_size.y = 233
		page.add_theme_constant_override("separation",10)
		_pages.append(page)
		add_child(page)

	_content = _pages[0]
	_language_row = HBoxContainer.new()
	_content.add_child(_language_row)
	_language_row.add_child(_row_label("Язык"))
	_language = OptionButton.new()
	_language.add_item("Русский")
	_language.add_item("English")
	_language.item_selected.connect(func(index: int): Settings.set_value("language", "en" if index == 1 else "ru"))
	_language_row.add_child(_language)
	_style_option(_language)
	_slider("mouse_sens", "Чувствительность мыши", 0.2, 3.0, 0.05, func(v): return "%.2f×" % v)
	_slider("shake","Тряска камеры",0.0,1.0,.05,_percent)
	_check("invert_y", "Инвертировать по вертикали")
	_check("interference", "Сложный режим — помехи пеленга при страхе")
	_content = _pages[1]
	_slider("master", "Общая громкость", 0.0, 1.0, 0.05, _percent)
	_slider("voice", "Громкость голосов", 0.0, 1.0, 0.05, _percent)
	_slider("ambience", "Гул подземелья", 0.0, 1.0, 0.05, _percent)
	_slider("music", "Музыка игры и меню", 0.0, 1.0, 0.05, _percent)
	_content = _pages[2]
	var row := HBoxContainer.new()
	_content.add_child(row)
	row.add_child(_row_label("Качество графики"))
	for option in ["Низкое","Среднее","Высокое","Ультра"]:
		_quality.add_item(option)
	_quality.item_selected.connect(func(index: int): Settings.set_value("quality",index))
	row.add_child(_quality)
	_style_option(_quality)
	_slider("fov", "Поле зрения", 55.0, 100.0, 1.0, func(v): return "%d°" % int(v))
	_slider("brightness", "Яркость", 0.6, 1.6, 0.05, _percent)
	_check("grain", "Плёночное зерно")
	_check("fullscreen", "Во весь экран")
	_content = _pages[3]
	_slider("ui_scale", "Масштаб интерфейса", 0.8, 1.25, 0.05, _percent, true)
	_slider("subtitle_scale","Размер субтитров",.9,1.4,.1,_percent)
	_check("subtitle_solid", "Плотный фон субтитров")
	_check("pin_tasks", "Всегда показывать путевой лист")
	_check("immersive", "Погружение: без листа дел и подсказок (Tab — лист, J — дневник)")
	_preview = StationUI.label("Обходчик, приём. Говорит диспетчер.",19,Dispatcher.COLOR)
	_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(_preview)

	add_child(StationUI.rule())
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",12)
	add_child(bar)
	bar.add_child(StationUI.button("Сбросить",_on_reset))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	_back = StationUI.button("Назад",func(): closed.emit(),true)
	bar.add_child(_back)
	Settings.changed.connect(_refresh)
	_refresh()
	_select_tab(0)


func _style_option(option: OptionButton) -> void:
	option.custom_minimum_size.x = 230
	option.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed"]:
		var st := StationUI.panel(Color("253637") if state=="normal" else Color("374a4c"),5)
		st.content_margin_left = 12
		option.add_theme_stylebox_override(state,st)
	var focus := StationUI.panel(Color.TRANSPARENT)
	focus.border_color = AMBER
	focus.border_width_bottom = 2
	option.add_theme_stylebox_override("focus",focus)


func _select_tab(index: int) -> void:
	for i in _pages.size():
		var selected := index == i
		_pages[i].visible = selected
		_tabs[i].set_pressed_no_signal(selected)
		_tabs[i].add_theme_color_override("font_focus_color",StationUI.INK if selected else TEXT)


func open(allow_language := true) -> void:
	_language_row.visible = allow_language
	visible = true
	_refresh()
	_select_tab(0)
	_tabs[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _on_reset() -> void:
	Settings.reset()


func _refresh() -> void:
	var size := roundi(20 * float(Settings.get_value("subtitle_scale")))
	_preview.add_theme_font_size_override("font_size",size)
	_preview.add_theme_stylebox_override("normal",HudWidgets.caption_background())
	_rows["immersive"].text = KeyLayout.hint(tr("Погружение: без листа дел и подсказок (Tab — лист, J — дневник)"))
	_rows["pin_tasks"].disabled = Settings.get_value("immersive")
	_quality.select(int(Settings.get_value("quality")))
	_language.select(1 if Settings.get_value("language") == "en" else 0)
	for key in _rows:
		var c: Control = _rows[key]
		if c is HSlider:
			(c as HSlider).set_value_no_signal(float(Settings.get_value(key)))
			c.get_meta("update").call()
		elif c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(bool(Settings.get_value(key)))


static func _percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## on_release — применять, только когда ползунок отпустили (масштаб интерфейса двигает сам ползунок под мышью).
func _slider(key: String, text: String, lo: float, hi: float, step: float, fmt: Callable, on_release := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_content.add_child(row)
	var name_label := _row_label(text)
	row.add_child(name_label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(210, 26)
	s.focus_mode = Control.FOCUS_ALL
	_style_slider(s)
	row.add_child(s)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(64, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_override("font",HudWidgets.mono())
	value_label.add_theme_font_size_override("font_size", 16)
	value_label.add_theme_color_override("font_color", DIM)
	row.add_child(value_label)
	var update := func(): value_label.text = fmt.call(s.value)
	s.set_meta("update", update)
	var dragging := [false]
	s.value_changed.connect(func(v: float):
		update.call()
		if not (on_release and dragging[0]):
			Settings.set_value(key, v))
	if on_release:
		s.drag_started.connect(func(): dragging[0] = true)
		s.drag_ended.connect(func(_changed: bool):
			dragging[0] = false
			Settings.set_value(key, s.value))
	s.focus_entered.connect(func(): name_label.add_theme_color_override("font_color", AMBER))
	s.focus_exited.connect(func(): name_label.add_theme_color_override("font_color", TEXT))
	_rows[key] = s


func _check(key: String, text: String) -> void:
	var c := CheckBox.new()
	c.text = text
	c.focus_mode = Control.FOCUS_ALL
	c.add_theme_font_size_override("font_size", 18)
	c.add_theme_color_override("font_color", TEXT)
	c.add_theme_color_override("font_hover_color", AMBER)
	c.add_theme_color_override("font_focus_color", AMBER)
	c.add_theme_color_override("font_pressed_color", TEXT)
	c.add_theme_color_override("font_hover_pressed_color", AMBER)
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	c.add_theme_icon_override("unchecked", _box_icon(TEXT, false))
	c.add_theme_icon_override("checked", _box_icon(AMBER, true))
	c.toggled.connect(func(on: bool): Settings.set_value(key, on))
	_content.add_child(c)
	_rows[key] = c


func _row_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(270, 0)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", TEXT)
	return l


func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	track.set_corner_radius_all(2)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(AMBER, 0.7)
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	knob.fill(Color(0, 0, 0, 0))
	for y in 14:
		for x in 14:
			if Vector2(x - 6.5, y - 6.5).length() <= 6.5:
				knob.set_pixel(x, y, TEXT)
	var hot := knob.duplicate() as Image
	for y in 14:
		for x in 14:
			if hot.get_pixel(x, y).a > 0.0:
				hot.set_pixel(x, y, AMBER)
	s.add_theme_icon_override("grabber", ImageTexture.create_from_image(knob))
	s.add_theme_icon_override("grabber_highlight", ImageTexture.create_from_image(hot))


## Квадратик флажка: рамка, у включённого — с заливкой.
static func _box_icon(color: Color, filled: bool) -> ImageTexture:
	var n := 18
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var edge := x < 2 or y < 2 or x >= n - 2 or y >= n - 2
			var inner := x >= 5 and y >= 5 and x < n - 5 and y < n - 5
			if edge or (filled and inner):
				img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)
