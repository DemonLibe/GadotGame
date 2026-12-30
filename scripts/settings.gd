extends Node
## Настройки игрока (автозагрузка Settings): мышь, звук, изображение.
## Хранятся отдельно от прогресса, в user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"language": "ru",
	"keys": {},
	"shake": 1.0,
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
	"subtitle_scale": 1.0,
	"subtitle_solid": false,
	"ui_scale": 1.0,      # масштаб интерфейса поверх подстройки под разрешение
}
const BUSES := ["Voice", "Ambience", "Music"]

## Не записывать на диск (смоук-тест).
var persist := true
var _room := AudioEffectReverb.new()
var _acoustic_timer := 0.0
var _values := DEFAULTS.duplicate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Короткие пики голоса и одновременные удары могут перегрузить общий выход.
	# Равные порог и потолок сохраняют исходную громкость тихих звуков.
	var limiter := AudioEffectLimiter.new()
	limiter.threshold_db = -1.0
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	# У закрытых дверей верхние частоты гасятся до попадания звука в общую реверберацию.
	for label in ["Room", "BehindWall"]:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, label)
		if label == "Room":
			AudioServer.set_bus_volume_db(i, -2.5)
			_room.wet = 0.15
			_room.dry = 0.96
			_room.damping = 0.48
			AudioServer.add_bus_effect(i, _room)
		else:
			var filter := AudioEffectLowPassFilter.new()
			filter.cutoff_hz = 1080
			AudioServer.add_bus_effect(i, filter)
			AudioServer.set_bus_volume_db(i, -7)
			AudioServer.set_bus_send(i, "Room")
	_load()
	_apply(true)


func spatial_bus(source: AudioStreamPlayer3D) -> StringName:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not source.is_inside_tree():
		return &"Room"
	var origin := camera.global_position
	var ray := source.global_position - origin
	if ray.length_squared() < 3.24 or ray.length_squared() > 1600.0:
		return &"Room"
	var query := PhysicsRayQueryParameters3D.create(origin, source.global_position - ray.normalized() * 0.22, 1 | Geo.WALL_LAYER)
	var hit := source.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider.is_ancestor_of(source):
		return &"Room"
	return &"BehindWall"


func _physics_process(delta: float) -> void:
	_acoustic_timer -= delta
	if _acoustic_timer > 0 or get_tree().paused:
		return
	_acoustic_timer = 0.22
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var compact := camera.global_position.y > 8.0
	var scene := get_tree().current_scene
	var shaft := false
	var tunnel := false
	if scene and scene.scene_file_path.ends_with("archive.tscn"):
		compact = scene.place in [1, 3, 5, 6, 7, 8]
		tunnel = scene.place == scene.Place.FOOTWAY
	if scene and scene.scene_file_path.ends_with("main.tscn"):
		var y := camera.global_position.y
		shaft = y > Level.FLOOR_Y+4.0 and y < Level.ROOM_Y
		tunnel = y < Level.FLOOR_Y+4.0 and camera.global_position.z < Level.TUN_Z0
		compact = y >= Level.ROOM_Y
	var acoustics := Vector3(.29,.075,12) if compact else Vector3(.83,.22,66)
	if shaft:
		acoustics = Vector3(.92,.32,109)
	elif tunnel:
		acoustics = Vector3(.69,.19,38)
	_room.room_size = lerpf(_room.room_size,acoustics.x,.55)
	_room.wet = lerpf(_room.wet,acoustics.y,.55)
	_room.predelay_msec = lerpf(_room.predelay_msec,acoustics.z,.55)
	for source in get_tree().get_nodes_in_group("echo_source"):
		if source.playing and source.global_position.distance_squared_to(camera.global_position) < 1600:
			var destination := spatial_bus(source)
			if source.bus != destination:
				source.bus = destination


func get_value(key: String) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	if key == "keys" and (not value is Dictionary or not KeyLayout.valid(value)):
		return
	if key == "shake":
		value = clampf(float(value),0.0,1.0)
	if key == "ui_scale":
		value = clampf(float(value),.8,1.25)
	if key == "subtitle_scale":
		value = clampf(float(value),.9,1.4)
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
		mat.set_shader_parameter("pixel_size", 1.0 if int(get_value("quality")) >= 2 else 2.0)
		mat.set_shader_parameter("brightness", float(get_value("brightness")))
		mat.set_shader_parameter("grain", 0.035 if get_value("grain") else 0.0)
	update.call()
	changed.connect(update)
	owner_node.tree_exiting.connect(func(): changed.disconnect(update))


func _apply(window: bool) -> void:
	KeyLayout.apply(_values["keys"])
	var language: String = _values["language"]
	if TranslationServer.get_locale() != language:
		TranslationServer.set_locale(language)
	_set_volume("Master", float(_values["master"]))
	_set_volume("Voice", float(_values["voice"]))
	_set_volume("Ambience", float(_values["ambience"]) * db_to_linear(-2.0))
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


func _valid_settings(cfg: ConfigFile) -> bool:
	var recognized := false
	for key in DEFAULTS:
		if not cfg.has_section_key("settings",key):
			continue
		var value = cfg.get_value("settings",key,false)
		if typeof(value) != typeof(DEFAULTS[key]) and not (value is int and DEFAULTS[key] is float):
			return false
		if value is float and not is_finite(value):
			return false
		recognized = true
	return recognized and KeyLayout.valid(cfg.get_value("settings","keys",{}))


func _load() -> void:
	var cf := SaveStore.read_config(PATH, _valid_settings)
	if not cf:
		return
	for k in DEFAULTS:
		var v: Variant = cf.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (v is int and DEFAULTS[k] is float):
			_values[k] = type_convert(v, typeof(DEFAULTS[k]))
	_values["ui_scale"] = clampf(float(_values["ui_scale"]),.8,1.25)
	_values["subtitle_scale"] = clampf(float(_values["subtitle_scale"]),.9,1.4)
	_values["shake"] = clampf(float(_values["shake"]),0.0,1.0)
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
	SaveStore.write_config(PATH,cf)
