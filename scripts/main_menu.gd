extends Node3D
## Отдельная сцена главного меню: кусок тоннеля с мигающими лампами за меню.
## Игра (main.tscn) загружается только после выбора смены.

const GAME_SCENE := "res://scenes/main.tscn"
const LENGTH := 40.0
const TUBE_R := 2.1
const TUBE_CY := 1.2

var menu: Menu
var _theme := AudioStreamPlayer.new()
var _camera: Camera3D
var _lamps: Array[Dictionary] = []
var _figure: Node3D
var _figure_t := 0.0
var _t := 0.0


func _ready() -> void:
	randomize()
	get_tree().paused = false
	_build_backdrop()
	if not Main.debug_flag("nofx"):
		Main.add_postfx(self)

	# В меню только «Четвёртый стук». Микшер погони нужен лишь в игре.
	_theme.stream = preload("res://sounds/shift/night0.ogg")
	_theme.bus = "Music"
	_theme.volume_db = -26.0
	add_child(_theme)
	_theme.play()
	create_tween().tween_property(_theme, "volume_db", -3.0, .65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	menu = Menu.new()
	add_child(menu)
	menu.new_game.connect(_on_new_game)
	menu.continue_game.connect(func(): _start(Game.load_day()))
	menu.quit.connect(_leave)
	menu.archive.connect(func():
		menu.show_loading()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().change_scene_to_file("res://scenes/archive.tscn"))
	Settings.changed.connect(_apply_settings)
	_apply_settings()

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_main(Game.load_day())
	if OS.get_cmdline_user_args().has("--smoke"):
		_smoke_test()


var _leaving := false


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	menu.hide_all()
	if Game.tape_found or randf() < 0.28:
		Game.play_ui(Sfx.door_tap(),-3.0)
		await get_tree().create_timer(0.37).timeout
		Game.play_ui(Sfx.door_tap(true),-3.0)
		await get_tree().create_timer(0.45).timeout
	# Удаляем сцену с музыкой и фоном до остановки аудиосервера.
	RenderingServer.set_default_clear_color(Color.BLACK)
	Main._quit_after_audio(get_tree(), 0)
	queue_free()


func _exit_tree() -> void:
	_theme.stop()


func _on_new_game() -> void:
	Game.reset_story()
	Meta.new_run()
	Game.save_day(1)
	menu.show_loading()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().change_scene_to_file("res://scenes/before.tscn")


func _start(d: int) -> void:
	Game.pending_day = d
	menu.show_loading()
	# Захват мыши — сразу по нажатию: браузер разрешает его только в ответ на действие игрока.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Два кадра, чтобы надпись «Спуск…» успела показаться, пока строится уровень.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(GAME_SCENE)


func _apply_settings() -> void:
	_camera.fov = float(Settings.get_value("fov"))


func _process(delta: float) -> void:
	_t += delta
	# Камера чуть покачивается, будто кто-то стоит и дышит.
	_camera.position = Vector3(-.26 + sin(_t * .31) * .035, 1.28 + sin(_t * .53) * .016, 1.5)
	_camera.rotation = Vector3(-.036 + sin(_t * .23) * .007, .235 + sin(_t * .17) * .009, 0)
	for l in _lamps:
		_update_lamp(l, delta)
	# Иногда на краю света второй лампы кто-то стоит — на долю секунды.
	_figure_t -= delta
	if _figure_t <= 0.0:
		_figure.visible = not _figure.visible
		_figure_t = randf_range(0.15, 0.4) if _figure.visible else randf_range(12.0, 25.0)


func _update_lamp(l: Dictionary, delta: float) -> void:
	var light: OmniLight3D = l["light"]
	var mat: StandardMaterial3D = l["mat"]
	if not l["flicker"]:
		return
	l["t"] = float(l["t"]) - delta
	if float(l["t"]) <= 0.0:
		l["on"] = not l["on"] if randf() < 0.7 else true
		l["t"] = randf_range(0.03, 0.15) if randf() < 0.8 else randf_range(0.8, 3.0)
	var on: bool = l["on"]
	light.light_energy = float(l["energy"]) if on else 0.05
	mat.emission_energy_multiplier = 3.0 if on else 0.1


# --- Декорация ---------------------------------------------------------------

func _build_backdrop() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.28, 0.35)
	env.ambient_light_energy = 0.13
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not Main.debug_flag("noglow")
	env.fog_enabled = true
	env.fog_light_color = Color("142023")
	env.fog_density = 0.048
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_camera = Camera3D.new()
	add_child(_camera)
	_camera.current = true

	var tube := MeshInstance3D.new()
	tube.mesh = Geo.tube_mesh(TUBE_R, 0.0, -LENGTH, 32, -0.6, TUBE_R * TAU / 8.0, 1.0)
	tube.material_override = ProcTex.tubbing()
	tube.position = Vector3(0, TUBE_CY, 0)
	add_child(tube)
	var chord := 2.0 * sqrt(TUBE_R * TUBE_R - TUBE_CY * TUBE_CY)
	var floor_mat := ProcTex.concrete(Color(0.3, 0.29, 0.27), 0.5)
	Geo.box(self, Vector3(0, -0.15, -LENGTH / 2), Vector3(chord, 0.3, LENGTH), floor_mat, false)

	# Рельсы на шпалах.
	var metal := ProcTex.flat(Color(0.35, 0.36, 0.38), 0.45, 0.8)
	var wood := ProcTex.flat(Color(0.16, 0.12, 0.09), 0.95)
	for x in [-0.76, 0.76]:
		Geo.box(self, Vector3(x, 0.09, -LENGTH / 2), Vector3(0.07, 0.12, LENGTH), metal, false)
	var z := 0.4
	while z < LENGTH:
		Geo.box(self, Vector3(0, 0.02, -z), Vector3(2.0, 0.06, 0.22), wood, false)
		z += 0.8

	# Кабели справа и водопровод слева.
	var along := Basis(Vector3.RIGHT, PI / 2)
	var cable := ProcTex.flat(Color(0.05, 0.05, 0.05), 0.6)
	for k in 4:
		var cy := 1.75 + k * 0.17
		Geo.cylinder(self, Vector3(_tube_half(cy) - 0.12, cy, -LENGTH / 2), 0.028, LENGTH, cable, along)
	Geo.cylinder(self, Vector3(-(_tube_half(2.2) - 0.16), 2.2, -LENGTH / 2), 0.09, LENGTH,
		ProcTex.flat(Color(0.35, 0.2, 0.12), 0.85, 0.4), along)

	_signal_post()
	_add_lamp(Vector3(-1.5, 2.3, -5.0), 2.8, false)
	_add_lamp(Vector3(.18, 3.08, -9.0), 3.6, false,Color("8acecf"))
	_add_lamp(Vector3(-1.42, 2.36, -19.0), 3.1, false,Color("8ad1d2"))
	_add_lamp(Vector3(1.5, 2.3, -15.0), 0.9, true)
	_add_lamp(Vector3(-1.5, 2.3, -27.0), 0.7, false)

	# Силуэт у второй лампы.
	_figure = Node3D.new()
	_figure.position = Vector3(0.4, 0, -17.5)
	add_child(_figure)
	var black := ProcTex.flat(Color(0.01, 0.01, 0.01), 1.0)
	Geo.capsule(_figure, Vector3(0, 0.95, 0), 0.24, 1.6, black)
	Geo.sphere(_figure, Vector3(0, 1.88, 0), 0.15, black)
	_figure.visible = false
	_figure_t = randf_range(6.0, 12.0)


