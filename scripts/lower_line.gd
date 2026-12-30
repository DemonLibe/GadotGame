class_name LowerLine
extends Node3D
## Старая «Пролетарская» — дореволюционная линия рядом с тоннелем. Вход — пролом в правой стене тоннеля у ПК 2,
## за ним короткий кирпичный ход. Каждую смену она собирается заново: от входа по сетке клеток прорастают кирпичные
## коридоры с развилками и петлями; в тупиках — залы с колоннами, в самой дальней точке — старая платформа.
## Отдаёт существам навигацию (is_walkable, next_waypoint, axis_at), а карте — обойдённые клетки.

const Y := Level.FLOOR_Y      # пол старой линии — вровень с тоннелем
const CELL := 6.0             # клетка сетки
const W := 3.0                # ширина коридора
const H := 3.0                # высота коридора
const HALL_H := 3.8           # высота зала
const WALL := 0.4
const COLS := 24
const ROWS := 26
## Угол сетки: клетка (c, r) — от ORIGIN на c клеток по +X (прочь от тоннеля) и на r клеток по -Z (вглубь).
## Сетка лежит справа от тоннеля у пролома; генератор сети не пускает туда ни комнат, ни штолен.
const ENTRY := Vector2i(0, 8)  # вход — клетка у тоннеля, с запада в неё ведёт ход от пролома
const PASS_X0 := 2.85          # ход от пролома начинается у края пола тоннеля…
static var ORIGIN := Vector3(9.0, Y, -83.0)
static var BREACH_Z := -110.0  # пролом в тоннеле — напротив входа (center(ENTRY).z)
static var MOUTH := Vector3(Level.TUN_CX + 1.0, Y, BREACH_Z)  # …а это точка в тоннеле прямо перед проломом


## Поставить сетку к пролому (сеть тоннелей пересобирается каждую смену).
static func place(breach_z: float) -> void:
	BREACH_Z = breach_z
	ORIGIN = Vector3(9.0, Y, breach_z + (ENTRY.y + 0.5) * CELL)
	MOUTH = Vector3(Level.TUN_CX + 1.0, Y, breach_z)


## Прямоугольник сетки в плане (x, z).
static func footprint() -> Rect2:
	return Rect2(ORIGIN.x, ORIGIN.z - ROWS * CELL, COLS * CELL, ROWS * CELL)


const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const HALL_KINDS := ["hall", "platform"]
const PATH_CACHE_SIZE := 16

## Клетки: Vector2i → {links: Array[Vector2i], kind: "entry"/"corridor"/"hall"/"platform", dist: int}.
var cells := {}
var goal := ENTRY              # старая платформа — самая дальняя клетка
var visited := {}              # обойдённые клетки (для карты)
var locked := {}               # служебки за решёткой: клетка → номер (ни существ, ни ключа внутри)
var rng := RandomNumberGenerator.new()
var _m := {}                   # материалы
var _boxes := {}               # кеш BoxMesh по размеру
var _st := {}                  # ключ материала → SurfaceTool текущей клетки
var _body: StaticBody3D
var _walls := Geo.Occlusion.new()
var _known_tree := {}  # обратный маршрут только через открытые на карте клетки
var _path_trees := {}          # исходная клетка → предшественники в обходе в ширину
var rail_route: Array[Vector2i] = []
var _rail_index := {}
var _recorders := {}
var _portable_lamps: Array[Node3D] = []


func _materials() -> void:
	if not _m.is_empty():
		return
	# Кладка из набора ассетов: красный кирпич в коридорах, замшелый — в залах, закопчённый свод, земляной пол.
	_m["brick"] = ProcTex.bricks()
	_m["brick_hall"] = ProcTex.kit("brick_moss", ProcTex.BRICK_TINT) if ProcTex._kit_ok("brick_moss") else _m["brick"]
	_m["floor"] = ProcTex.kit("dirt_floor", Color(0.8, 0.78, 0.75)) if ProcTex._kit_ok("dirt_floor") else ProcTex.concrete(Color(0.26, 0.24, 0.22), 0.5)
	_m["ceiling"] = ProcTex.kit("brick_soot", Color(0.8, 0.76, 0.72)) if ProcTex._kit_ok("brick_soot") else _m["brick"]
	_m["stone"] = ProcTex.granite()
	_m["rust"] = ProcTex.kit("rust_metal", Color("bd997d"))
	_m["iron"] = ProcTex.kit("cast_iron")
	_m["wood"] = ProcTex.kit("wood", Color("937d70"))
	_m["wire"] = ProcTex.flat(Color("232729"), .53, .24)


