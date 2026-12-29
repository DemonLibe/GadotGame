class_name Stalker
extends Node3D
## «Другой». Стоит на краю луча, дышит за спиной, ждёт за решёткой.
## Исчезает, когда на него смотрят. С третьей смены — охотится: идёт на шум и на свет,
## гонится, пока видит, ищет там, где потерял. Слушает у укрытий, если видел,
## как обходчик прятался, или уже выучил эту привычку.

signal vanished(mode: String, seen: bool)
## Охота кончилась тем, что он поймал обходчика.
signal caught

## Охота по сменам: каждый раз агрессивнее.
##   walk / run — скорость, когда ищет и когда видит; length — сколько длится охота;
##   search — сколько ищет на месте, где потерял; sight — видит без фонаря / с фонарём;
##   light — что делает, когда на него светят: "flee" уходит, "slow" замедляется, "ignore" — ничего;
const HUNT := {
	3: {"walk": 1.4, "run": 2.6, "length": 45.0, "search": 8.0, "sight": [6.0, 18.0], "light": "flee", "hear": 1.0},
	4: {"walk": 1.9, "run": 3.5, "length": 70.0, "search": 14.0, "sight": [8.0, 22.0], "light": "slow", "hear": 1.3},
	5: {"walk": 2.4, "run": 4.5, "length": 100.0, "search": 22.0, "sight": [10.0, 26.0], "light": "ignore", "hear": 1.6},
	7: {"walk": 2.7, "run": 4.8, "length": 110.0, "search": 26.0, "sight": [11.0, 28.0], "light": "ignore", "hear": 1.8},
}
const CATCH_RANGE := 1.2
## Сколько он ищет того, кто спрятался в шкаф, прежде чем уйти.
const HIDE_VANISH := 3.0
## Он учится. Дважды пересидел в шкафу — в третий раз он подойдёт к дверце и будет слушать:
## дышишь — вырвет дверцу. Прогонял светом — с каждым разом уходит из луча всё неохотнее.
const LEARN_HIDE := 2
const LISTEN_TIME := 5.0        # сколько стоит у дверцы и слушает
const LISTEN_TOLERANCE := 1.2   # сколько секунд дыхания он простит
const LEARN_LIGHT := 3          # после стольких раз свет его только замедляет

# Наклон поверх текущей анимации. SkeletonModifier восстанавливает позу после кадра.
class ListeningPose extends SkeletonModifier3D:
	var bend := 0.0
	var tilt := 0.0
	var turn := 0.0

	func _process_modification() -> void:
		if bend < .001 and absf(turn) < .001:
			return
		var rig := get_skeleton()
		for joint in ["joint3", "joint4"]:
			var i := rig.find_bone(joint)
			if i < 0:
				continue
			var parent := rig.get_bone_global_pose(rig.get_bone_parent(i)).basis.orthonormalized()
			var axes := parent.inverse()
			var nod := Quaternion(axes.x, bend * .27)
			var roll := Quaternion(axes.z, tilt * .34 if joint == "joint4" else 0.0)
			var lead := Quaternion(axes.y, turn * .21)
			rig.set_bone_pose_rotation(i, lead * nod * roll * rig.get_bone_pose_rotation(i))


var cart: Cart
var _pose := ListeningPose.new()
var _inspect := false
var _decoy := false
var _pause := 0.0
var _alarm := 0.0
var _vault := 0.0
var _landing := Vector3.ZERO
var _takeoff := Vector3.ZERO
var _mimic := AudioStreamPlayer3D.new()
var player: Player
var level: Level
var mode := ""
var _life := 0.0
var _lit := 0.0
var _seen := 0.0
var _anim: AnimationPlayer
# Охота.
var _cfg: Dictionary = {}
var _goal := Vector3.ZERO
var _anchors := {}
var _chasing := false
var _recoil := 0.0
var _flash_delay := 0.0
var _rush := 0.0
var _stride := 0.0
enum Trail { PATROL, SOUND, SIGHT }
var _trail := Trail.PATROL
var _origin := Vector3.ZERO
var _leg := 0
var _trace := Vector3.ZERO
var _noise_weight := 0.0
var _sweep := 0.0
var _turn := 1.0
var _unseen := 0.0
var _search := 0.0
var _lit_hunt := 0.0
var _in_cover := false
var _player_hid := false  # за эту охоту обходчик прятался в шкафу
var _hidden_t := 0.0
var _listen := 0.0     # сколько уже слушает у шкафа
var _heard := 0.0      # сколько секунд слышал дыхание
var _growl_t := 0.0
var _voice: AudioStreamPlayer3D

