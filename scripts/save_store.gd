extends CanvasLayer
## Единое хранилище профиля. Работает до загрузки меню и во время паузы.
## В .bak лежит последний подтверждённый снимок, включая осознанный сброс игры.
signal status(path: String, result: String)

const MARK := "; Hope Light 1 "
const MAX_BYTES := 4194304
var _notices: Array[Array] = []
var _active: Array = []
var _remaining := 0.0
var _label: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func _decode(path: String, valid: Callable) -> ConfigFile:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() == 0 or file.get_length() > MAX_BYTES:
		return null
	var text := file.get_as_text()
	file.close()
	# Старые .cfg без контрольной строки читаются по схеме раздела.
	if text.begins_with(MARK):
		var split := text.find("\n")
		if split < 0:
			return null
		var body := text.substr(split + 1)
		if text.left(split) != MARK + str(body.hash()):
			return null
		text = body
	var cfg := ConfigFile.new()
	if cfg.parse(text) != OK or not valid.call(cfg):
		return null
	return cfg


func read_config(path: String, valid: Callable) -> ConfigFile:
	var current := _decode(path, valid)
	if current:
		return current
	var backup := _decode(path + ".bak", valid)
	if backup:
		var restored := _replace(path, _encode(backup))
		_notify(path, "restored" if restored else "readonly")
		return backup
	if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
		_notify(path, "damaged")
	return null


func _encode(cfg: ConfigFile) -> String:
	var body := cfg.encode_to_text()
	return MARK + str(body.hash()) + "\n" + body


## Сначала закрываем и проверяем временный файл. При любой ошибке исходник остаётся.
func _replace(path: String, text: String) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(text)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if ok and FileAccess.get_file_as_string(temp) == text:
		if DirAccess.rename_absolute(temp, path) == OK:
			return true
	DirAccess.remove_absolute(temp)
	return false


func write_config(path: String, cfg: ConfigFile, checkpoint := false) -> bool:
	var text := _encode(cfg)
	if text.to_utf8_buffer().size() > MAX_BYTES or not _replace(path, text):
		_notify(path, "failed")
		return false
	if not _replace(path + ".bak", text):
		_notify(path, "backup")
	elif checkpoint:
		_notify(path, "saved")
	return true


func _notify(path: String, result: String) -> void:
	status.emit(path,result)
	var item := [path.get_file(), result]
	if result == "saved" and (not _active.is_empty() or not _notices.is_empty()):
		return
	if _active == item or _notices.has(item):
		return
	if result != "saved":
		# Ошибке записи не приходится ждать окончания сообщения об успехе.
		if not _active.is_empty() and _active.back() == "saved":
			_remaining = 0
		_notices = _notices.filter(func(n): return n[1] != "saved")
	_notices.append(item)
	set_process(true)


func _topic(filename: String) -> String:
	match filename:
		"hope_light.cfg": return tr("Смена")
		"archive_room.cfg": return tr("Пятый канал")
		"channel_05.cfg": return tr("Доступ к архиву")
		"meta.cfg": return tr("Деньги и снаряжение")
		"achievements.cfg": return tr("Достижения")
		_: return tr("Настройки")


func _description(result: String) -> String:
	match result:
		"restored": return tr("Данные восстановлены из копии.")
		"readonly": return tr("Копия загружена. Не удалось восстановить основной файл.")
		"damaged": return tr("Не удалось прочитать данные и резервную копию.")
		"backup": return tr("Данные записаны. Не удалось обновить резервную копию.")
		_: return tr("Запись не удалась. Проверь свободное место и права доступа.")


func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining > 0:
		return
	if _notices.is_empty():
		_active.clear()
		_label.hide()
		set_process(false)
		return
	if not _label:
		_label = StationUI.label("",18,StationUI.WHITE)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_label)
	_active = _notices.pop_front()
	var saved: bool = _active[1] == "saved"
	_remaining = 1.6 if saved else 6.0
	_label.text = tr("Сохранено") if saved else "%s · %s" % [_topic(_active[0]), _description(_active[1])]
	_label.add_theme_color_override("font_color", StationUI.SILVER if saved else StationUI.GOLD)
	_label.add_theme_stylebox_override("normal", StationUI.panel(StationUI.PLATE,7))
	_label.reset_size()
	var y := 54 if saved else 96
	_label.offset_top = y
	_label.offset_bottom = y + _label.get_combined_minimum_size().y
	var half := _label.get_combined_minimum_size().x * .5
	_label.offset_left = -half
	_label.offset_right = half
	_label.show()
