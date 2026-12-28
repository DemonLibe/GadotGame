class_name Menu
extends CanvasLayer
## Главное меню и пауза используют одни и те же страницы.

signal archive
signal new_game
signal continue_game
signal resume
signal main_menu
signal quit

var _shade := ColorRect.new()
var _box := VBoxContainer.new()
var _title: Label
var _sub: Label
var _buttons := VBoxContainer.new()
var _footer := HBoxContainer.new()
var _page := PanelContainer.new()
var _guide := VBoxContainer.new()
var _guide_back: Button
var _edit_keys: Button
var _key_panel := KeyPanel.new()
var _settings := SettingsPanel.new()
var _ach := AchievementsPanel.new()
var _mode := ""
var _saved_day := 1
var _settings_locale := ""
var _return_index := 0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = HudWidgets.theme()
	root.theme.set_constant("outline_size","Label",0)
	add_child(root)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0,.27,.54,1])
	gradient.colors = PackedColorArray([Color("040908f9"),Color("050a0ae4"),Color("06090938"),Color("00000012")])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	var fade := TextureRect.new()
	fade.texture = tex
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fade)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_shade)

	var rail := CenterContainer.new()
	rail.anchor_left = .076
	rail.anchor_right = .076
	rail.anchor_bottom = 1.0
	rail.offset_bottom = -42.0
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rail)
	_box.custom_minimum_size.x = 412
	_box.add_theme_constant_override("separation",0)
	rail.add_child(_box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",12)
	_box.add_child(line)
	var code := StationUI.label("08",16,StationUI.INK,HudWidgets.mono())
	code.add_theme_stylebox_override("normal",StationUI.panel(StationUI.GOLD,4))
	line.add_child(code)
	line.add_child(StationUI.label("СТАНЦИЯ «ПРОЛЕТАРСКАЯ»",15,StationUI.GOLD,HudWidgets.mono()))
	var dash := StationUI.rule()
	dash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dash.color = Color(StationUI.GOLD,.6)
	line.add_child(dash)
	_title = StationUI.label("",94,StationUI.WHITE,HudWidgets.oswald(650))
	_box.add_child(_title)
	_sub = StationUI.label("",18,StationUI.SILVER,HudWidgets.mono())
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_sub)
	var spacer := Control.new()
	spacer.name = "Gap"
	_box.add_child(spacer)
	_box.add_child(_buttons)
	_footer.anchor_left = .076
	_footer.anchor_right = .94
	_footer.anchor_top = 1
	_footer.anchor_bottom = 1
	_footer.offset_top = -54
	_footer.offset_bottom = -22
	_footer.add_theme_constant_override("separation",10)
	root.add_child(_footer)
	_footer.add_child(StationUI.key("↑ ↓",54))
	_footer.add_child(StationUI.label("Выбор",16,StationUI.SILVER))
	var space := Control.new()
	space.custom_minimum_size.x = 10
	_footer.add_child(space)
	_footer.add_child(StationUI.key("Enter",62))
	_footer.add_child(StationUI.label("Подтвердить",16,StationUI.SILVER))
	var version := StationUI.label("v"+str(ProjectSettings.get_setting("application/config/version","")),15,StationUI.SILVER,HudWidgets.mono())
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(version)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	_page.add_theme_stylebox_override("panel",StationUI.sheet())
	center.add_child(_page)
	_page.add_child(_settings)
	_settings.closed.connect(_close_settings)
	_page.add_child(_ach)
	_ach.closed.connect(_close_achievements)
	_page.add_child(_guide)
	_page.add_child(_key_panel)
	_key_panel.closed.connect(_back_to_guide)
	_page.hide()
	get_viewport().size_changed.connect(_fit)
	visible = false


