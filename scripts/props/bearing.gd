class_name Bearing
extends Node3D
## Пеленг-08. Стрелка показывает ближайший поворот, счётчик — расстояние по прямой.
const RANGE := 23.0
const DRAIN := 0.65
var main: Main
var threat := false
var caption := ""
var local_action := false
var _static := 0.0
var distance := 0.0
var waypoint := Vector3.ZERO
var needle: Node3D
var _angle := 0.0
var _lift := 0.0
var _elapsed := 0.0
var _scan := 0.0
var _ping := 0.0
var _readout: Label3D
var _green: MeshInstance3D
var _red: MeshInstance3D
var _tone := AudioStreamPlayer.new()
var _off := ProcTex.flat(Color("271f16"))
var _on := ProcTex.emissive(Color("1ae89f"), 1.35)
var _alarm := ProcTex.emissive(Color("ff4a24"), 3.0)


func _ready() -> void:
	ExtModels.fixture(self, "bearing_case")
	needle = ExtModels.fixture(self, "bearing_needle", Vector3(0, 0.022, 0.064))
	_green = Geo.sphere(self, Vector3(-0.068, -0.083, 0.054), 0.007, _on)
	_red = Geo.sphere(self, Vector3(0.068, -0.083, 0.054), 0.007, _off)
	var title := Geo.label(self, Vector3(0, 0.052, 0.0598), tr("ПЕЛЕНГ  08"), 0, 45, Color("232721"), false, 0.00029)
	title.font = HudWidgets.oswald(600)
	_readout = Geo.label(self, Vector3(0, -0.088, 0.054), "", 0, 52, Color("ffe6ac"), false, 0.00048)
	_readout.font = HudWidgets.mono()
	for part in get_children():
		part.layers = Player.HAND_LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tone)
	hide()


func update(p: Player, delta: float) -> void:
	var held := Input.is_action_pressed("listen")
	var allowed: bool = not (p.input_locked or p.hiding or p.climbing or p.riding != null or p.cranking or p.pushing_cart() or main.busy)
	var active := held and allowed and p.battery > 0.0 and not Input.is_action_pressed("interact") and not Input.is_action_pressed("burn")
	if held and allowed and p.battery <= 0.0:
		Game.say_once("no_bearing", tr("Пеленг разряжен. Подзаряди фонарь ручкой R."), Game.SYSTEM)
	if active != p.listening:
		p.listening = active
		_scan = 0
		_ping = 0.18
		if active:
			_tone.stream = ShiftScore.effect("switch")
			_tone.volume_db = -13
			_tone.play()
		else:
			_tone.stop()
	_lift = move_toward(_lift, 1.0 if active else 0.0, delta * 4.8)
	if not allowed:
		_lift = 0
	visible = _lift > 0.0
	if not visible:
		return
	_elapsed += delta
	var t := smoothstep(0.0, 1.0, _lift)
	position = Vector3(-0.206, -0.111 - (1 - t) * 0.4 + sin(_elapsed * 2.7) * 0.003, -0.493)
	rotation = Vector3(-0.26, 0.31, (1 - t) * 0.35 - 0.065)
	p.hands.left.show()
	p.hands.left.position = position + Vector3(-0.014, -0.139, -0.007)
	p.hands.left.rotation = Vector3(0.0, 0.1, -0.26)
	if not active:
		return
	p.battery = maxf(0, p.battery - delta * DRAIN)
	_scan -= delta
	if _scan <= 0:
		_scan = 0.16
		sample(p)
	var dir := p.global_basis.inverse() * (waypoint - p.global_position)
	var bearing := atan2(-dir.x, -dir.z) if Vector2(dir.x, dir.z).length() > 0.18 else 0.0
	# Вблизи и на спокойном пульсе направление всегда точное.
	var drift := sin(_elapsed * 2.7) * 0.34 + sin(_elapsed * 7.1) * 0.16
	_angle = lerp_angle(_angle, bearing + drift * _static, 1.0 - exp(-delta * 12.0))
	needle.rotation.z = _angle + sin(_elapsed * 43.0) * (0.058 if threat else 0.009)
	if local_action:
		return
	_ping -= delta
	if _ping <= 0:
		_ping = clampf(distance / 25.0, 0.32, 0.92) if threat else clampf(distance / 28.0, 0.72, 1.85)
		_tone.stream = ShiftScore.effect("warning" if threat else "north")
		_tone.volume_db = -11.0 if threat else -19.0
		_tone.pitch_scale = 1.0 if threat else 1.0 + maxf(0, cos(bearing)) * 0.24
		_tone.play()


