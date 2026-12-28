class_name KeyPanel
extends VBoxContainer

signal closed
const LABELS := {
	"move_forward":"Вперёд", "move_back":"Двигаться назад", "move_left":"Влево", "move_right":"Вправо",
	"run":"Бежать", "crouch":"Присесть", "jump":"Прыжок / дыхание", "lean_left":"Выглянуть влево", "lean_right":"Выглянуть вправо",
	"interact":"Действие", "inspect":"Осмотреть предмет", "flashlight":"Фонарь", "crank":"Динамо / вызов поезда",
	"throw":"Бросить болт", "listen":"Пеленг-08", "tune":"Частота рации", "tasks":"Путевой лист", "diary":"Дневник"
}
var _buttons := {}
var _status: Label
var _listening := ""


func _ready() -> void:
	add_theme_constant_override("separation",9)
	add_child(StationUI.label("НАЗНАЧЕНИЕ КЛАВИШ",27,StationUI.WHITE))
	add_child(StationUI.rule())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",36)
	add_child(columns)
	var col: VBoxContainer
	for key in LABELS:
		if _buttons.size() % 9 == 0:
			col = VBoxContainer.new()
			col.add_theme_constant_override("separation",4)
			col.custom_minimum_size.x = 346
			columns.add_child(col)
		var row := HBoxContainer.new()
		col.add_child(row)
		var label := StationUI.label(LABELS[key],18,StationUI.WHITE)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var b := StationUI.button("",_capture.bind(key))
		b.custom_minimum_size = Vector2(102,31)
		b.add_theme_font_size_override("font_size",16)
		_buttons[key] = b
		row.add_child(b)
	_status = StationUI.label("",17,StationUI.GOLD)
	add_child(_status)
	add_child(StationUI.rule())
	var footer := HBoxContainer.new()
	add_child(footer)
	footer.add_child(StationUI.button("Сбросить клавиши",_reset))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	footer.add_child(StationUI.button("Назад",_back,true))


func open() -> void:
	show()
	_refresh()
	_buttons.move_forward.grab_focus()


func _refresh() -> void:
	_listening = ""
	for action in _buttons:
		_buttons[action].text = KeyLayout.cap(action)
	_status.text = tr("Выбери действие, затем нажми новую клавишу.")


func _capture(action: String) -> void:
	_refresh()
	_listening = action
	_buttons[action].text = "…"
	_status.text = tr("Нажми A–Z, Shift, Tab или пробел. Esc — отмена.")


func _reset() -> void:
	Settings.set_value("keys",{})
	_refresh()
	_status.text = tr("Исходные клавиши восстановлены.")


func _back() -> void:
	_refresh()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _listening.is_empty() or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode else event.keycode
	if code == KEY_ESCAPE:
		_refresh()
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or not KeyLayout.allowed(code):
		_status.text = tr("Доступны A–Z, Shift, Tab и пробел. Esc — отмена.")
		return
	var other = KeyLayout.current.find_key(code)
	if other != null and other != _listening:
		_status.text = tr("Клавиша занята — %s. Выбери другую или нажми Esc.") % tr(LABELS[other])
		return
	var keys: Dictionary = Settings.get_value("keys").duplicate()
	if code == KeyLayout.DEFAULTS[_listening]:
		keys.erase(_listening)
	else:
		keys[_listening] = code
	Settings.set_value("keys",keys)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