const IDLE := "Idle"
const RUN := "Run"
const ATTACK := "Attack"
const WALK := "Walk"
const MODEL_YAW := PI  # в файле лицом к +Z — разворачиваем к -Z узла (так смотрит look_at)
var _attack := ATTACK
const SCALE := 0.6
## Скример: середина морды над полом и с какого расстояния он влезает в кадр целиком.
const EYE_HEIGHT := 1.95
const SCREAM_DIST := 1.3
const LURE := Vector3(0, 2.1, -0.4)  # огонёк приманки (модель повёрнута лицом в -Z узла)
const FEET := 1.37  # начало модели — в тазу, ступни на 2.29 ниже (×SCALE): поднимаем на пол


func _ready() -> void:
	visible = false
	Game.noise_made.connect(_on_noise)
	var model: Node3D
	if ResourceLoader.exists(MODEL):
		model = _build_creature()
	else:
		model = _build_angler()
	# Голос: слышно издалека — по нему понятно, откуда он идёт.
	_voice = AudioStreamPlayer3D.new()
	_voice.position = Vector3(0, 1.8, 0)
	_voice.unit_size = 9.0
	_voice.volume_db = 2.0
	add_child(_voice)
	_mimic.bus = "Voice"
	_mimic.unit_size = 8.0
	_mimic.max_distance = 28.0
	_mimic.position = _voice.position
	add_child(_mimic)
	_voice.add_to_group("echo_source")
	_anim = Geo.model_anim(model, [IDLE, RUN, WALK])
	_anim.play(IDLE)
	_anim.seek(randf() * 2.0)


## Модель: Horror Game Monster (HorrorGameMaker.com, CC0) — ободранный кровавый гуманоид без лица,
## с пастью вместо головы. Выше человека. Анимации: покой, шаг, бег, прыжок (он же бросок).
const MODEL := "res://models/other/other.glb"
const HEIGHT := 2.15


func _build_creature() -> Node3D:
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# Ремни следуют за грудью, каска — за головой, включая клип броска.
	add_child(model)
	_gear(skeleton, "joint15", "broken_lamp")
	_gear(skeleton, "joint3", "harness_08")
	skeleton.add_child(_pose)
	skeleton.skeleton_updated.connect(_follow_bones.bind(skeleton))
	model.rotation.y = MODEL_YAW
	var skin := ProcTex.model_skin("res://models/other/other_albedo.png", Color(0.72, 0.66, 0.64), 0.65)
	skin.rim_enabled = true
	skin.rim = 0.3
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = skin
	# Рост по скелету — 1,87 м (габариты сетки у скиннинговой модели в сантиметрах врут).
	model.scale = Vector3.ONE * (HEIGHT / 1.87)
	_attack = "Jump"
	return model


func _gear(rig: Skeleton3D, bone: String, fixture: String) -> void:
	var index := rig.find_bone(bone)
	if index < 0:
		return
	# В шаблонах экспорта 4.3 BoneAttachment3D повторно отключает сигнал.
	# Следуем итоговой позе только при обновлении скелета.
	var anchor := Node3D.new()
	rig.add_child(anchor)
	anchor.transform = rig.get_bone_global_pose(index)
	_anchors[index] = anchor
	var kit := ExtModels.fixture(anchor, fixture)
	# Исходный скелет в сантиметрах, экспорт обвеса — в метрах.
	var rest := rig.global_transform.basis * rig.get_bone_global_rest(index).basis
	kit.basis = rest.inverse() * global_transform.basis * kit.basis
	if bone == "joint15":
		Geo.sphere(kit, Vector3(-.063,.12,.277),.028,ProcTex.emissive(Color("ff9637"),2.6))