func _fit() -> void:
	var height := get_viewport().get_visible_rect().size.y
	var compact := height < 670 or (_buttons.get_child_count() >= 8 and height < 709)
	_title.add_theme_font_size_override("font_size", (72 if compact else 94) if _mode == "main" else 60)
	_box.get_node("Gap").custom_minimum_size.y = 17 if compact else 30
	_buttons.add_theme_constant_override("separation",2 if compact else 4)
	for b in _buttons.get_children():
		b.custom_minimum_size.y = 36 if compact else 43
		b.add_theme_font_size_override("font_size",20 if compact else 23)
	_box.queue_sort()


func show_main(saved_day: int) -> void:
	_saved_day = saved_day
	_present("main","HOPE LIGHT",tr("ЧЕТВЁРТЫЙ СТУК"))
	if Game.active_run or saved_day > 1:
		_button(tr("Продолжить — смена %d") % saved_day,continue_game.emit,"play")
	_button("Новая игра",_start_over,"new" if _buttons.get_child_count() else "play")
	if Game.tape_found:
		if not Game.read_episode().is_empty():
			_button("Продолжить «Пятый канал»",_open_archive.bind(true),"archive")
			_button("Смена 8 с начала",_restart_archive,"new")
		else:
			_button("Смена 8  /  Пятый канал",_open_archive.bind(false),"archive")
	_options()
	if not OS.has_feature("web"):
		_button("Выход",quit.emit,"exit")
	_focus()


func _open_archive(resume_episode: bool) -> void:
	Game.resume_archive = resume_episode
	archive.emit()


func _restart_archive() -> void:
	_present("confirm",tr("ПЯТЫЙ КАНАЛ"),tr("Заменить сохранение восьмой смены?"))
	_button("Назад",show_main.bind(_saved_day),"back")
	_button("Смена 8 с начала",_open_archive.bind(false),"new")
	_focus()


func _start_over() -> void:
	if not Game.active_run and _saved_day <= 1:
		new_game.emit()
		return
	_present("confirm",tr("НОВАЯ ИГРА?"),tr("Смена %d и взносы на операцию будут сброшены.") % _saved_day)
	_button("Назад",show_main.bind(_saved_day),"back")
	_button("Начать заново",new_game.emit,"new")
	_focus()


func show_pause(day := Game.day) -> void:
	_present("pause",tr("ПАУЗА"),tr("СМЕНА № %d") % day)
	_button("Продолжить",resume.emit,"play")
	_options()
	_button("В главное меню",main_menu.emit,"exit")
	_focus()


func _options() -> void:
	_button("Настройки",open_settings,"settings")
	_button("Управление",_toggle_controls,"keys")
	_button("Достижения",open_achievements,"award")


func _present(mode: String, title: String, subtitle: String) -> void:
	_mode = mode
	visible = true
	_page.hide()
	_box.show()
	_footer.show()
	_shade.color = Color(0,0,0,0 if mode=="main" else .62)
	_title.text = title
	_sub.text = subtitle
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()


func show_loading() -> void:
	_present("loading","HOPE LIGHT",tr("Спуск…"))
	_footer.hide()
	_fit()


func hide_all() -> void:
	_mode = ""
	visible = false
	_page.hide()


func _open(content: Control) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	_return_index = focus.get_index() if focus and focus.get_parent() == _buttons else 0
	_box.hide()
	_footer.hide()
	_shade.color = Color(0,0,0,.68)
	for node in _page.get_children():
		node.visible = node == content
	_page.show()


func open_settings() -> void:
	_settings_locale = TranslationServer.get_locale()
	_open(_settings)
	_settings.open(_mode == "main")


func is_settings_open() -> bool:
	return _settings.is_visible_in_tree()


func _close_settings() -> void:
	if _mode == "main" and _settings_locale != TranslationServer.get_locale():
		show_main(_saved_day)
		_focus(_return_index)
	else:
		_close_page()


func open_achievements() -> void:
	_open(_ach)
	_ach.open()


func is_achievements_open() -> bool:
	return _ach.is_visible_in_tree()


func _close_achievements() -> void:
	_close_page()