func _add_lamp(pos: Vector3, energy: float, flicker: bool, color := Color("ffb365")) -> void:
	var inward := Vector3(-signf(pos.x), 0, 0)
	var basis := Basis(Vector3.UP, atan2(inward.x, inward.z))
	Geo.box(self, pos - inward * 0.05, Vector3(0.25, 0.3, 0.06), ProcTex.flat(Color(0.35, 0.36, 0.38), 0.45, 0.8), false, basis)
	_halo(pos + inward*.18, color, 2.3, .36)
	var mat := ProcTex.emissive(color, 3.0)
	Geo.sphere(self, pos + inward * 0.04, 0.07, mat)
	var light := OmniLight3D.new()
	light.position = pos + inward * 0.3 - Vector3(0, 0.2, 0)
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 9.0
	light.omni_attenuation = 1.5
	add_child(light)
	_lamps.append({"light": light, "mat": mat, "energy": energy, "flicker": flicker, "on": true, "t": 1.0})


## Половина ширины трубы на высоте y над полом.
static func _tube_half(y: float) -> float:
	var dy := y - TUBE_CY
	return sqrt(maxf(TUBE_R * TUBE_R - dy * dy, 0.0))


## Маневровый светофор у входа в тоннель. Свет на рельсах остаётся и в режиме Compatibility.
func _signal_post() -> void:
	var post := Node3D.new()
	add_child(post)
	post.position = Vector3(1.35,0,-1.85)
	post.rotation.y = -.36
	var iron := ProcTex.paint(Color("344444"),"signal")
	var dark := ProcTex.flat(Color("161a1c"),.58,.4)
	var brass := ProcTex.flat(Color("ac7e42"),.61,.3)
	var red := ProcTex.emissive(Color("ff0e05"),1.8)
	var axis := Basis(Vector3.RIGHT,PI/2)
	Geo.cylinder(post,Vector3(0,.69,0),.089,1.38,iron)
	for i in 5:
		Geo.cylinder(post,Vector3(0,.26+i*.18,0),.093,.08,brass)
	Geo.box(post,Vector3(0,1.66,0),Vector3(.58,1.04,.24),iron,false)
	Geo.box(post,Vector3(0,1.66,.125),Vector3(.53,.98,.035),dark,false)
	for y in [1.45,1.89]:
		var at := Vector3(0,y,.145)
		Geo.cylinder(post,at,.205,.07,iron,axis)
		Geo.cylinder(post,at+Vector3.BACK*.045,.178,.06,dark,axis)
		Geo.cylinder(post,at+Vector3.BACK*.079,.147,.024,red if y>1.6 else ProcTex.flat(Color("203132"),.16),axis)
		Geo.box(post,at+Vector3(0,.20,.095),Vector3(.43,.025,.24),iron,false)
		for x in [-.225,.225]:
			Geo.sphere(post,at+Vector3(x,-.18,.012),.016,brass)
	Geo.box(post,Vector3(0,.94,.12),Vector3(.48,.27,.035),iron,false)
	var marker := Geo.label(post,Vector3(0,.94,.142),"08",0,72,Color("f7e3b1"),false,.0028)
	marker.font = HudWidgets.oswald(600)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0,1.89,.44)
	bulb.light_color = Color("ff2c13")
	bulb.light_energy = 2.45
	bulb.omni_range = 3.6
	post.add_child(bulb)
	_halo(post.position+post.basis*Vector3(0,1.89,.27),Color("ff250d"),1.9,.45)