func _follow_bones(rig: Skeleton3D) -> void:
	for index in _anchors:
		_anchors[index].transform = rig.get_bone_global_pose(index)


func _build_angler() -> Node3D:
	# Модель: Angler Man (piacenti, CC-BY 3.0) — человек с головой рыбы-удильщика.
	# Анимации (ожидание, бег, удар) сделаны для игры. Смотрит в +Z — разворачиваем.
	var model := Geo.model(self, "res://models/angler/angler.glb", null, Vector3(0, FEET, 0), Basis(Vector3.UP, PI).scaled(Vector3.ONE * SCALE))
	var skin := ProcTex.model_skin("res://models/angler/angler_albedo.png", Color(0.55, 0.5, 0.5), 0.9)
	skin.rim_enabled = true
	skin.rim = 0.4
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		# Поверхности: тело, глаза, кончик приманки. В GL Compatibility скиннинговая модель
		# с разными материалами на поверхностях перестаёт освещаться точечными светильниками —
		# поэтому тело целиком в одном материале, а светящиеся глаза и приманка — во второй
		# копии той же модели (чуть раздутой), где тело невидимо.
		var m := mi as MeshInstance3D
		m.material_override = skin
		if m.mesh.get_surface_count() < 3:
			continue
		var glow_mesh := m.duplicate() as MeshInstance3D
		glow_mesh.material_override = null
		glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_mesh.set_surface_override_material(0, _hidden())
		glow_mesh.set_surface_override_material(1, _glow(Color(0.62, 0.6, 0.46)))
		glow_mesh.set_surface_override_material(2, _glow(Color(1.0, 0.78, 0.45)))
		m.add_sibling(glow_mesh)
	# Приманка светит: тёплый огонёк над головой — видно издалека, в темноте он сам выдаёт себя.
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.35)
	glow.light_energy = 0.8
	glow.omni_range = 2.5
	glow.shadow_enabled = false
	glow.position = LURE
	add_child(glow)
	return model


## Светится сам, без освещения; grow — чтобы не мерцал поверх той же поверхности тела.
static func _glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.grow = true
	m.grow_amount = 0.01
	return m


static func _hidden() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, 0)
	return m


## mode: "sighting" — далеко в луче, "behind" — за спиной, "watch" — наблюдает, "nest" — финал.
func appear(pos: Vector3, new_mode: String, life: float) -> void:
	global_position = pos
	mode = new_mode
	_life = life
	_lit = 0.0
	_seen = 0.0
	visible = true
	_pose.bend = .88
	_pose.turn = 0.0
	_pose.tilt = -.46
	if new_mode == "sighting" and _anim.has_animation(WALK):
		_anim.play(WALK, .2, -.24, true)
	_face_player()


func hide_now() -> void:
	_mimic.stop()
	_pose.bend = 0
	_pose.turn = 0
	_pose.tilt = 0
	_listen = 0
	_pause = 0
	_sweep = 0
	_vault = 0
	_chasing = false
	visible = false
	if _voice:
		_voice.stop()
	mode = ""
	if is_in_group("creatures"):
		remove_from_group("creatures")
	_anim.play(IDLE)
	_anim.speed_scale = 1.0


