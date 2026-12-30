class_name MapView
extends Control
## Бумажная схема линии: открытые сегодня проходы, станция, шахта, комнаты и «вы здесь».

const VIEW_H := 420.0   # сколько метров вглубь видно на листе (сеть длинная — схема едет за обходчиком)
const PAPER := Color(0.86, 0.82, 0.7)
const INK := Color(0.2, 0.17, 0.14)
const PAD := 28.0
const STRIP := 54.0     # справа — вся линия целиком, мелко

var level: Level
var player: Node3D
var limit_z := -1000.0          # дальше по основному тоннелю сегодня не пройти
var open_branches: Array = []   # индексы открытых штолен
var marks: Array = []           # места поручений: [позиция, подпись]
var open_rooms: Array = []      # индексы открытых комнат
var fake := {}                  # штольня, которая есть только на схеме: {z, side, name}
var _view := Rect2()            # видимый кусок мира: x, z (верх листа — z_max)
var _k := 1.0


func _ready() -> void:
	clip_contents = true


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Окно схемы: вокруг обходчика (наверху — у станции), чуть больше видно вперёд, вглубь.
func _fit_view() -> void:
	var area := size - Vector2(PAD * 2 + STRIP, PAD * 2 + 30)
	_k = area.y / VIEW_H
	var span_x := area.x / _k
	var pz := Level.TUN_Z0 - VIEW_H * 0.3
	var px := Level.TUN_CX
	if player and player.global_position.y < Level.FLOOR_Y + 6.0:
		pz = player.global_position.z
		px = player.global_position.x
	var top := minf(pz + VIEW_H * 0.4, 12.0)
	_view = Rect2(px - span_x / 2.0, top - VIEW_H, span_x, VIEW_H)


## [позиция, подпись, необязательный ключ поручения, необязательный узел]
func _show_mark(mark: Array) -> bool:
	if mark.size() < 3:
		return true
	if not Game.has_open_task(mark[2]):
		return false
	if mark.size() < 4:
		return true
	var item = mark[3]
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return false
	if item is TaskDevice:
		return not item.done
	if item is Vent:
		return item.dirty
	if item is FilterCrate:
		return item.filters > 0
	return true


func _to_map(p: Vector2) -> Vector2:
	var x := PAD + (p.x - _view.position.x) * _k
	var y := PAD + 30 + (_view.end.y - p.y) * _k  # глубже — ниже на листе
	return Vector2(x, y)


func _draw() -> void:
	var font := HudWidgets.oswald(500)
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var old := level != null and player != null and level.lower.contains(player.global_position)
	if old:
		_draw_lower(font)
	elif level:
		_draw_line_map(font)
	# Защищаем заголовок и легенду от линий, выходящих за край подвижной схемы.
	draw_rect(Rect2(0,0,size.x,41),PAPER)
	draw_rect(Rect2(0,size.y-29,size.x,29),PAPER)
	draw_rect(Rect2(Vector2(4,4), size-Vector2(8,8)), Color(INK,.7),false,2)
	draw_line(Vector2(16,39),Vector2(size.x-16,39),Color(INK,.5))
	draw_line(Vector2(16,size.y-28),Vector2(size.x-16,size.y-28),Color(INK,.5))
	var title := tr("СТАРАЯ ЛИНИЯ — СВОЯ СХЕМА") if old else tr("СХЕМА ЛИНИИ «ПРОЛЕТАРСКАЯ»")
	draw_string(HudWidgets.oswald(600),Vector2(17,30),title,HORIZONTAL_ALIGNMENT_LEFT,size.x-96,18,INK)
	var caption := tr("Вы — красная стрелка. Золотые точки ведут к пролому.") if old else tr("красный — вы, × — поручение, ? — комната, Г — генераторная")
	draw_string(font,Vector2(16,size.y-11),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-32,13,INK)
	if not old and player:
		var depth := maxi(0,roundi(Level.TUN_Z0-player.global_position.z))
		draw_string(HudWidgets.mono(),Vector2(size.x-92,28),tr("%d м") % depth,HORIZONTAL_ALIGNMENT_RIGHT,72,15,Color("832c19"))