func _halo(at: Vector3, color: Color, width: float, strength: float) -> void:
	var glow := Sprite3D.new()
	glow.texture = ProcTex.soft_dot()
	glow.pixel_size = width / glow.texture.get_width()
	glow.position = at
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.modulate = Color(color,strength)
	var fade := StandardMaterial3D.new()
	fade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fade.vertex_color_use_as_albedo = true
	fade.albedo_texture = glow.texture
	fade.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.material_override = fade
	add_child(glow)


# --- Проверка без экрана -----------------------------------------------------

func _smoke_test() -> void:
	Settings.persist = false
	menu.open_settings()
	await get_tree().process_frame
	if not _theme.playing or _theme.bus != &"Music" or not _theme.stream.loop:
		print("SMOKE FAIL: музыка главного меню")
		get_tree().quit(1)
		return
	print("SMOKE menu: музыка OK")
	var fov := float(Settings.get_value("fov"))
	Settings.set_value("fov", fov + 5.0)
	var ok := is_equal_approx(_camera.fov, fov + 5.0)
	Settings.reset()
	await get_tree().process_frame
	ok = ok and is_equal_approx(_camera.fov, float(Settings.DEFAULTS["fov"]))
	print("SMOKE menu: настройки ", "OK" if ok else "FAIL")
	if not ok:
		get_tree().quit(1)
		return
	# Экран достижений открывается и закрывается.
	menu.hide_all()
	menu.show_main(1)
	menu.open_achievements()
	await get_tree().process_frame
	await get_tree().process_frame
	ok = menu.is_achievements_open()
	menu._close_achievements()
	ok = ok and not menu.is_achievements_open()
	print("SMOKE menu: достижения ", "OK" if ok else "FAIL")
	if not ok:
		get_tree().quit(1)
		return
	menu.hide_all()
	_start(1)