## Охота: появиться в pos и искать обходчика. day — номер смены (3–5), от него зависит злость.
func hunt(pos: Vector3, day: int) -> void:
	_stride = 0.0
	_trace = Vector3.ZERO
	_trail = Trail.PATROL
	_leg = 0
	_noise_weight = 0
	_sweep = 0
	_turn = 1.0 if (Game.network_seed & 1) else -1.0
	_cfg = HUNT[day] if HUNT.has(day) else HUNT[clampi(day, 3, 5)]
	appear(pos, "hunt", float(_cfg["length"]))
	add_to_group("creatures")  # пауки разбегаются и от него
	# Обход оси тоннеля. До первого шума не сворачивает за игроком в штольню.
	_goal = pos
	if level and level.lower.contains(pos):
		var cell := level.lower.cell_of(player.global_position)
		if level.lower.cells.has(cell):
			_goal = level.lower.center(cell)
	else:
		var direction := signf(player.global_position.z - pos.z)
		_goal.z = clampf(pos.z + direction * 42.0, Level.GRATE_Z + 1.0, -31.0)
		if _goal.distance_to(pos) > .1:
			look_at(_goal)
	_inspect = false
	_decoy = false
	_pause = 1.35
	_alarm = 0
	_vault = 0
	_chasing = false
	_unseen = 0.0
	_search = float(_cfg["search"])
	_lit_hunt = 0.0
	_player_hid = false
	_in_cover = false
	_recoil = 0
	_hidden_t = 0.0
	_listen = 0.0
	_heard = 0.0
	_growl_t = randf_range(1.0, 2.5)
	_anim.play(IDLE)
	_say(Sfx.sniff())


## Обвал. В открытом перегоне он держит след. Удар даёт время вырваться.
func pursue(pos: Vector3) -> void:
	hunt(pos, Game.FINAL_DAY)
	mode = "pursuit"
	_pause = 0
	_say(Sfx.stalker_roar())
	_chasing = true
	_recoil = 1.65
	_flash_delay = 0.0
	_rush = 11.0


func _pursue(delta: float) -> void:
	_recoil -= delta
	_flash_delay -= delta
	if _recoil > 0.0:
		return
	_chasing = true
	var target := player.global_position
	var gap := global_position.distance_to(target)
	var head := global_position + Vector3.UP * 1.55
	if _flash_delay <= 0.0 and player.is_lighting(head):
		_lit += delta
		if _lit >= 0.55:
			_recoil = 2.6
			_flash_delay = 12.0
			_anim.play(IDLE, 0.16)
			_say(Sfx.stalker_roar())
			_lit = 0.0
			return
	else:
		_lit = 0.0
	if player.hiding and gap < 2.6:
		_listen_at_cover(delta)
		return
	else:
		_listen = 0
		_heard = 0
	if gap < CATCH_RANGE and not player.hiding and player.is_looking_at(head, -1.0):
		_recoil = 3.8
		_anim.play(_attack, 0.1)
		Game.play_ui(Sfx.sting(), -4.0)
		player.take_damage(42.0)
		return
	# Слышно вдох перед броском. Между рывками можно идти и восстановить силы.
	_rush -= delta
	if _rush <= 0.0:
		_rush += 19.0
		_say(Sfx.stalker_roar())
	var burst := _rush <= 17.7 and _rush >= 12.9
	# При обвале шаг ускоряется до 4,68 м/с, бег до 7,56. Дрезина быстрее обоих.
	var speed := 7.25 if burst else lerpf(4.20, 6.30, smoothstep(11.0, 35.0, gap))
	_goal = target
	_move_to_goal(delta, speed)