# --- Генерация ----------------------------------------------------------------

## Собрать линию заново: size — сколько клеток прорастёт.
func generate(seed_value: int, size: int) -> void:
	_materials()
	clear()
	rng.seed = seed_value
	_grow(clampi(size, 8, COLS * ROWS - 6))
	_add_nooks(0.2)
	_add_loops(0.08)
	_measure()
	_mark_rooms()
	rail_route = _path(ENTRY,goal)
	for i in rail_route.size():
		_rail_index[rail_route[i]] = i
	if rail_route.size() >= 6:
		for i in 3:
			_recorders[rail_route[[1,rail_route.size()/2,rail_route.size()-3][i]]] = i
	for c in cells:
		_build_cell(c)
	_build_passage()
	_walls.bake(self)


## Ход от пролома в тоннеле до входной клетки.
func _build_passage() -> void:
	var root := Node3D.new()
	add_child(root)
	var body := StaticBody3D.new()
	root.add_child(body)
	var length := ORIGIN.x - PASS_X0
	var mid := Vector3(PASS_X0 + length / 2.0, Y, BREACH_Z)
	var parts := [
		[mid + Vector3(0, -0.15, 0), Vector3(length, 0.3, W), "floor"],
		[mid + Vector3(0, H + 0.15, 0), Vector3(length, 0.3, W), "ceiling"],
		[mid + Vector3(0, H / 2.0, W / 2.0 + WALL / 2.0), Vector3(length, H, WALL), "brick"],
		[mid + Vector3(0, H / 2.0, -W / 2.0 - WALL / 2.0), Vector3(length, H, WALL), "brick"],
	]
	for part in parts:
		Geo.box(root, part[0], part[1], _m[part[2]], false)
		Geo.collider_box(body, part[1], part[0])
		_walls.slab(part[0], part[1])
	# Осыпь у пролома.
	for i in 6:
		var b := Geo.box(root, Vector3(PASS_X0 + rng.randf_range(0.3, 2.0), Y + 0.08, BREACH_Z + rng.randf_range(-1.1, 1.1)), Vector3(0.28, 0.13, 0.14), _m["brick"], false)
		b.rotation = Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.4)


## Разобрать линию (в смены, когда люк завален).
func clear() -> void:
	for c in get_children():
		c.queue_free()
	cells.clear()
	rail_route.clear()
	_rail_index.clear()
	_recorders.clear()
	visited.clear()
	locked.clear()
	_path_trees.clear()
	_known_tree.clear()
	_portable_lamps.clear()
	goal = ENTRY


func set_lamps_powered(on: bool) -> void:
	for lamp in _portable_lamps:
		lamp.visible = on


## «Растущее дерево»: чаще продолжаем последний коридор (длинные проходы), иногда ветвимся от старых клеток.
func _grow(size: int) -> void:
	cells[ENTRY] = {"links": [], "kind": "entry", "dist": 0}
	var active: Array[Vector2i] = [ENTRY]
	while cells.size() < size and not active.is_empty():
		var i := active.size() - 1 if rng.randf() < 0.7 else rng.randi_range(0, active.size() - 1)
		var c: Vector2i = active[i]
		var opts: Array[Vector2i] = []
		for d in DIRS:
			var n: Vector2i = c + d
			if _inside(n) and not cells.has(n):
				opts.append(n)
		if opts.is_empty():
			active.remove_at(i)
			continue
		var n: Vector2i = opts[rng.randi_range(0, opts.size() - 1)]
		# Прямо — чаще, чем вбок: коридоры тянутся, а не вьются в каждой клетке.
		var links: Array = cells[c]["links"]
		if not links.is_empty() and rng.randf() < 0.55:
			var straight: Vector2i = c + (c - (links[0] as Vector2i))
			if opts.has(straight):
				n = straight
		cells[n] = {"links": [c], "kind": "corridor", "dist": 0}
		links.append(n)
		active.append(n)


## Закоулки: короткие тупики в одну клетку сбоку от коридора.
func _add_nooks(chance: float) -> void:
	for c in cells.keys():
		var links: Array = cells[c]["links"]
		if c == ENTRY or links.size() != 2 or rng.randf() >= chance:
			continue
		var opts: Array[Vector2i] = []
		for d in DIRS:
			var n: Vector2i = c + d
			if _inside(n) and not cells.has(n):
				opts.append(n)
		if opts.is_empty():
			continue
		var n: Vector2i = opts[rng.randi_range(0, opts.size() - 1)]
		cells[n] = {"links": [c], "kind": "corridor", "dist": 0}
		links.append(n)


