extends RefCounted
## Мелкий мусор сдвигается от ботинка вдоль стены. Без физических тел
## и покадрового обхода сети. Координаты level.net совпадают с мировыми.
const CELL := 2.0
const REACH := .74
var _bins := {}


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


func clear() -> void:
	_bins.clear()


func register(item: MeshInstance3D, at: Vector3, direction: Vector3, paper: bool) -> void:
	var cell := _cell(at)
	if not _bins.has(cell):
		_bins[cell] = []
	_bins[cell].append([item, at, direction, paper])


func step(at: Vector3, velocity: Vector3, crouching: bool) -> bool:
	var speed := Vector2(velocity.x,velocity.z).length()
	if speed < .2:
		return false
	var foot := at + Vector3(velocity.x,0,velocity.z) * (.2 / speed)
	var a := _cell(foot - Vector3.ONE * REACH)
	var b := _cell(foot + Vector3.ONE * REACH)
	var nearest := REACH * REACH
	var found: Array
	var slot := -1
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var cell := Vector2i(x,z)
			if not _bins.has(cell):
				continue
			var items: Array = _bins[cell]
			for i in items.size():
				var dist := foot.distance_squared_to(items[i][1])
				if dist < nearest:
					nearest = dist
					found = items
					slot = i
	if slot < 0:
		return false
	# Один сдвиг за смену, иначе повторными шагами можно загнать банку в стену.
	var entry: Array = found.pop_at(slot)
	var item: MeshInstance3D = entry[0]
	var origin: Vector3 = entry[1]
	var axis: Vector3 = entry[2]
	var paper: bool = entry[3]
	var sign_along := -1.0 if velocity.dot(axis) < 0.0 else 1.0
	var force := clampf(speed / Player.RUN_SPEED, .23, 1)
	var travel := axis * sign_along * force * (.19 if paper else .43)
	var original := item.transform
	var time := .47 if paper else .34
	var tween := item.create_tween()
	tween.tween_method(func(t: float):
		var u := t * (2.0 - t)
		var arc := sin(t * PI) if paper else absf(sin(t * TAU)) * (1.0 - t)
		var hop := arc * force * (.064 if paper else .11)
		var spin := Basis(Vector3.UP, sign_along * u * (.55 if paper else 2.1))
		var pivot := origin + Vector3.UP * .003
		item.transform = Transform3D(spin, pivot + travel*u + Vector3.UP*hop - spin*pivot) * original
	,0.0,1.0,time)
	# За обнаружение отвечает обычный шаг с учётом тихой обуви.
	Game.play_at(Sfx.paper() if paper else Sfx.clank(), origin, -24.0 if crouching else (-13.0 if paper else -17.0))
	return true