func _on_noise(pos: Vector3, radius: float) -> void:
	if mode != "hunt" or (_chasing and _unseen < 0.25):
		return
	var reach := radius * float(_cfg["hear"])
	var distance := level.noise_distance(global_position, pos, reach) if level else global_position.distance_to(pos)
	if distance > reach:
		return
	var weight := radius / (1.0 + distance * 0.07)
	if weight < _noise_weight:
		return
	if _inspect and _listen > 0.0:
		return # Уже склонился к дверце, слушает дыхание.
	if _noise_weight < .01 and not _chasing and _pause <= 0.0:
		_pause = .36
	_noise_weight = weight
	_goal = Vector3(pos.x, global_position.y, pos.z)
	# Пока игрок на виду, шум игнорируется. После потери следа охотника
	# можно увести к последнему громкому звуку даже во время преследования.
	_chasing = false
	_trail = Trail.SOUND
	_leg = 0
	if _goal.distance_to(player.global_position) > 3.0 and radius >= 16:
		_inspect = false
		Game.say_once("hunt_lured", tr("Он повернул на звон. Сейчас можно пройти тихо."), Game.SYSTEM, 2.6)
	elif player.cranking:
		Game.say_once("hunt_crank", tr("Он слышит треск динамо."), Game.SYSTEM, 2.4)
	elif player.velocity.length() > 3.5:
		Game.say_once("hunt_steps", tr("Он слышит бег. Присядь и смени направление."), Game.SYSTEM, 2.6)
	_search = float(_cfg["search"])
	_sweep = 0.0


func _say(stream: AudioStream) -> void:
	_voice.stream = stream
	_voice.pitch_scale = randf_range(0.9, 1.05)
	_voice.play()


func is_chasing() -> bool:
	return mode in ["hunt", "pursuit"] and _chasing


func player_hid_during_hunt() -> bool:
	return _player_hid


func _face_player() -> void:
	if player == null:
		return
	var p := player.global_position
	p.y = global_position.y
	if global_position.distance_to(p) > 0.2:
		look_at(p, Vector3.UP)


func _process(delta: float) -> void:
	if not visible or player == null:
		return
	if mode in ["hunt", "pursuit"] and player.creatures_paused():
		return
	var leaning := mode in ["hunt","pursuit"] and (_listen > 0 or _pause > 0 or _sweep > 0)
	var bend := 1.0 if leaning and not _chasing else 0.0
	if _chasing and _vault <= 0 and _recoil <= 0:
		bend = .28
	_pose.bend = move_toward(_pose.bend, bend, delta * 1.8)
	_pose.turn = move_toward(_pose.turn, 0.0, delta*4)
	var tilt := _pose.bend * sin((_listen + _sweep + _pause) * 2.17)
	_pose.tilt = move_toward(_pose.tilt, tilt, delta*2.6)
	if _vault > 0:
		_cross_cart(delta)
		return
	if mode == "pursuit":
		_pursue(delta)
		return
	if mode == "hunt":
		_hunt_update(delta)
		return
	_face_player()
	_life -= delta
	var head := global_position + Vector3(0, 1.7, 0)
	var dist := player.global_position.distance_to(global_position)
	match mode:
		"sighting", "watch":
			if player.is_lighting(head):
				_lit += delta
			if mode == "sighting":
				global_position += global_transform.basis.z * 0.25 * delta  # медленно пятится в темноту
			if _lit > 0.3:
				_vanish(true)
			elif dist < 8.0 or _life <= 0.0:
				_vanish(false)
		"behind":
			if player.is_looking_at(head, 0.8):
				_seen += delta
			if _seen > 0.1:
				_vanish(true)
			elif _life <= 0.0:
				_vanish(false)


