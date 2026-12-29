class_name Ambience
extends Node
## Непрерывный фон и отдельные звуки на шине «Гул подземелья».
## Капля и грохот делят один промежуток тишины и не заглушают реплики.
var player: Player  # В главном меню звучит только фон.
var level: Level
var _drone: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _drips: AudioStreamPlayer
var _distant := AudioStreamPlayer3D.new()
var _upstairs := AudioStreamPlayer.new()
var _next := 6.0
var _drop := 5.0
var _gap := 0.0
var _silence := 0.0
var _last := -1
var _side := 1.0
var _focus := 0.0
var _mix := 0.0


func _ready() -> void:
	_drone = _loop(Sfx.drone(), -14.0)
	_wind = _loop(Sfx.wind(), -24.0)
	_drips = _loop(Sfx.drips(), -60.0)
	add_child(_distant)
	_distant.bus = "Ambience"
	add_child(_upstairs)
	_upstairs.bus = "Ambience"
	_next = randf_range(6.0, 12.0)


func _loop(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.bus = "Ambience"
	add_child(p)
	p.play()
	return p


func silence(seconds: float) -> void:
	_upstairs.stop()
	_distant.stop()
	if seconds <= 0:
		_silence = 0.0
		_focus = 0.0
		_next = randf_range(7.0, 15.0)
		_drop = 5.0
		_gap = 0.0
		return
	_silence = maxf(_silence,seconds)
	_gap = maxf(_gap,2.4)


func is_silent() -> bool:
	return _silence > 0.0


func leave_space(dialogue: bool, danger: bool) -> void:
	if dialogue or player.listening or player.hiding:
		_focus = .55
	if dialogue or danger or player.listening or player.hiding or player.climbing:
		_gap = maxf(_gap,2.4)


func _process(delta: float) -> void:
	if _silence > 0.0:
		_silence -= delta
		for p in [_drone, _wind, _drips]:
			(p as AudioStreamPlayer).volume_db = move_toward(p.volume_db, -80.0, delta * 80.0)
		return
	var below := player != null and player.global_position.y < Level.FLOOR_Y + 5.0
	var climbing := player != null and player.climbing
	_focus = maxf(0,_focus-delta)
	_mix = move_toward(_mix, -9.0 if _focus > 0 else 0.0, delta * (52 if _focus > 0 else 6))
	var drone := -14.0 if below or player == null else -22.0
	var wind := -11.0 if climbing else (-20.0 if below else -30.0)
	_fade(_drone, drone + _mix, delta)
	_fade(_wind, wind + _mix, delta)
	_fade(_drips, (-14.0 if below else -60.0) + _mix, delta)
	if _focus > 0 and _upstairs.playing:
		_upstairs.volume_db = move_toward(_upstairs.volume_db,-42,delta*70)
	if _focus > 0 and _distant.playing:
		_distant.volume_db = move_toward(_distant.volume_db,-42,delta*70)
	_gap = maxf(0,_gap-delta)
	_next -= delta
	if below:
		_drop -= delta
	if _gap > 0 or _distant.playing or _upstairs.playing or climbing:
		return
	if _next <= 0.0:
		_next = randf_range(13.0, 24.0) if below else randf_range(20.0, 32.0)
		_gap = 4.0
		_one_shot(below)
	elif below and _drop <= 0.0:
		_drop = randf_range(6.0, 13.0)
		_gap = 2.8
		_place_sound(Sfx.drip(), -6.0, true)


func _fade(p: AudioStreamPlayer, target: float, delta: float) -> void:
	# После полной тишины слои выходят из −80 дБ вместе, с разным уровнем.
	var rate := 8.0 if _focus > 0 and p.volume_db > target else 3.2
	p.volume_db = lerpf(p.volume_db, target, 1.0 - exp(-delta * rate))


func _one_shot(below: bool) -> void:
	if not below:
		_upstairs.stream = Sfx.groan()
		_upstairs.volume_db = -20.0
		_upstairs.pitch_scale = randf_range(.8, 1.1)
		_upstairs.play()
		return
	# Следующий далёкий звук всегда другой.
	_last = (_last + randi_range(1,3)) % 4 if _last >= 0 else randi_range(0,3)
	var sounds := [Sfx.groan(), Sfx.clank(), Sfx.creak(), Sfx.rumble()]
	_place_sound(sounds[_last], [0.0, -6.0, -4.0, -10.0][_last], false)


func _place_sound(stream: AudioStream, db: float, drop: bool) -> void:
	var at := player.global_position
	var axis := level.axis_at(at) if level else player.forward_flat()
	var side := axis.cross(Vector3.UP)
	_side *= -1.0
	var distance := randf_range(2,7) if drop else randf_range(14,26)
	var offset := axis * distance * _side + side * randf_range(-1.3,1.3)
	_distant.global_position = at + offset + Vector3.UP * (2.5 if drop else 1.5)
	_distant.stream = stream
	_distant.unit_size = 6.0 if drop else 10.0
	_distant.volume_db = db
	_distant.pitch_scale = randf_range(.92,1.06) if drop else randf_range(.75,1.05)
	_distant.play()
