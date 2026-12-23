class_name Trolley
extends StaticBody3D
## Ручная дрезина на путях основного тоннеля. Быстро — но рычаг лязгает на весь тоннель, и качать его надо самому:
## выдохся — катишься по инерции. Через паутину и ограждение не проедет. Стоит за вагонеткой, у ПК 5.

const HOME_Z := -176.0       # где стоит в начале смены (дальше вагонетки — путь к станции занят ею)
const MAX_SPEED := 9.0
const ACCEL := 2.6
const FRICTION := 1.1
const BRAKE := 5.0
const PUMP_STAMINA := 9.0    # расход выносливости в секунду, пока качаешь

var main  # Main
var speed := 0.0             # вдоль z: минус — вглубь
var rider = null
var braking := false
var _brake: Node3D
var _wheels: Array[Node3D] = []
var _lever: Node3D
var _phase := 0.0
var _clack := 0.0
var _noise := 0.0
var _roll: AudioStreamPlayer3D


func _ready() -> void:
	ExtModels.fixture(self, "draisine")
	_lever = ExtModels.fixture(self, "draisine_beam", Vector3(0, 1.275, 0))
	_lever.scale.z = 0.71
	_brake = ExtModels.fixture(self, "draisine_brake", Vector3(-0.49, 0.53, 0.26))
	for side in [-1, 1]:
		for z in [-0.684, 0.684]:
			var wheel := ExtModels.fixture(self, "draisine_rotor", Vector3(0.61 * side, 0.218, z))
			wheel.rotation.y = PI if side < 0 else 0.0
			_wheels.append(wheel)
		Geo.label(self, Vector3(0.694 * side, 0.43, 0), tr("ДР-2"), 90 * side, 36, Color("f5dab0"), true, 0.0025)
	Geo.collider_box(self, Vector3(1.37, 0.48, 2.12), Vector3(0, 0.24, 0))
	Geo.collider_box(self, Vector3(0.23, 0.8, 0.18), Vector3(0, 0.88, 0))
	_roll = AudioStreamPlayer3D.new()
	_roll.stream = ShiftScore.effect("rolling")
	_roll.unit_size = 6.0
	_roll.volume_db = -60.0
	_roll.position = Vector3(0, 0.3, 0)
	add_child(_roll)
	_roll.add_to_group("echo_source")
	_roll.play()


func reset() -> void:
	position = Vector3(Level.TUN_CX, Level.FLOOR_Y, HOME_Z)
	speed = 0.0
	rider = null
	_phase = 0
	_clack = 0
	_noise = 0
	braking = false
	_brake.rotation.x = 0
	_lever.rotation.x = 0
	for wheel in _wheels:
		wheel.rotation = Vector3(0, PI if wheel.position.x < 0 else 0.0, 0)


func hand_grip(left: bool) -> Vector3:
	if left and braking:
		return _brake.to_global(Vector3(0, 0.49, 0))
	return _lever.to_global(Vector3(-0.25 if left else 0.25, 0, 0.723))


func get_prompt(player) -> String:
	if player.riding == self:
		if absf(speed) > 1.5:
			return tr("%d км/ч   ·   W / S — рычаг   ·   Пробел — тормоз") % roundi(absf(speed) * 3.6)
		return tr("E — сойти · W / S — рычаг · Пробел — тормоз")
	return tr("Дрезина — E: встать на площадку")


func interact(player) -> void:
	if player.riding == self:
		if absf(speed) > 1.5:
			return
		player.riding = null
		rider = null
		player.global_position = global_position + Vector3(-1.05, 0.05, 0)
		return
	if player.hiding or player.climbing:
		return
	player.riding = self
	rider = player
	Game.say_once("trolley", tr("Ручная дрезина. Быстрее, чем пешком, — и слышно её, наверное, до самой решётки."), Game.THOUGHT, 4.5)


## Сесть на место обходчика: пока он на площадке — рычаг его руками. push: +1 — по взгляду, -1 — назад.
func pump(push: float, look_z: float, delta: float, can_pump: bool) -> void:
	if push == 0.0 or not can_pump:
		return
	var want := signf(look_z) * push   # куда по z хочет ехать
	if speed != 0.0 and signf(speed) != want:
		speed = move_toward(speed, 0.0, BRAKE * delta)
	else:
		speed = clampf(speed + want * ACCEL * delta, -MAX_SPEED, MAX_SPEED)


## Тормоз действует и при нулевой выносливости. Скрежет выдаёт дрезину один раз за нажатие.
func brake(pressed: bool, delta: float) -> void:
	if pressed and not braking and absf(speed) > 2.0:
		Game.play_at(ShiftScore.effect("brake"), global_position, -5.0)
		Game.make_noise(global_position, 22.0)
	braking = pressed
	if pressed:
		speed = move_toward(speed, 0, delta * 10.0)


func _physics_process(delta: float) -> void:
	if rider != null and (not is_instance_valid(rider) or rider.riding != self):
		rider = null
	if not rider:
		braking = false
	_brake.rotation.x = move_toward(_brake.rotation.x, 0.68 if braking else -0.22, delta * 5.0)
	speed = move_toward(speed, 0.0, FRICTION * delta * (1.0 if rider != null else 2.5))
	var k := absf(speed) / MAX_SPEED
	_roll.volume_db = lerpf(-60.0, -4.0, clampf(k * 2.0, 0.0, 1.0))
	_roll.pitch_scale = lerpf(0.6, 1.3, k)
	if speed == 0.0:
		return
	var z := position.z + speed * delta
	# Границы: дальше стоянки к станции путь занят вагонеткой; вглубь — ограждение смены или решётка.
	var deep := maxf(main.day_limit() + 3.5, Level.GRATE_Z + 3.5) if main else Level.GRATE_Z + 3.5
	if z > HOME_Z or z < deep:
		z = clampf(z, deep, HOME_Z)
		_stop("")
	# Паутина поперёк пути.
	for n in get_tree().get_nodes_in_group("webs"):
		var w := n as Web
		if w and w.blocking and not w.is_dead() and absf(w.global_position.x - Level.TUN_CX) < 1.0:
			var dz := w.global_position.z - z
			if absf(dz) < 2.2 and signf(dz) == signf(speed):
				z = w.global_position.z - signf(speed) * 2.2
				_stop(tr("Паутина поперёк пути. Дрезина в неё не пойдёт — жечь."))
	var travel := z - position.z
	position.z = z
	for wheel in _wheels:
		wheel.rotate(Vector3.RIGHT, travel / 0.196)
	_phase = wrapf(_phase + travel * 1.18, -PI, PI)
	_lever.rotation.x = sin(_phase) * 0.35
	# Стыки рельсов и лязг рычага — слышно тем дальше, чем быстрее.
	_clack -= absf(travel)
	if _clack <= 0.0:
		_clack += 5.0
		Game.play_at(ShiftScore.effect("joint"), global_position + Vector3(0, 0.2, 0), lerpf(-16.0, -6.0, k))
	_noise -= delta
	if _noise <= 0.0:
		_noise = 0.7
		Game.make_noise(global_position, lerpf(9.0, 26.0, k))


func _stop(why: String) -> void:
	if absf(speed) > 3.0:
		Game.play_at(Sfx.clank(), global_position + Vector3(0, 0.3, 0), 0.0)
		Game.make_noise(global_position, 20.0)
		if rider != null:
			rider.take_damage(absf(speed) * 0.8)
	speed = 0.0
	if why != "" and rider != null:
		Game.say(why, Game.THOUGHT, 3.5)
