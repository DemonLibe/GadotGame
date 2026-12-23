extends Node
## Настройки игрока (автозагрузка Settings): мышь, звук, изображение.
## Хранятся отдельно от прогресса, в user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"language": "ru",
	"quality": 2,
	"mouse_sens": 1.0,    # множитель чувствительности мыши
	"invert_y": false,
	"fov": 72.0,
	"master": 0.8,        # громкость 0..1
	"voice": 1.0,         # голос диспетчера и рация
	"ambience": 1.0,      # гул подземелья
	"music": 0.7,         # музыка игры и меню
	"brightness": 1.0,
	"grain": true,        # плёночное зерно
	"interference": false,
	"pin_tasks": false,
	"immersive": false,   # «Погружение»: без путевого листа, табличек и подсказок на экране — всё в дневнике
	"fullscreen": false,
	"ui_scale": 1.0,      # масштаб интерфейса поверх подстройки под разрешение
}
const BUSES := ["Voice", "Ambience", "Music"]

## Не записывать на диск (смоук-тест).
var persist := true
var _values := DEFAULTS.duplicate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	_load()
	_apply(true)


func get_value(key: String) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	if key == "quality":
		value = clampi(int(value),0,3)
	if key == "language" and value not in ["ru", "en"]:
		return
	if _values.get(key) == value:
		return
	_values[key] = value
	_apply(key == "fullscreen")
	_save()
	changed.emit()


func reset() -> void:
	var was_full: bool = _values["fullscreen"]
	var language: String = _values["language"]
	_values = DEFAULTS.duplicate()
	_values["language"] = language
	_apply(was_full)
	_save()
	changed.emit()


## Подключает постобработку к настройкам яркости и зерна; отключается сама, когда узел уходит из дерева.
func bind_postfx(owner_node: Node, mat: ShaderMaterial) -> void:
	var update := func():
		mat.set_shader_parameter("brightness", float(get_value("brightness")))
		mat.set_shader_parameter("grain", 0.035 if get_value("grain") else 0.0)
	update.call()
	changed.connect(update)
	owner_node.tree_exiting.connect(func(): changed.disconnect(update))


func _apply(window: bool) -> void:
	var language: String = _values["language"]
	if TranslationServer.get_locale() != language:
		TranslationServer.set_locale(language)
	_set_volume("Master", float(_values["master"]))
	_set_volume("Voice", float(_values["voice"]))
	_set_volume("Ambience", float(_values["ambience"]))
	_set_volume("Music", float(_values["music"]))
	# Интерфейс растягивается вместе с окном (display/window/stretch), а это — добавочный множитель.
	var quality := int(_values["quality"])
	get_tree().root.scaling_3d_scale = [0.68,0.84,1.0,1.0][quality]
	get_tree().root.msaa_3d = Viewport.MSAA_2X if quality == 3 else Viewport.MSAA_DISABLED
	for particle in get_tree().get_nodes_in_group("air_effect"):
		AirEffects.quality(particle)
	for source in get_tree().get_nodes_in_group("detail_shadow"):
		source.shadow_enabled = quality >= 2
	get_tree().root.content_scale_factor = float(_values["ui_scale"])
	if window and DisplayServer.get_name() != "headless":
		var full: bool = _values["fullscreen"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


func _set_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_mute(i, linear < 0.01)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.01)))


func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in DEFAULTS:
		var v: Variant = cf.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (v is int and DEFAULTS[k] is float):
			_values[k] = type_convert(v, typeof(DEFAULTS[k]))
	_values["quality"] = clampi(int(_values["quality"]),0,3)
	if _values["language"] not in ["ru", "en"]:
		_values["language"] = DEFAULTS["language"]
	# В браузере полноэкранный режим включается только по нажатию, при запуске — всегда окно.
	if OS.has_feature("web"):
		_values["fullscreen"] = false


func _save() -> void:
	if not persist:
		return
	var cf := ConfigFile.new()
	for k in _values:
		cf.set_value("settings", k, _values[k])
	cf.save(PATH)