func _hunt_update(delta: float) -> void:
	if _recoil > 0.0:
		_recoil -= delta
		if _recoil < 2.05:
			_anim.play(IDLE, .22)
		return
	_noise_weight = move_toward(_noise_weight, 0, delta * 6.5)
	_life -= delta
	var head := global_position + Vector3(0, 1.7, 0)
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if player.hiding:
		if not _in_cover:
			_in_cover = true
			_inspect = (_chasing and _unseen < .4 and dist < 9) or int(Game.habit["hide"]) >= LEARN_HIDE
		_player_hid = true
		_chasing = false
		if dist < 8.0 and (player.has_light() or player.cranking):
			_inspect = true
		if _inspect:
			_goal = player.global_position
			if dist < 2.4:
				_listen_at_cover(delta)
				return
		else:
			_hidden_t += delta
			if _hidden_t > HIDE_VANISH:
				_vanish(false)
				return
	else:
		_in_cover = false
		_hidden_t = 0.0
		_listen = 0.0
		_heard = 0.0
		_inspect = false
	_growl_t -= delta
	if _growl_t <= 0.0:
		_growl_t = randf_range(3.0, 6.0)
		if not _voice.playing and not _mimic.playing:
			_say(Sfx.stalker_growl())
	# Свет: в третью смену он уходит из луча, в четвёртую — вязнет, в пятую — не замечает.
	var lit := player.is_lighting(head)
	var speed_k := 1.0
	if lit:
		_lit_hunt += delta
		var lights := int(Game.habit["light"])
		var react := str(_cfg["light"])
		if react == "flee" and lights >= LEARN_LIGHT:
			react = "slow"  # привык: свет его уже не гонит
		match react:
			"flee":
				if _lit_hunt > 0.6 + lights * 0.7:
					Game.habit["light"] = lights + 1
					if lights + 1 == LEARN_LIGHT:
						Game.write_foreign(tr("Свет. Сначала больно. Потом привыкаешь."))
					_vanish(true)
					return
			"slow":
				speed_k = 0.5
	else:
		_lit_hunt = maxf(0.0, _lit_hunt - delta)
	# Видит ли.
	var sees := false
	if not player.hiding:
		var sight: Array = _cfg["sight"]
		var r: float = sight[1] if player.has_light() else sight[0]
		if player.crouching and not player.has_light():
			r *= 0.6
		# Присев, можно прокрасться за спиной. Бег, свет и близкий контакт выдают.
		var facing := -global_basis.z.dot(to_player.normalized())
		var exposed := dist < 2.5 or facing > -0.25 or lit or player.has_light()
		sees = exposed and absf(player.global_position.y - global_position.y) < 2.6 and dist < r and player.is_looking_at(head, -1.0)
	# Короткое окно, чтобы погасить свет или уйти за угол. Бег выдаёт сразу.
	_alarm = move_toward(_alarm, 1.0 if sees else 0.0, delta * (1.0 if sees else 2.5))
	if sees and not _chasing and dist > 3.0 and player.velocity.length() < 3.5 and _alarm < .55:
		_pause = .12
		_face_player()
		_anim.play(IDLE, .18)
		return
	if sees:
		_pause = 0
		_sweep = 0
		if not _chasing:
			_mimic.stop()
			if player.has_light() and (dist > float(_cfg["sight"][0]) or -global_basis.z.dot(to_player.normalized()) <= -.25):
				Game.say_once("hunt_light", tr("Свет выдал тебя. Погаси фонарь и уйди за угол."), Game.SYSTEM, 2.6)
			elif dist < 3.0:
				Game.say_once("hunt_close", tr("Слишком близко. Он видит тебя даже без света."), Game.SYSTEM, 2.4)
			else:
				Game.say_once("hunt_sight", tr("Он тебя видит. Скройся за поворотом."), Game.SYSTEM, 2.4)
			_say(Sfx.stalker_roar())
			Game.add_fear(15.0)
		_chasing = true
		_unseen = 0.0
		_goal = player.global_position
		_trail = Trail.SIGHT
		_leg = 0
		_trace = Vector3(player.velocity.x, 0, player.velocity.z).limit_length(4.0)
		_sweep = 0
		_noise_weight = 0
	elif _chasing:
		# Ищет по последней видимой скорости. Обход за углом сбивает со следа.
		if is_zero_approx(_unseen) and level:
			var predicted := _goal + _trace * 0.85
			if level.is_walkable(predicted):
				_goal = predicted
		_unseen += delta
		if _unseen > 3.0:
			_chasing = false
			_search = float(_cfg["search"])
	if _pause > 0 and not _chasing:
		_pause -= delta
		_anim.play(IDLE, .15)
		return
	# Поймал.
	if dist < CATCH_RANGE and sees:
		_catch()
		return
	var speed := float(_cfg["run"] if _chasing else _cfg["walk"]) * speed_k
	if player.riding and dist < 23 and absf(player.riding.speed) > 3.0:
		speed = maxf(speed, minf(absf(player.riding.speed) + 1.2, 7.8) * speed_k)
	_move_to_goal(delta, speed)