func _close_page() -> void:
	_page.hide()
	_box.show()
	_footer.show()
	_shade.color.a = 0 if _mode == "main" else .62
	_focus(_return_index)


func _toggle_controls() -> void:
	if _guide.is_visible_in_tree():
		_close_page()
		return
	_build_guide()
	_open(_guide)
	_guide_back.grab_focus()


func _open_keys() -> void:
	_guide.hide()
	_key_panel.open()


func _back_to_guide() -> void:
	_key_panel.hide()
	_build_guide()
	_guide.show()
	_edit_keys.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	if _page.visible:
		_close_page()
	elif _mode == "confirm":
		show_main(_saved_day)
	elif _mode == "pause":
		resume.emit()
	else:
		return
	get_viewport().set_input_as_handled()


func _focus(index := 0) -> void:
	_fit()
	var n := _buttons.get_child_count()
	if n == 0:
		return
	for i in n:
		var b := _buttons.get_child(i) as Button
		b.focus_neighbor_top = b.get_path_to(_buttons.get_child(posmod(i-1,n)))
		b.focus_neighbor_bottom = b.get_path_to(_buttons.get_child((i+1)%n))
	_buttons.get_child(clampi(index,0,n-1)).grab_focus()


func _button(text: String, action: Callable, symbol: String) -> void:
	var b := StationUI.RouteButton.new(symbol)
	b.text = text
	b.pressed.connect(action)
	_buttons.add_child(b)


func _build_guide() -> void:
	for child in _guide.get_children():
		_guide.remove_child(child)
		child.queue_free()
	_guide.add_theme_constant_override("separation",12)
	_guide.add_child(StationUI.label("УПРАВЛЕНИЕ",32,StationUI.WHITE))
	_guide.add_child(StationUI.rule())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",36)
	_guide.add_child(columns)
	_key_list(columns,"ДВИЖЕНИЕ",[
		[KeyLayout.movement(),"Идти"], ["Shift","Бежать"], ["C / Ctrl","Присесть"], ["Z / X","Выглянуть"],
		["Пробел","Прыжок или тормоз дрезины"], ["Пробел","В укрытии задержать дыхание"],
		["E","Действие, удержать при ремонте"], ["Tab","Путевой лист"], ["J","Дневник"]])
	_key_list(columns,"СНАРЯЖЕНИЕ",[
		["1 – 7","Предмет (также колесо мыши)"], ["ЛКМ","Использовать предмет"], ["Q","Осмотреть предмет"],
		["F","Включить фонарь"], ["R","Крутить динамо"], ["G","Бросить болт"],
		[tr("ПКМ / V"),"Слушать «Пеленг-08»"], ["T","Сменить частоту рации"], ["A / D","Сменить камеру на пульте"]])
	_guide.add_child(StationUI.rule())
	var foot := HBoxContainer.new()
	_guide.add_child(foot)
	var note := StationUI.label(KeyLayout.hint(tr("Пульт   /   F — свет     R — вызов поезда     E — выйти")),16,StationUI.SILVER)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	_edit_keys = StationUI.button("Изменить клавиши",_open_keys)
	foot.add_child(_edit_keys)
	_guide_back = StationUI.button("Назад",_close_page,true)
	_guide_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	foot.add_child(_guide_back)


func _key_list(parent: Control, heading: String, rows: Array) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 368
	col.add_theme_constant_override("separation",7)
	parent.add_child(col)
	col.add_child(StationUI.label(heading,16,StationUI.GOLD,HudWidgets.mono()))
	for pair in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",16)
		col.add_child(line)
		var binding := str(pair[0]) if pair[1]=="Идти" else KeyLayout.hint(tr(str(pair[0])))
		var key := StationUI.key(binding,110)
		if binding.length() > 9:
			key.add_theme_font_size_override("font_size",12)
		line.add_child(key)
		line.add_child(StationUI.label(str(pair[1]),18,StationUI.WHITE))