func sample(p: Player) -> void:
	var pos := p.global_position
	var nearest := RANGE
	var enemy: Node3D
	var candidates := get_tree().get_nodes_in_group("creatures") + get_tree().get_nodes_in_group("biters")
	for n in candidates:
		var mob := n as Node3D
		if not mob or not mob.is_visible_in_tree() or mob.is_queued_for_deletion() or mob.get("_dead"):
			continue
		var d := pos.distance_to(mob.global_position)
		if d < nearest and main.level.same_floor(pos, mob.global_position):
			nearest = d
			enemy = mob
	local_action = false
	threat = enemy != null
	var goal: Vector3
	if threat:
		caption = tr("Движение рядом")
		goal = enemy.global_position
	else:
		goal = _objective(p)
	var flat := Vector3(goal.x, pos.y, goal.z)
	distance = pos.distance_to(flat)
	waypoint = flat
	if not threat and distance > 2.0 and pos.y < Level.FLOOR_Y + 5.0:
		waypoint = main.level.next_waypoint(pos, flat)
	_green.material_override = _off if threat else _on
	_red.material_override = _alarm if threat else _off
	_readout.modulate = Color("ff7752") if threat else Color("8affe0")
	_static = 0.0
	if Settings.get_value("interference") and distance > 5.0:
		_static = smoothstep(0.35, 0.88, Game.fear / Achievements.fear_max())
	_readout.text = "— — —" if local_action else ("%04d" % mini(9999, roundi(distance))) + tr(" м")
	if _static > 0.4:
		_readout.text = "≈ " + str(roundi(distance / 5.0) * 5) + tr(" м")


func _objective(p: Player) -> Vector3:
	var pos := p.global_position
	var up := pos.y > Level.FLOOR_Y + 5.0
	var ladder := Vector3(main.ladder.climb_x, pos.y, main.ladder.climb_z)
	if Game.has_open_task("radio") and up:
		caption = tr("Рация")
		return main.radio.global_position
	if Game.day == 6 and up:
		if Game.has_open_task("phone"):
			caption = tr("Телефон")
			return main.phone.global_position
		if Game.has_open_task("threshold"):
			caption = tr("Дверь")
			return main.signal_story.door.global_position
		caption = tr("Журнал")
		return main.journal.global_position
	# В старой линии рация не берёт. Сначала выведи игрока через пролом.
	if Game.all_done() and Game.has_open_task("return") and not main.level.lower.contains(pos):
		local_action = true
		if Game.day == 2:
			if up:
				local_action = false
				caption = tr("Журнал или рация")
				return main.journal.global_position
			caption = tr("Рация или журнал наверху")
		else:
			caption = tr("4 + ЛКМ — доложить по рации")
		return pos
	if up or main.collapsing:
		caption = tr("Лестница")
		return ladder
	var task := Game.first_open_task()
	# Во второй смене подбираем работу по пути к ДД-3 и следам.
	# У вагонетки и кабеля первый шаг надо сделать ещё на станции.
	var on_route := Game.day == 2 and task in ["sensor", "inspect:end"] and Game.has_open_task(Game.extra_task)
	if on_route and task == "sensor" and pos.z >= Level.TUN_Z0:
		if Game.extra_task == "cartpush" or (Game.extra_task == "cable" and main.generator.running):
			task = Game.extra_task
	match task:
		"generator":
			caption = tr("Генератор")
			return main.generator.global_position
		"inspect:grate":
			caption = tr("Решётка")
			return Vector3(Level.TUN_CX, Level.FLOOR_Y, Level.GRATE_Z)
		"token":
			caption = tr("Жетон Седьмого")
			var token := main._first_pickup("token")
			return token.global_position if token else main.level.lower.center(main.level.lower.goal)
		"descend", "platform":
			caption = tr("Платформа")
			return main.level.lower.center(main.level.lower.goal)
		"door", "inspect:nest", "exit":
			caption = tr("Дверь № 48")
			return main.signal_story.door.global_position
		"cartpush":
			caption = tr("Вагонетка")
			return main.cart.global_position
		"cable":
			if main.generator.running:
				caption = tr("Заглуши дизель")
				return main.generator.global_position
	var best := INF
	var result := ladder
	caption = tr("К станции")
	if task == "webs":
		for n in get_tree().get_nodes_in_group("webs"):
			var web := n as Web
			if not web or web.is_dead() or web.is_queued_for_deletion():
				continue
			var d := pos.distance_to(web.global_position)
			if d < best:
				best = d
				caption = tr("Паутина")
				result = web.global_position
		return result
	var map := main.hud._map
	for mark in map.marks:
		if mark.size() < 3 or not map._show_mark(mark):
			continue
		var kind: String = mark[2]
		if kind != task and not (on_route and kind == Game.extra_task and kind in ["valves", "fuse", "filters", "photo", "cable"]):
			continue
		var item = mark[3] if mark.size() == 4 else null
		if kind == "filters" and (item is FilterCrate) != (p.filters == 0):
			continue
		if kind == "fuse" and (item is Pickup) != (p.fuses == 0):
			continue
		if kind == "relay" and (item is Pickup) != (p.relays == 0):
			continue
		if kind == "valves" and item.index != Game.valve_order[Game.tasks_progress("valves")]:
			continue
		var d := pos.distance_to(mark[0])
		if d < best:
			best = d
			result = mark[0]
			caption = str(mark[1])
	return result