func _draw_line_map(font: Font) -> void:
	_fit_view()
	_draw_strip(font)
	var w := 9.0
	# Станция и шахта.
	var st_a := _to_map(Vector2(-3, -30))
	var st_b := _to_map(Vector2(3, -50))
	draw_rect(Rect2(st_a, st_b - st_a), Color(INK, 0.25))
	draw_rect(Rect2(st_a, st_b - st_a), INK, false, 1.5)
	draw_string(font, st_b + Vector2(6, -6), tr("станция"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	var sh := _to_map(Vector2(Level.SHAFT_X, Level.SHAFT_Z))
	draw_circle(sh, 4.0, INK)
	draw_string(font, sh + Vector2(-58, 4), tr("шахта"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	# Вестибюль, наклонный ход и поперечный путь.
	if Game.day >= Concourse.OPEN_SHIFT and _view.end.y > -30:
		var foyer := _to_map(Vector2(Level.SHAFT_X,-24))
		var rail := _to_map(Vector2(Level.SHAFT_X,0))
		draw_line(sh,rail,Color(INK,0.54),4.0)
		draw_rect(Rect2(foyer-Vector2(7,6),Vector2(14,12)),INK,false,1.5)
		draw_line(rail-Vector2(19,0),rail+Vector2(19,0),INK,4.0)
		draw_string(font,rail+Vector2(25,4),tr("ПУТЬ 02"),HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)
		draw_string(font,foyer+Vector2(13,2),tr("ВЕСТИБЮЛЬ"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,INK)
	# Основной тоннель до сегодняшнего ограждения.
	var end_z := maxf(limit_z, Level.TUN_Z1)
	var a := _to_map(Vector2(Level.TUN_CX, Level.TUN_Z0))
	var b := _to_map(Vector2(Level.TUN_CX, end_z))
	draw_line(a, b, Color(INK, 0.85), w)
	if limit_z > Level.TUN_Z1:
		draw_line(b + Vector2(-10, 0), b + Vector2(10, 0), Color(0.6, 0.1, 0.05), 3.0)
		draw_string(font, b + Vector2(12, 4), tr("закрыто"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.1, 0.05))
	elif limit_z <= Level.TUN_Z1:
		var g := _to_map(Vector2(Level.TUN_CX, Level.GRATE_Z))
		draw_line(g + Vector2(-8, 0), g + Vector2(8, 0), INK, 2.0)
		draw_string(font, g + Vector2(12, 4), tr("решётка"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	# Штольни.
	for i in Level.BRANCHES.size():
		if not open_branches.has(i):
			continue
		var br: Dictionary = Level.BRANCHES[i]
		var o := Level.branch_origin(i)
		var e := o + Level.branch_dir(i) * float(br["length"])
		var pa := _to_map(Vector2(o.x, o.z))
		var pb := _to_map(Vector2(e.x, e.z))
		draw_line(pa, pb, Color(INK, 0.75), w * 0.8)
		draw_string(font, pb + Vector2(-20, 16), str(br["name"]).to_lower(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	# Комнаты.
	for ri in open_rooms:
		var c: Vector3 = level.rooms[ri]["center"]
		var p := _to_map(Vector2(c.x, c.z))
		draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), INK, false, 1.5)
		draw_string(font, p + Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	if not fake.is_empty():
		var fo := Vector2(Level.TUN_CX, float(fake["z"]))
		var fd := Vector2(sin(deg_to_rad(38.0)) * float(fake["side"]), -cos(deg_to_rad(38.0)))
		var fa := _to_map(fo)
		var fb := _to_map(fo + fd * 70.0)
		draw_line(fa, fb, Color(INK, 0.75), w * 0.8)
		draw_string(font, fb + Vector2(-20, 16), str(fake["name"]).to_lower(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	for ri in level.gen_rooms:
		var gc: Vector3 = level.rooms[ri]["center"]
		var gp := _to_map(Vector2(gc.x, gc.z))
		draw_string(font, gp + Vector2(-4, 4), tr("Г"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	# Места поручений — крестик и подпись.
	var labels: Array[Rect2] = []
	var label_font := HudWidgets.oswald(600)
	for m in marks:
		if not _show_mark(m):
			continue
		var mp: Vector3 = m[0]
		if not _view.has_point(Vector2(mp.x, mp.z)):
			continue
		var q := _to_map(Vector2(mp.x, mp.z))
		var red := Color(0.6, 0.1, 0.05)
		draw_line(q + Vector2(-4, -4), q + Vector2(4, 4), red, 2.0)
		draw_line(q + Vector2(-4, 4), q + Vector2(4, -4), red, 2.0)
		var width := label_font.get_string_size(str(m[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var offset := -width - 10.0 if q.x > PAD + width + 10.0 else 10.0
		var label := Rect2(q + Vector2(offset, -10), Vector2(width + 4.0, 20))
		var direction := 20.0 if q.y < size.y / 2.0 else -20.0
		while labels.any(func(r: Rect2): return r.intersects(label)):
			label.position.y += direction
		labels.append(label)
		var edge := label.position.x if offset > 0 else label.end.x
		draw_line(q, Vector2(edge, label.get_center().y), Color(red, 0.65))
		draw_rect(label, Color(PAPER, 0.94))
		draw_string(label_font, label.position + Vector2(2, 15), str(m[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, red)
	# Вы здесь.
	if player and player.global_position.y < Level.FLOOR_Y + 6.0:
		var pp := _to_map(Vector2(player.global_position.x, player.global_position.z))
		var f := -player.global_transform.basis.z
		var dir := Vector2(f.x, -f.z).normalized()
		var side := Vector2(-dir.y, dir.x)
		draw_circle(pp,10,Color(PAPER,.92))
		draw_colored_polygon(PackedVector2Array([pp + dir * 9, pp - dir * 5 + side * 5, pp - dir * 5 - side * 5]), Color(0.75, 0.1, 0.05))
	# Пикеты — по краю основного тоннеля, через каждые 100 м.
	var pk := 4
	while Level.TUN_Z0 - Level.PICKET_STEP * pk > maxf(Level.TUN_Z1, limit_z):
		var q := _to_map(Vector2(Level.TUN_CX, Level.TUN_Z0 - Level.PICKET_STEP * pk))
		if q.y > PAD + 30 and q.y < size.y - PAD:
			draw_line(q + Vector2(5, 0), q + Vector2(11, 0), Color(INK, 0.6), 1.0)
			draw_string(font, q + Vector2(13, 4), tr("ПК %d") % pk, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
		pk += 4


## Справа — линия целиком: основной тоннель, развилки, ограждение, поручения, вы и рамка того, что на листе.
func _draw_strip(font: Font) -> void:
	var x := size.x - PAD - STRIP * 0.5
	var y0 := PAD + 40.0
	var y1 := size.y - PAD - 20.0
	var z_end := Level.TUN_Z1
	var at := func(z: float) -> float:
		return lerpf(y0, y1, clampf((Level.TUN_Z0 - z) / (Level.TUN_Z0 - z_end), 0.0, 1.0))
	draw_rect(Rect2(Vector2(size.x - PAD - STRIP, y0 - 14), Vector2(STRIP, y1 - y0 + 28)), Color(INK, 0.06))
	var open_end := maxf(limit_z, z_end)
	draw_line(Vector2(x, y0), Vector2(x, at.call(open_end)), Color(INK, 0.85), 3.0)
	draw_line(Vector2(x, at.call(open_end)), Vector2(x, y1), Color(INK, 0.25), 1.0)
	for i in Level.BRANCHES.size():
		var br: Dictionary = Level.BRANCHES[i]
		if int(br["parent"]) >= 0:
			continue
		var y: float = at.call(float(br["z"]))
		var dx := 9.0 * float(br["side"])
		draw_line(Vector2(x, y), Vector2(x + dx, y + 5.0), Color(INK, 0.8 if open_branches.has(i) else 0.25), 1.5)
	for ri in level.gen_rooms:
		var y: float = at.call((level.rooms[ri]["center"] as Vector3).z)
		draw_string(font, Vector2(x - 20, y + 4), tr("Г"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, INK)
	var g: float = at.call(Level.GRATE_Z)
	draw_line(Vector2(x - 6, g), Vector2(x + 6, g), INK, 2.0)
	if limit_z > Level.GRATE_Z:
		var l: float = at.call(limit_z)
		draw_line(Vector2(x - 7, l), Vector2(x + 7, l), Color(0.6, 0.1, 0.05), 2.0)
	for m in marks:
		if not _show_mark(m):
			continue
		var my: float = at.call((m[0] as Vector3).z)
		draw_circle(Vector2(x + 12, my), 2.0, Color(0.6, 0.1, 0.05))
	# Рамка листа.
	var vy0: float = at.call(_view.end.y)
	var vy1: float = at.call(_view.position.y)
	draw_rect(Rect2(Vector2(x - 16, vy0), Vector2(32, maxf(vy1 - vy0, 2.0))), Color(INK, 0.5), false, 1.0)
	if player and player.global_position.y < Level.FLOOR_Y + 6.0:
		draw_circle(Vector2(x, at.call(player.global_position.z)), 3.5, Color(0.75, 0.1, 0.05))
	draw_string(font, Vector2(size.x - PAD - STRIP, y0 - 18), tr("вся линия"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, 0.8))


## Старая линия: на схеме только то, где уже прошёл (и ходы из этих клеток — обрывками).
func _draw_lower(font: Font) -> void:
	var lower := level.lower
	var area := size - Vector2(PAD * 2, PAD * 2 + 50)
	var k := minf(area.x / LowerLine.COLS, area.y / LowerLine.ROWS)
	var at := func(c: Vector2i) -> Vector2:
		return Vector2(PAD + (c.x + 0.5) * k, PAD + 40 + (c.y + 0.5) * k)
	var red := Color(0.6, 0.1, 0.05)
	for c in lower.visited:
		var p: Vector2 = at.call(c)
		var kind: String = lower.cells[c]["kind"]
		var r := k * (0.36 if LowerLine.HALL_KINDS.has(kind) else 0.2)
		draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2), Color(INK, 0.85))
		for n in lower.cells[c]["links"]:
			var q: Vector2 = at.call(n)
			var end := q if lower.visited.has(n) else p.lerp(q, 0.4)
			draw_line(p, end, Color(INK, 0.85), k * 0.22)
		if c == LowerLine.ENTRY:
			draw_string(font, p + Vector2(k * 0.3, 4), tr("пролом"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		if c == lower.goal:
			draw_string(font, p + Vector2(k * 0.4, 4), tr("платформа"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, red)
	# Не подсказывать ещё не исследованные повороты и не вести через обвал.
	for c in lower.known_way_back(lower.cell_of(player.global_position)):
		draw_circle(at.call(c), k * 0.145, Color("f6c55e"))
	# В путевом листе указана отметка платформы, но не дорога через лабиринт.
	if Game.day in [3, 4] and not lower.visited.has(lower.goal):
		var destination: Vector2 = at.call(lower.goal)
		draw_arc(destination, k * 0.62, 0, TAU, 20, red, 1.6)
		draw_string(font, destination + Vector2(8, 4), "48", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, red)
	# Служебки: решётка с номером — как только видел её из коридора.
	for c in lower.locked:
		var front: Vector2i = lower.cells[c]["links"][0]
		if lower.visited.has(front):
			var q: Vector2 = (at.call(c) as Vector2).lerp(at.call(front), 0.5)
			draw_line(q - Vector2(k * 0.2, 0).rotated((at.call(c) - at.call(front)).angle() + PI / 2), q + Vector2(k * 0.2, 0).rotated((at.call(c) - at.call(front)).angle() + PI / 2), red, 3.0)
			draw_string(font, q + Vector2(4, -4), tr("С-%d") % int(lower.locked[c]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, red)
	# Вы здесь.
	var pp: Vector2 = at.call(lower.cell_of(player.global_position))
	var f := -player.global_transform.basis.z
	var dir := Vector2(f.x, -f.z).normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_circle(pp,10,Color(PAPER,.92))
	draw_colored_polygon(PackedVector2Array([pp + dir * 9, pp - dir * 5 + side * 5, pp - dir * 5 - side * 5]), red)