## Немного петель: чтобы от погони можно было уйти кругом.
func _add_loops(chance: float) -> void:
	for c in cells:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var n: Vector2i = c + d
			if cells.has(n) and not (cells[c]["links"] as Array).has(n) and rng.randf() < chance:
				cells[c]["links"].append(n)
				cells[n]["links"].append(c)


## Расстояние от входа (в клетках) — по нему ставится платформа и растёт опасность.
func _measure() -> void:
	var queue: Array[Vector2i] = [ENTRY]
	var seen := {ENTRY: true}
	cells[ENTRY]["dist"] = 0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for n in cells[c]["links"]:
			if not seen.has(n):
				seen[n] = true
				cells[n]["dist"] = int(cells[c]["dist"]) + 1
				queue.append(n)
				if int(cells[n]["dist"]) > int(cells[goal]["dist"]):
					goal = n


func _mark_rooms() -> void:
	cells[goal]["kind"] = "platform"
	var halls := 0
	for c in cells:
		var cell: Dictionary = cells[c]
		if cell["kind"] == "corridor" and (cell["links"] as Array).size() == 1 and int(cell["dist"]) >= 3 and halls < 20 and rng.randf() < 0.5:
			cell["kind"] = "hall"
			halls += 1


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS


# --- Геометрия ----------------------------------------------------------------

func center(c: Vector2i) -> Vector3:
	return ORIGIN + Vector3((c.x + 0.5) * CELL, 0.0, -(c.y + 0.5) * CELL)


static func dir_world(d: Vector2i) -> Vector3:
	return Vector3(d.x, 0.0, -d.y)


## Клетка собирается в один меш на материал (лампы в браузерном рендере считаются на меш).
func _build_cell(c: Vector2i) -> void:
	var cell: Dictionary = cells[c]
	var root := Node3D.new()
	root.position = center(c)
	add_child(root)
	_body = StaticBody3D.new()
	root.add_child(_body)
	_st.clear()
	if HALL_KINDS.has(cell["kind"]):
		_build_hall(c, root)
	else:
		_build_corridor(c, root)
	_works(c,root)
	for key in _st:
		var mi := MeshInstance3D.new()
		mi.mesh = (_st[key] as SurfaceTool).commit()
		mi.material_override = _m[key]
		root.add_child(mi)
	# Арки на границах клеток — по одной на ребро.
	for d in [Vector2i(1, 0), Vector2i(0, 1)]:
		if (cell["links"] as Array).has(c + d):
			var dw := dir_world(d)
			var across := Vector3(abs(dw.z), 0.0, abs(dw.x))
			Geo.box(root, dw * (CELL / 2.0) + Vector3(0, H - 0.18, 0), across * (W + 2 * WALL) + Vector3(0, 0.36, 0) + dw.abs() * 0.4, _m["brick"], false)
	_decorate(c, root)


func _build_corridor(c: Vector2i, root: Node3D) -> void:
	var links: Array = (cells[c]["links"] as Array).duplicate()
	if c == ENTRY:
		links.append(ENTRY + Vector2i(-1, 0))  # проём к ходу от пролома
	var arm := (CELL - W) / 2.0
	_box("floor", Vector3(0, -0.15, 0), Vector3(W, 0.3, W))
	_box("ceiling", Vector3(0, H + 0.15, 0), Vector3(W, 0.3, W))
	for d in DIRS:
		var dw := dir_world(d)
		var perp := Vector3(dw.z, 0.0, dw.x).abs()
		if links.has(c + d):
			var mid := dw * (W / 2.0 + arm / 2.0)
			var along := dw.abs() * arm
			_box("floor", mid + Vector3(0, -0.15, 0), along + perp * W + Vector3(0, 0.3, 0))
			_box("ceiling", mid + Vector3(0, H + 0.15, 0), along + perp * W + Vector3(0, 0.3, 0))
			for s in [-1.0, 1.0]:
				_box("brick", mid + perp * s * (W / 2.0 + WALL / 2.0) + Vector3(0, H / 2.0, 0), along + perp * WALL + Vector3(0, H, 0))
		else:
			_box("brick", dw * (W / 2.0 + WALL / 2.0) + Vector3(0, H / 2.0, 0), dw.abs() * WALL + perp * (W + 2 * WALL) + Vector3(0, H, 0))


