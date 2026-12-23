class_name RoomDoor
extends Node3D
## Железная дверь служебной комнаты. Каждую смену открыты разные двери.
## Узел стоит в дверном проёме на полу, +Z смотрит в тоннель.

var is_open := false
var jammed := false  # сегодня была открыта, но её захлопнули — можно открыть снова
var _swing: Tween
var _leaf: StaticBody3D
var _handle: Node3D
var grabbed := false
var _travel := 0.0


func _ready() -> void:
	var frame := ProcTex.flat(Color(0.2, 0.2, 0.21), 0.6, 0.7)
	Geo.box(self, Vector3(-0.66, 1.1, 0), Vector3(0.06, 2.2, 0.12), frame, false)
	Geo.box(self, Vector3(0.66, 1.1, 0), Vector3(0.06, 2.2, 0.12), frame, false)
	Geo.box(self, Vector3(0, 2.17, 0), Vector3(1.38, 0.06, 0.12), frame, false)
	# Створка на петлях у левого края.
	_leaf = StaticBody3D.new()
	_leaf.position = Vector3(-0.62, 0, 0)
	add_child(_leaf)
	ExtModels.fixture(_leaf, "maintenance_leaf")
	_handle = ExtModels.fixture(_leaf, "latch", Vector3(1.103, 1.066, 0))
	Geo.label(_leaf, Vector3(0.62, 1.7, 0.062), tr("СЛУЖЕБНОЕ\nПОМЕЩЕНИЕ"), 0, 22, Color(0.85, 0.8, 0.6), true)
	Geo.collider_box(_leaf, Vector3(1.22, 2.12, 0.08), Vector3(0.62, 1.07, 0))


func set_open(value: bool, animate := false) -> void:
	grabbed = false
	is_open = value
	if value:
		jammed = false
	if not is_node_ready():
		await ready
	# Открытая створка уходит внутрь комнаты (в сторону -Z).
	if _swing and _swing.is_valid():
		_swing.kill()
	_handle.rotation.z = 0
	var angle := deg_to_rad(100.0) if value else 0.0
	if animate:
		_swing = create_tween()
		_swing.tween_property(_leaf, "rotation:y", angle, 0.44 if value else 0.19).set_trans(Tween.TRANS_SINE)
	else:
		_leaf.rotation.y = angle
	_leaf.collision_layer = 2 if value else 1


func take_handle() -> void:
	if _swing and _swing.is_valid():
		_swing.kill()
	grabbed = true
	_travel = 0
	_handle.rotation.z = 0.48
	Game.play_at(Sfx.click(), _handle.global_position, -9)


func drag(amount: float) -> void:
	_travel += absf(amount)
	_leaf.rotation.y = clampf(_leaf.rotation.y + amount * 0.008, 0.0, 1.745)
	_leaf.collision_layer = 2 if _leaf.rotation.y > 1.2 else 1


func release_handle(player: Player) -> void:
	var open := not is_open if _travel < 9 else _leaf.rotation.y >= 0.86
	var near := to_local(player.global_position)
	if absf(near.x) < 0.91 and absf(near.z) < 0.42:
		open = true
	set_open(open, true)
	jammed = not open
	Game.play_at(Sfx.creak(), _handle.global_position, -10)
	Game.make_noise(global_position, 5.0)


## Дверь захлопнулась сама.
func slam() -> void:
	if not is_open or grabbed:
		return
	set_open(false, true)
	jammed = true
	Game.play_at(Sfx.clank(), global_position + Vector3(0, 1.1, 0), 2.0)


func get_prompt(_player) -> String:
	if is_open or jammed:
		return tr("E — дверь   ·   держи E и тяни мышью")
	return tr("Дверь заперта")


func interact(_player) -> void:
	if is_open:
		return
	if jammed:
		set_open(true, true)
		Game.play_at(Sfx.creak(), global_position + Vector3(0, 1.1, 0), -6.0)
		return
	Game.play_at(Sfx.clank(), global_position + Vector3(0, 1.1, 0), -8.0)
	Game.say_once("door_locked_%d" % get_index(), tr("Заперто. Вчера здесь двери не было... или была?"), Game.THOUGHT, 3.0)
