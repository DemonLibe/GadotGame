class_name Biter
extends CharacterBody3D
## Кусачий паук (седьмая смена): крупнее тех, что на стенах, бегает по полу и бросается на обходчика.
## Фонарь видит издалека, в темноте замечает только вблизи, идёт на шум.
## Одна пуля — и всё. Огня боится: от горелки пятится, а вплотную — сгорает.

const DAMAGE := 10.0
const SPEED := 3.4
const BITE_RANGE := 0.9
const SIGHT_LIT := 14.0
const SIGHT_DARK := 5.0
const LOSE_TIME := 4.0
const WINDUP := .21

var player: Player
var _unstuck := Unstuck.new()  # обход углов и колонн, чтобы не тёрся о стену
var level: Level
var _chasing := false
var _dead := false
var _cooldown := 0.0
var _think := 0.0
var _unseen := 0.0
var _flee := 0.0
var _goal := Vector3.ZERO
var _model := preload("res://scripts/props/spider_rig.gd").new(.91,true)
var _windup := 0.0


func _ready() -> void:
	add_to_group("day_objects")
	add_to_group("biters")
	collision_layer = Crawler.LAYER
	collision_mask = 1 | Geo.WALL_LAYER
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	shape.shape = sphere
	shape.position.y = 0.3
	add_child(shape)
	add_child(_model)
	Game.noise_made.connect(_on_noise)
	_goal = global_position


func _on_noise(pos: Vector3, radius: float) -> void:
	if not player or player.creatures_paused() or is_queued_for_deletion():
		return
	if _dead or _chasing:
		return
	var distance := level.noise_distance(global_position, pos, radius) if level else global_position.distance_to(pos)
	if distance > radius:
		return
	_goal = pos


func _physics_process(delta: float) -> void:
	if _dead:
		_model.advance(delta,0,0)
		return
	if player == null or player.creatures_paused() or is_queued_for_deletion():
		return
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	_cooldown -= delta
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_perceive()
	var to_p := player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	# Огонь: вплотную — сгорает, рядом — пятится.
	if player.is_burning() and dist < 3.0 and absf(player.global_position.y-global_position.y)<1.5 \
			and _clear(global_position+Vector3.UP*.2,player.camera.global_position):
		_windup = 0.0
		if dist < 1.6:
			_die()
			return
		_flee = 1.5
	var target := _goal
	if level:
		target = level.next_waypoint(global_position, target)
	var s := SPEED if _chasing else SPEED * 0.4
	if _flee > 0.0:
		_flee -= delta
		target = global_position - to_p.normalized() * 3.0
		s = SPEED
	var go := target - global_position
	go.y = 0.0
	var v := Vector3.ZERO
	var stop := BITE_RANGE * 0.7 if _chasing and _flee <= 0.0 else 0.4
	if go.length() > stop and _windup <= 0.0:
		v = go.normalized() * s
		look_at(global_position + go, Vector3.UP)
	v = _unstuck.steer(v, delta)
	velocity.x = v.x
	velocity.z = v.z
	move_and_slide()
	_unstuck.check(self, v, delta)
	_model.advance(delta,v.length(),dist)
	var in_range := _chasing and _flee <= 0.0 and not player.hiding and dist < BITE_RANGE \
			and absf(player.global_position.y-global_position.y) < 1.5
	if _windup > 0.0:
		_windup = maxf(0.0,_windup-delta)
		if _windup == 0.0 and in_range and _clear(global_position+Vector3.UP*.2,player.camera.global_position):
			player.take_damage(DAMAGE)
			Game.add_fear(6.0)
	elif in_range and _cooldown <= 0.0 and _clear(global_position+Vector3.UP*.2,player.camera.global_position):
		_windup = WINDUP
		_cooldown = 1.1
		_model.strike()
		Game.play_at(Sfx.scuttle(),global_position,-7.0)


func _perceive() -> void:
	if player.global_position.y > Level.FLOOR_Y + 5.0 or player.hiding:
		_chasing = false
		return
	var eye := global_position + Vector3(0, 0.3, 0)
	var dist := eye.distance_to(player.global_position)
	var r := SIGHT_LIT if player.has_light() else SIGHT_DARK
	if dist < r and _clear(eye, player.camera.global_position):
		if not _chasing:
			Game.play_at(Sfx.scuttle(), global_position, -2.0)
		_chasing = true
		_goal = player.global_position
		_unseen = 0.0
	elif _chasing:
		_unseen += 0.25
		if _unseen > LOSE_TIME:
			_chasing = false


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | Geo.WALL_LAYER)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Попадание пули.
func hit() -> void:
	_die()


func _die() -> void:
	if _dead:
		return
	_dead = true
	collision_layer = 0
	_model.die()
	Game.play_at(Sfx.hiss(), global_position, -6.0)
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(_model, "scale", _model.scale * 0.01, 0.6)
	tw.tween_callback(queue_free)
