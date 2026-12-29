class_name ShiftScore
extends AudioStreamPlayer
## Одна мелодия на смену. Петли напряжения и погони идут на той же сетке по 16 тактов.
const TRACKS := ["window", "depth", "pursuit", "listening"]
const FLOOR_DB := -70.0
static var _sounds := {}
var mix := AudioStreamSynchronized.new()
var target := Vector3(-7, -21, FLOOR_DB)
var _level := Vector4.ZERO
var _search_db := FLOOR_DB
var _duck := 0.0
var _chase_tail := 0.0
var theme := 0


func _init(initial := 0) -> void:
	theme = initial


func _ready() -> void:
	bus = "Music"
	select_theme(theme)


func select_theme(number: int) -> void:
	if number == theme and playing:
		return
	stop()
	theme = clampi(number, 0, 8)
	mix = AudioStreamSynchronized.new()
	_level = Vector4.ZERO
	_search_db = FLOOR_DB
	_chase_tail = 0.0
	_duck = 0.0
	mix.stream_count = TRACKS.size()
	for i in TRACKS.size():
		var path := "res://sounds/shift/night%d.ogg" % theme
		mix.set_sync_stream(i, load(path) if i == 0 and ResourceLoader.exists(path) else effect(TRACKS[i]))
		mix.set_sync_stream_volume(i, FLOOR_DB)
	stream = mix
	play()


func _exit_tree() -> void:
	stop()


static func effect(id: String) -> AudioStream:
	if not _sounds.has(id):
		_sounds[id] = load("res://sounds/shift/%s.ogg" % id)
	return _sounds[id]


func underground(main: Main, dialogue: bool) -> void:
	var p := main.player
	var fear := clampf(Game.fear / Achievements.fear_max(), 0, 1)
	var below := p.position.y < Level.FLOOR_Y + 5.0
	var danger := main.stalker.is_chasing() or main.collapsing
	var chase := -9.0 if danger else lerpf(FLOOR_DB, -21.0, smoothstep(0.52, 1.0, fear))
	target = Vector3(-19 if below else -12, -14 if below else -29, chase)
	if main._in_lower:
		target.x = -20
		target.y = -10
	if danger:
		target.x = FLOOR_DB
		_chase_tail = 1.75
	elif _chase_tail > 0:
		# При потере цели дайте погоне затихнуть, прежде чем вернётся основная тема.
		target.x = lerpf(target.x, FLOOR_DB, _chase_tail / 1.75)
		target.z = maxf(target.z, lerpf(-43.0,-11.0,_chase_tail / 1.75))
	_search_db = FLOOR_DB
	if main.stalker.mode == "hunt" and not danger:
		var distance := main.stalker.global_position.distance_to(p.global_position)
		_search_db = lerpf(-13,-41,smoothstep(4.0,31.0,distance))
		target.x = -34.0
	if dialogue or p.listening or p.hiding:
		_duck = 0.45
	if main.story_quiet() or main.ambience.is_silent() or main.stalker._listen > 0:
		_chase_tail = 0.0
		_search_db = FLOOR_DB
		target = Vector3.ONE * FLOOR_DB
	elif Game.ended:
		_chase_tail = 0.0
		_search_db = FLOOR_DB
		target = Vector3(-11, -33, FLOOR_DB)


func archive(place: int, voice: bool, waiting: bool, wake: float, ending: String) -> void:
	_search_db = FLOOR_DB
	match place:
		0, 1: target = Vector3(-23, -15, FLOOR_DB)
		2: target = Vector3(-32, -15, lerpf(-55.0, -11.0, wake))
		3: target = Vector3(FLOOR_DB, -19, -20)
		4: target = Vector3(-12, -24, FLOOR_DB)
		5: target = Vector3(-16, -24, FLOOR_DB)
		6: target = Vector3(-18, -16, FLOOR_DB)
		7: target = Vector3(-14, -25, -18)
		8: target = Vector3(-19, -13, FLOOR_DB)
		9: target = Vector3(FLOOR_DB, -31, FLOOR_DB)
	if waiting:
		target = Vector3.ONE * FLOOR_DB
	if not ending.is_empty():
		target = Vector3(-9, FLOOR_DB, FLOOR_DB) if ending in ["home", "released"] else Vector3(FLOOR_DB, -9, -17)
	if voice:
		_duck = 0.35


func _process(delta: float) -> void:
	_chase_tail = maxf(0.0,_chase_tail-delta)
	_duck = maxf(0, _duck - delta)
	for i in TRACKS.size():
		var db := target[i] if i < 3 else _search_db
		var gain := db_to_linear(db)
		var rate := (3.4 if i == 2 else 1.3) if gain > _level[i] else (14.0 if db == FLOOR_DB else 3.2)
		_level[i] = lerpf(_level[i], gain, 1.0 - exp(-delta * rate))
		mix.set_sync_stream_volume(i, maxf(FLOOR_DB, linear_to_db(_level[i])))
	volume_db = move_toward(volume_db, -14.0 if _duck > 0 else 0.0, delta * (94 if _duck > 0 else 12))