func _build_hall(c: Vector2i, root: Node3D) -> void:
	var links: Array = cells[c]["links"]
	var inner := CELL - 2 * WALL
	_box("stone" if cells[c]["kind"] == "platform" else "floor", Vector3(0, -0.15, 0), Vector3(CELL, 0.3, CELL))
	_box("ceiling", Vector3(0, HALL_H + 0.15, 0), Vector3(CELL, 0.3, CELL))
	for d in DIRS:
		var dw := dir_world(d)
		var perp := Vector3(dw.z, 0.0, dw.x).abs()
		var at := dw * (CELL / 2.0 - WALL / 2.0)
		if links.has(c + d):
			# Проём шириной с коридор, над ним — перемычка до высоты зала.
			var side := (CELL - W) / 2.0
			for s in [-1.0, 1.0]:
				_box("brick_hall", at + perp * s * (W / 2.0 + side / 2.0) + Vector3(0, HALL_H / 2.0, 0), dw.abs() * WALL + perp * side + Vector3(0, HALL_H, 0))
			_box("brick_hall", at + Vector3(0, (H + HALL_H) / 2.0, 0), dw.abs() * WALL + perp * W + Vector3(0, HALL_H - H, 0))
		else:
			_box("brick_hall", at + Vector3(0, HALL_H / 2.0, 0), dw.abs() * WALL + perp * CELL + Vector3(0, HALL_H, 0))
	# Колонны по углам зала.
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_box("brick", Vector3(x * inner * 0.3, HALL_H / 2.0, z * inner * 0.3), Vector3(0.45, HALL_H, 0.45))


## Коробка в меш клетки (и в её коллизию, если нужно).
func _box(key: String, pos: Vector3, size: Vector3, collide := true, basis := Basis.IDENTITY) -> void:
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	var skey := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	if not _boxes.has(skey):
		var bm := BoxMesh.new()
		bm.size = size
		_boxes[skey] = bm
	(_st[key] as SurfaceTool).append_from(_boxes[skey], 0, Transform3D(basis, pos))
	if collide:
		Geo.collider_box(_body, size, pos)
		if size.y >= H and (size.x >= 1.0 or size.z >= 1.0):
			_walls.slab(_body.get_parent().position + pos, size)


## Железные рамы в проёмах. На главной ветке шпалы и рельсы образуют
## непрерывную колею. Геометрия входит в общие меши клетки, без коллизий у ног.
func _works(c: Vector2i, root: Node3D) -> void:
	if HALL_KINDS.has(cells[c]["kind"]):
		if c == goal:
			_track(dir_world(rail_route[-2]-c)*3, Vector3.ZERO)
		return
	for d in [Vector2i.RIGHT,Vector2i.UP]:
		if c + d not in cells[c]["links"]:
			continue
		var forward := dir_world(d)
		var side := Vector3(-forward.z,0,forward.x)
		var mid := forward * 2.77
		for sign_side in [-1,1]:
			var foot: Vector3 = mid + side * 1.423 * sign_side
			_box("rust",foot + Vector3.UP*1.31,Vector3(.125,2.62,.125),false)
			_box("rust",foot + Vector3.UP*.14,Vector3(.211,.28,.211),false)
			_box("rust",foot - side*.206*sign_side + Vector3.UP*2.35,Vector3(.097,.72,.097),false,Basis(forward,-sign_side*PI/4))
		_box("rust",mid + Vector3.UP*2.57,side.abs()*2.9+Vector3(.13,.135,.13),false)
	# Старая проводка идёт и в тупики, колея — только к платформе.
	for n in cells[c]["links"]:
		var way := dir_world(n-c)
		var cable_side := Vector3(absf(way.z),0,absf(way.x))
		for j in 2:
			var anchor: Vector3 = way*2.25 + cable_side*(1.396-.10*j) + Vector3.UP*(2.14-.11*j)
			_box("wire",anchor,way.abs()*1.46+Vector3(.058,.058,.058),false)
		_box("rust",way*2.15 + cable_side*1.369 + Vector3.UP*1.957,cable_side.abs()*.23 + Vector3(.055,.058,.055),false)
	if not _rail_index.has(c):
		return
	var i: int = _rail_index[c]
	var back := Vector3.LEFT if i == 0 else dir_world(rail_route[i-1]-c)
	var ahead := dir_world(rail_route[i+1]-c)
	if back == -ahead:
		_track(back*3,ahead*3)
	else:
		# Четверть окружности между двумя прямыми. Ширина колеи неизменна в поворотах.
		_track(back*3,back*1.55)
		_track(ahead*1.55,ahead*3)
		var pivot := (back+ahead)*1.55
		var axis := back.cross(ahead)
		var prev := back*1.55
		for j in range(1,7):
			var next := pivot - ahead.rotated(axis,-PI*j/12.0)*1.55
			_track(prev,next,j%2==0,1.55,axis.y)
			prev = next
	if _recorders.has(c):
		var recorder := preload("res://scripts/props/old_recorder.gd").new()
		recorder.index = _recorders[c]
		var side := Vector3(-ahead.z,0,ahead.x)
		recorder.transform = Transform3D(Basis.looking_at(side), ahead*2.08 + side*1.488 + Vector3.UP*1.42)
		root.add_child(recorder)