func _move_to_goal(delta: float, speed: float) -> void:
	var target := _goal
	if level:
		target = level.next_waypoint(global_position, _goal)
	var go := target - global_position
	go.y = 0.0
	if go.length() > 0.3:
		if _try_vault(go):
			return
		var step := go.normalized() * minf(speed * delta, go.length())
		var before := global_position
		var next := global_position + step
		if level == null or level.is_walkable(next) or not level.is_walkable(global_position):
			global_position = next
		else:
			var axis := level.axis_at(global_position)
			global_position += axis * signf(step.dot(axis)) * step.length()
		_stride += global_position.distance_to(before)
		var length := 1.46 if _chasing else 1.05
		if _stride >= length:
			_stride -= length
			Game.play_at(ShiftScore.effect("footfall"), global_position + Vector3.UP * 0.17, -3.0 if _chasing else -8.0)
		# Плечи начинают поворот до корпуса. Скорость клипа следует за пройденным расстоянием.
		var yaw := atan2(-go.x,-go.z)
		var rate := 8.5 if _chasing else 4.7
		rotation.y = rotate_toward(rotation.y, yaw, rate * delta)
		var turn := clampf(angle_difference(rotation.y, yaw),-1.0,1.0)
		_pose.turn = move_toward(_pose.turn,turn,delta*9)
		var clip := RUN if _chasing or not _anim.has_animation(WALK) else WALK
		if _anim.current_animation != clip:
			_anim.play(clip, .2)
		var stride_speed := global_position.distance_to(before) / maxf(delta,.001)
		_anim.speed_scale = clampf(stride_speed / (3.4 if clip == RUN else 1.85), .48, 1.75)
	else:
		# Пришёл туда, где слышал или видел, — стоит, принюхивается, бродит рядом.
		_anim.play(IDLE, 0.3)
		_anim.speed_scale = 1.0
		_search -= delta
		if _search <= 0.0 and not _chasing:
			_vanish(false)
			return
		if not _decoy and not player.hiding and not _chasing and global_position.distance_to(player.global_position) < 24:
			_false_call()
		_search_nearby(delta)
	if mode == "hunt" and _life <= 0.0 and not _chasing:
		_vanish(false)


## На звук — остановиться, вслушаться и проверить обе стороны источника.
## После погони — пройти дальше по последнему курсу, затем проверить обратную сторону.
func _search_nearby(delta: float) -> void:
	if not level or _chasing:
		return
	if _leg == 0 and _sweep == 0:
		_origin = global_position
		if _trail == Trail.SOUND and not _mimic.playing:
			_say(Sfx.sniff())
	_sweep += delta
	var delay := 1.85
	var reach := 4.2
	var axis := level.axis_at(_origin)
	if _trail == Trail.SOUND:
		delay = 2.45
		reach = 2.6
	elif _trail == Trail.SIGHT:
		delay = .65
		reach = 6.5
		if _leg == 0 and absf(_trace.dot(axis)) > .1:
			_turn = signf(_trace.dot(axis))
	rotate_y(_turn * cos(_sweep * 3.1) * 1.6 * delta)
	if _sweep < delay:
		return
	_sweep = 0
	_leg += 1
	var point := _origin + axis * _turn * reach
	_turn = -_turn
	# Не резать угол у развилки и не выходить из коридора в глухую стену.
	if level.is_walkable(point) and level.is_walkable(_origin.lerp(point, .5)):
		_goal = point


func _false_call() -> void:
	_decoy = true
	_voice.stop()
	Game.prepare_voice(_mimic, "d_clear")
	_mimic.play()
	Game.say(tr("Чисто. Можешь выходить."), Game.WHISPER, 2.4)
	var axis := level.axis_at(global_position) if level else Vector3.FORWARD
	var steps := create_tween()
	for i in 3:
		steps.tween_interval(.56)
		steps.tween_callback(_false_step.bind(global_position + axis * _turn * (i+2)))