func _track(a: Vector3, b: Vector3, sleepers := true, radius := 0.0, turn := 0.0) -> void:
	var basis := Basis.looking_at(b-a)
	var length := a.distance_to(b)
	var mid := (a+b)*.5
	for side in [-1,1]:
		var at: Vector3 = mid + basis.x*.387*side
		# На дуге внешний рельс длиннее. Стыки остаются закрыты на обоих поворотах.
		var span: float = length if radius == 0 else length*(1.0-.387*side*turn/radius)
		_box("iron", at + Vector3.UP*.041, Vector3(.065,.067,span+.022),false,basis)
	if sleepers:
		var count := maxi(1,roundi(length/.76))
		for j in count:
			_box("wood",a.lerp(b,(j+.5)/count),Vector3(1.31,.048,.162),false,basis)


## Мелочи: лампы, мусор, лужи, таблички.
func _decorate(c: Vector2i, root: Node3D) -> void:
	var kind: String = cells[c]["kind"]
	var lamp := kind == "platform" or kind == "entry" or rng.randf() < 0.16
	lamp = lamp or _recorders.has(c) or (_rail_index.has(c) and int(_rail_index[c]) % 5 == 0)
	if lamp:
		var l := OmniLight3D.new()
		l.position = Vector3(0, (HALL_H if HALL_KINDS.has(kind) else H) - 0.4, 0)
		l.light_color = Color(1.0, 0.62, 0.32)
		l.light_energy = 1.05 if _rail_index.has(c) else .7
		if _recorders.has(c):
			l.light_color = Color("99dfcd")
			l.light_energy = 1.48
		l.omni_range = 7.0
		l.shadow_enabled = false
		l.add_to_group("fear_light")
		l.add_to_group("cull_light")
		root.add_child(l)
		# Переноски от генератора: кабель протянут через пролом. Нет тока — в старой линии темно.
		var bulb := Geo.sphere(root, l.position + Vector3(0, 0.15, 0), 0.07, ProcTex.emissive(l.light_color, 2.0))
		var lamp_node := Node3D.new()
		root.add_child(lamp_node)
		l.reparent(lamp_node, false)
		bulb.reparent(lamp_node, false)
		_portable_lamps.append(lamp_node)
	_props(c, kind, root)
	if kind == "platform":
		# Старая платформа. Каменная арка обрамляет дверь с той же стороны, что и на карте.
		var frame := wall_mount(c, 0.0)
		if frame.origin != Vector3.ZERO:
			frame.origin -= center(c)
			var arch := ExtModels.fixture(root, "old_arch", frame.origin + frame.basis.z * 0.19, frame.basis.get_euler().y)
			Geo.box(arch, Vector3(0, 2.52, 0), Vector3(1.45, 0.48, 0.09), ProcTex.flat(Color(0.135, 0.16, 0.15)), false)
			var old_sign := Geo.label(arch, Vector3(0, 2.52, 0.052), tr("СТ. ПРОЛЕТАРСКАЯ\n1913"), 0, 49, Color(0.85, 0.8, 0.65), true, 0.0038)
			old_sign.font = HudWidgets.oswald(600)
			Geo.fit_label(old_sign, 1.33)
			Geo.box(arch, Vector3(0, 0.007, 1.0), Vector3(2.7, 0.014, 0.16), ProcTex.flat(Color(0.6, 0.5, 0.12), 0.7), false)


## Модели из набора ассетов: в залах — остов дрезины и бочки, в коридорах — стрелочные рычаги, бочки, лужи.
## Всё у стен, чтобы не мешать проходу.
func _props(c: Vector2i, kind: String, root: Node3D) -> void:
	if not ResourceLoader.exists(ProcTex.KIT + "models/06_old_line/wooden_barrel.glb"):
		return
	var links: Array = cells[c]["links"]
	var dead: Array[Vector3] = []  # глухие стены (направления)
	for d in DIRS:
		if not links.has(c + d) and not (c == ENTRY and d == Vector2i(-1, 0)):
			dead.append(dir_world(d))
	if HALL_KINDS.has(kind):
		if kind == "hall" and not dead.is_empty() and rng.randf() < 0.6:
			var w: Vector3 = dead[rng.randi_range(0, dead.size() - 1)]
			ProcTex.kit_model(root, "06_old_line/handcar_wreck", w * 1.85, atan2(w.z, -w.x) + rng.randf_range(-0.2, 0.2))
		var first := rng.randi_range(0, 3)
		for i in rng.randi_range(1, 2):
			var index := (first + i) % 4
			var corner := Vector3(2.05 if index % 2 else -2.05, 0.0, 2.05 if index < 2 else -2.05)
			# В торцевом зале освободить подходы к рычагу и двери.
			if kind == "platform" and not dead.is_empty() and corner.dot(dead[0]) > 0.0:
				continue
			ProcTex.kit_model(root, "06_old_line/wooden_barrel", corner, rng.randf() * TAU)
		if kind == "platform":
			var w2: Vector3 = dead[0] if not dead.is_empty() else Vector3.RIGHT
			var side := Vector3(w2.z, 0.0, -w2.x)
			ProcTex.kit_model(root, "06_old_line/switch_lever", w2 * 1.93 + side * 1.52, atan2(-w2.x, -w2.z))
		return
	if dead.is_empty():
		return
	var w: Vector3 = dead[rng.randi_range(0, dead.size() - 1)]
	# Крошка только вдоль глухой стены, вдали от стрелочного рычага и подбираемых вещей.
	if rng.randf() < 0.44:
		var side := Vector3(w.z, 0.0, -w.x)
		var sign_side := 1.0 if rng.randf() < 0.5 else -1.0
		for i in rng.randi_range(1, 3):
			var along := side * sign_side * (0.53 + 0.31 * i)
			var id: String = ExtModels.RUBBLE[rng.randi_range(0, ExtModels.RUBBLE.size() - 1)]
			ExtModels.trash(root, id, w * (W / 2.0 - 0.23) + along, rng.randf() * TAU, 0.81)
	var roll := rng.randf()
	if roll < 0.12:
		ProcTex.kit_model(root, "06_old_line/switch_lever", w * (W / 2.0 - 0.3), atan2(-w.x, -w.z))
	elif roll < 0.22:
		ProcTex.kit_model(root, "06_old_line/wooden_barrel", w * (W / 2.0 - 0.4), rng.randf() * TAU)
	elif roll < 0.4:
		ProcTex.kit_model(root, "common/puddle_decal", Vector3(rng.randf_range(-0.4, 0.4), 0.01, rng.randf_range(-0.4, 0.4)), rng.randf() * TAU)


# --- Навигация ----------------------------------------------------------------

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - ORIGIN.x) / CELL), floori((ORIGIN.z - p.z) / CELL))


func contains(p: Vector3) -> bool:
	return p.y < Y + 6.0 and p.y > Y - 3.0 and p.x >= ORIGIN.x and p.x <= ORIGIN.x + COLS * CELL \
		and p.z <= ORIGIN.z and p.z >= ORIGIN.z - ROWS * CELL


## В ходе между проломом и входной клеткой (ни тоннель, ни линия).
func in_passage(p: Vector3) -> bool:
	return not cells.is_empty() and p.y < Y + 6.0 and p.y > Y - 3.0 and p.x > PASS_X0 - 0.2 and p.x < ORIGIN.x \
		and absf(p.z - BREACH_Z) < W / 2.0 - 0.3


func is_walkable(p: Vector3) -> bool:
	var c := cell_of(p)
	if not cells.has(c):
		return false
	var l := p - center(c)
	if HALL_KINDS.has(cells[c]["kind"]):
		var m := CELL / 2.0 - WALL - 0.3
		return absf(l.x) < m and absf(l.z) < m
	var half := W / 2.0 - 0.3
	if absf(l.x) < half and absf(l.z) < half:
		return true
	var arms: Array = (cells[c]["links"] as Array).duplicate()
	if c == ENTRY:
		arms.append(ENTRY + Vector2i(-1, 0))  # к ходу от пролома
	for n in arms:
		var dw := dir_world((n as Vector2i) - c)
		var along := l.dot(dw)
		var across := absf(l.dot(Vector3(dw.z, 0.0, dw.x)))
		if along > 0.0 and across < half:
			return true
	return false