func _false_step(at: Vector3) -> void:
	if mode == "hunt" and _decoy and not _chasing:
		Game.play_at(ShiftScore.effect("footfall"), at, -6.0)


func _listen_at_cover(delta: float) -> void:
	if _listen == 0.0:
		_anim.speed_scale = 1.0
		_mimic.stop()
		_say(Sfx.sniff())
		Game.say_once("he_listens", tr("Он слушает. Не дышать."), Game.THOUGHT, 3.5)
	_listen += delta
	_chasing = false
	if player.cranking or player.has_light():
		_heard += 2.0 * delta
	elif not player.holding_breath:
		_heard += delta
	_anim.play(IDLE, .22)
	_face_player()
	if _heard > LISTEN_TOLERANCE:
		if player.has_light() or player.cranking:
			Game.say_once("cover_light", tr("В укрытии тебя выдали фонарь или динамо."), Game.SYSTEM, 2.8)
		else:
			Game.say_once("cover_breath", tr("Он услышал дыхание. В укрытии зажми Пробел."), Game.SYSTEM, 2.8)
		Game.play_at(Sfx.clank(), player.global_position + Vector3.UP, 4.0)
		player.exit_hide()
		_anim.play(_attack, .09)
		_say(Sfx.stalker_roar())
		Game.play_ui(Sfx.sting())
		_listen = 0.0
		_heard = 0.0
		_unseen = 0.0
		_chasing = true
		_in_cover = false
		_recoil = 2.8
		player.take_damage(35.0)
		Game.add_fear(30.0)
	elif _listen > LISTEN_TIME:
		Game.play_at(ShiftScore.effect("footfall"),global_position,-9.0)
		_vanish(false)


## Прыжок с опорой на вагонетку. Не проходит сквозь кузов и не бьёт в полёте.
func _try_vault(go: Vector3) -> bool:
	if not cart or absf(go.z) < 1.5 or absf(global_position.y - cart.global_position.y) > .6:
		return false
	var dir := go.normalized()
	if absf(dir.z) < .87:
		return false
	var dz := (cart.global_position.z - global_position.z) / dir.z
	if dz < 1.0 or dz > 1.93 or go.length() < dz:
		return false
	var across := global_position + dir * dz
	if absf(across.x - cart.global_position.x) > .69:
		return false
	_landing = across + dir * 1.66
	if level and not level.is_walkable(_landing):
		return false
	_takeoff = global_position
	_vault = .86
	look_at(across)
	_anim.play(_attack, .1)
	_anim.speed_scale = .8
	Game.play_at(Sfx.clank(), cart.global_position + Vector3.UP, -2.0)
	return true


func _cross_cart(delta: float) -> void:
	_vault = maxf(0, _vault - delta)
	var t := 1.0 - _vault / .86
	global_position = _takeoff.lerp(_landing,t) + Vector3.UP * (5.2 * t * (1.0-t))
	if _vault == 0:
		_anim.speed_scale = 1.0
		Game.play_at(ShiftScore.effect("footfall"), global_position)


func _catch() -> void:
	_anim.speed_scale = 1.0
	_anim.play(_attack, 0.05)
	_face_player()
	mode = "caught"
	Game.play_ui(Sfx.sting(), 4.0)
	_say(Sfx.stalker_roar())
	caught.emit()


func _vanish(seen: bool) -> void:
	var old := mode
	if old == "hunt" and _player_hid and not seen:
		Game.habit["hide"] = int(Game.habit["hide"]) + 1
		if int(Game.habit["hide"]) == LEARN_HIDE:
			Game.write_foreign(tr("Спрятался. Опять. Теперь я знаю, что слушать."))
	hide_now()
	vanished.emit(old, seen)