## Следующая точка пути: центр своей клетки (если стоишь в боковом рукаве), потом центр следующей по пути.
func next_waypoint(from: Vector3, to: Vector3) -> Vector3:
	var a := cell_of(from)
	var b := cell_of(to)
	if a == b or not cells.has(a) or not cells.has(b):
		return to
	var prev := _path_tree(a, b)
	if not prev.has(b):
		return to
	var step := b
	while prev[step] != a:
		step = prev[step]
	var ca := center(a)
	var next := center(step)
	var dn := (next - ca).normalized()
	var off := from - ca
	off.y = 0.0
	# Сначала к центру своей клетки — только если стоишь в боковом рукаве (иначе срежешь угол стены).
	if off.length() > 0.8 and (absf(off.dot(Vector3(dn.z, 0.0, dn.x))) > 0.6 or off.dot(dn) < -0.5):
		ca.y = from.y
		return ca
	next.y = from.y
	return next


func known_way_back(from: Vector2i) -> Array[Vector2i]:
	if not visited.has(from) or not visited.has(ENTRY):
		return []
	if _known_tree.is_empty():
		_known_tree = {"prev": {ENTRY: ENTRY}, "queue": [ENTRY], "head": 0}
	var prev := _search_paths(_known_tree, from, Vector2i(-1, -1), true)
	return _route(ENTRY, from, prev)


func _path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	if not cells.has(a) or not cells.has(b):
		return []
	return _route(a, b, _path_tree(a, b))


func _route(a: Vector2i, b: Vector2i, prev: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not prev.has(b):
		return out
	var c := b
	while c != a:
		out.append(c)
		c = prev[c]
	out.append(a)
	out.reverse()
	return out


func _path_tree(source: Vector2i, target: Vector2i) -> Dictionary:
	if not _path_trees.has(source):
		if _path_trees.size() >= PATH_CACHE_SIZE:
			_path_trees.erase(_path_trees.keys()[0])
		_path_trees[source] = {"prev": {source: source}, "queue": [source], "head": 0}
	return _search_paths(_path_trees[source], target)


## Продолжить обход с сохранённой позиции до нужной клетки.
func _search_paths(tree: Dictionary, target: Vector2i, blocked_neighbor := Vector2i(-1, -1), only_visited := false) -> Dictionary:
	var prev: Dictionary = tree["prev"]
	var queue: Array = tree["queue"]
	var source: Vector2i = queue[0]
	var head: int = tree["head"]
	while head < queue.size() and not prev.has(target):
		var cell: Vector2i = queue[head]
		head += 1
		var blocked := blocked_neighbor if cell == source else Vector2i(-1, -1)
		for neighbor in cells[cell]["links"]:
			if neighbor == blocked or prev.has(neighbor) or (only_visited and not visited.has(neighbor)):
				continue
			prev[neighbor] = cell
			queue.append(neighbor)
	tree["head"] = head
	return prev


## Направление прохода в точке: вдоль рукава, в котором стоишь.
func axis_at(p: Vector3) -> Vector3:
	var c := cell_of(p)
	if not cells.has(c):
		return Vector3.FORWARD
	var l := p - center(c)
	var links: Array = cells[c]["links"]
	if absf(l.x) > absf(l.z) and (links.has(c + Vector2i(1, 0)) or links.has(c + Vector2i(-1, 0))):
		return Vector3.RIGHT
	if links.has(c + Vector2i(0, 1)) or links.has(c + Vector2i(0, -1)):
		return Vector3.FORWARD
	return Vector3.RIGHT


## Случайная клетка не ближе min_dist клеток от входа (для существ и находок).
func random_cell(min_dist: int, exclude_goal := true) -> Vector2i:
	var pool: Array[Vector2i] = []
	for c in cells:
		if int(cells[c]["dist"]) >= min_dist and not (exclude_goal and c == goal) and not locked.has(c):
			pool.append(c)
	if pool.is_empty():
		return goal
	return pool[rng.randi_range(0, pool.size() - 1)]


## Сначала занимаем залы Слушателями. В первую ночь внизу оставляем
## противникам четыре клетки друг от друга, в следующие — три.
func patrol_spots(listeners: int, crawlers: int, first_visit: bool) -> Array[Vector2i]:
	var free: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if cells[cell]["dist"] >= 4 and not locked.has(cell) and cell.distance_squared_to(goal) >= 9:
			free.append(cell)
	var posts: Array[Vector2i] = []
	var gap := 4 if first_visit else 3
	var route := _path(ENTRY, goal)
	for i in listeners + crawlers:
		if free.is_empty():
			break
		var spaced := free.filter(func(c):
			for other in posts:
				if other.distance_squared_to(c) < gap * gap:
					return false
			return true)
		var pool := free if spaced.is_empty() else spaced
		if i < listeners:
			var halls := pool.filter(func(c): return cells[c]["kind"] == "hall")
			if not halls.is_empty():
				pool = halls
		elif first_visit and i == listeners:
			# Первый Ползун у развилки, где есть выход в сторону.
			var forks := pool.filter(func(c):
				return cells[c]["links"].size() >= 3 and route.has(c) and cells[c]["dist"] <= route.size() * .5)
			if not forks.is_empty():
				pool = forks
		var pick: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
		posts.append(pick)
		free.erase(pick)
	return posts


## Точка на полу клетки со случайным сдвигом (не в стену).
func floor_spot(c: Vector2i) -> Vector3:
	return center(c) + Vector3(rng.randf_range(-0.9, 0.9), 0.05, rng.randf_range(-0.9, 0.9))


# --- Обвалы -------------------------------------------------------------------

## Есть ли обход, если проход a—b завалит (тогда завал не отрежет ни одну клетку).
func has_detour(a: Vector2i, b: Vector2i) -> bool:
	if not cells.has(a) or not (cells[a]["links"] as Array).has(b):
		return false
	# Обратный переход в a обход в ширину и так пропустит: a уже посещена.
	return _search_paths({"prev": {a: a}, "queue": [a], "head": 0}, b, b).has(b)


func _unlink(a: Vector2i, b: Vector2i) -> void:
	(cells[a]["links"] as Array).erase(b)
	(cells[b]["links"] as Array).erase(a)
	_path_trees.clear()
	_known_tree.clear()


## Середина прохода между соседними клетками (на полу).
func link_point(a: Vector2i, b: Vector2i) -> Vector3:
	return (center(a) + center(b)) / 2.0


## Обвал: проход a—b заваливает кирпичом до свода. Навигация и карта перестают его видеть.
func collapse(a: Vector2i, b: Vector2i) -> void:
	_materials()
	_unlink(a, b)
	var dw := dir_world(b - a)
	var across := Vector3(absf(dw.z), 0.0, absf(dw.x))
	var body := StaticBody3D.new()
	body.position = link_point(a, b)
	add_child(body)
	Geo.collider_box(body, across * W + dw.abs() * 1.2 + Vector3(0, H, 0), Vector3(0, H / 2.0, 0))
	# Сплошная осыпь: ядро до свода и откос понизу в обе стороны, поверх — торчащие куски кирпича.
	Geo.box(body, Vector3(0, H / 2.0, 0), across * (W + 0.1) + dw.abs() * 0.3 + Vector3(0, H, 0), _m["brick"], false)
	for side in [-1.0, 1.0]:
		var slope := Geo.box(body, dw * side * 0.55 + Vector3(0, 0.35, 0), across * (W + 0.1) + dw.abs() * 0.9 + Vector3(0, 0.9, 0), _m["brick"], false)
		slope.rotation = across * side * 0.5
	for i in 44:
		var t := sqrt(float(i) / 44.0)
		var size := Vector3(rng.randf_range(0.35, 0.7), rng.randf_range(0.2, 0.45), rng.randf_range(0.3, 0.6)) * (1.0 - t * 0.4)
		var pos := across * rng.randf_range(-W / 2.0 + 0.2, W / 2.0 - 0.2) + dw * rng.randf_range(0.2, 1.0) * (1.0 - t * 0.6) * (-1.0 if i % 2 == 0 else 1.0) \
			+ Vector3(0, t * H * 0.95, 0)
		var brick := Geo.box(body, pos, size, _m["brick"], false)
		brick.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))


## Место на глухой стене клетки (для надписей мелом): лицом внутрь клетки. Нет глухой стены — пустой Transform.
func wall_mount(c: Vector2i, height := 1.6) -> Transform3D:
	var links: Array = cells[c]["links"]
	var depth := CELL / 2.0 - WALL if HALL_KINDS.has(cells[c]["kind"]) else W / 2.0
	for d in DIRS:
		if not links.has(c + d) and not (c == ENTRY and d == Vector2i(-1, 0)):
			var dw := dir_world(d)
			return Transform3D(Basis.looking_at(dw, Vector3.UP), center(c) + dw * (depth - 0.02) + Vector3(0, height, 0))
	return Transform3D()


## Отметить клетку как обойдённую (карта открывается по мере прохождения).
func visit(p: Vector3) -> void:
	if contains(p):
		var c := cell_of(p)
		if cells.has(c) and not visited.has(c):
			visited[c] = true
			_known_tree.clear()
