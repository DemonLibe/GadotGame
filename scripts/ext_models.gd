class_name ExtModels
extends RefCounted
## Сторонние модели, присланные для игры: мусор (Trash and Debris), станция и вагон метро (Metro PSX),
## паук-охотник (Huntsman Spider). В наборах все детали лежат в одном файле — отсюда берём нужные по имени.

const TRASH := "res://models/trash/trash.glb"
const METRO := "res://models/metro_psx/metro.glb"
const HUNTSMAN := "res://models/huntsman/huntsman.fbx"
## Длина предмета в метрах. В исходной коллекции у газеты и мешка один масштаб.
const TRASH_SIZE := {
	"Can": 0.115, "Flat": 0.135, "GlassBottle": 0.235, "Glass": 0.27, "Tin": 0.125,
	"Paper": 0.27, "News": 0.37, "News_Stack": 0.295, "Wooden": 0.78, "Brick": 0.23,
	"Concrete": 0.32, "Cinder": 0.34, "Sheet": 0.39, "Rebar": 0.46, "TrashBag": 0.49,
	"CardboardBox": 0.37, "Pills": 0.073,
}
const PAPER := ["News_1", "News_2", "Paper_1", "Paper_2"]
const CANS := ["Can_1_Crushed", "Can_3_Crushed", "Flat_Can_2", "Tin_1", "Tin_3"]
const RUBBLE := ["Brick_1", "Brick_2", "Concrete_Debris_1", "Concrete_Debris_2", "Glass_Shards_1"]
const SCRAP := ["Wooden_Plank_1", "Wooden_Plank_2", "Sheet_Metal_1", "Rebar", "Cinder_Block_1"]

static var _templates := {}


static func ok(path: String) -> bool:
	return ResourceLoader.exists(path)


static func _template(path: String) -> Node:
	if not _templates.has(path):
		_templates[path] = (load(path) as PackedScene).instantiate()
	return _templates[path]


## Шаблоны не входят в дерево сцены, поэтому выгружаем их явно при выходе из игры.
static func clear_templates() -> void:
	for template in _templates.values():
		(template as Node).free()
	_templates.clear()


## Копия детали по имени узла (сетки общие, копия лёгкая).
static func piece(path: String, node_name: String) -> Node3D:
	var src := _template(path).find_child(node_name, false, false) as Node3D
	if src == null:
		return null
	return src.duplicate() as Node3D


## Детали Blender имеют единственную сетку с началом в монтажной точке.
## Разделяем ресурс между секциями, без дополнительного корневого узла на каждом экземпляре.
static func fixture(parent: Node, id: String, pos := Vector3.ZERO, yaw := 0.0, distance := 48.0) -> MeshInstance3D:
	var path := "res://models/station/%s.glb" % id
	var src := _template(path).get_child(0) as MeshInstance3D
	var item := MeshInstance3D.new()
	item.name = id
	item.mesh = src.mesh
	item.transform = Transform3D(Basis(Vector3.UP, yaw), pos) * src.transform
	item.visibility_range_end = distance
	item.visibility_range_end_margin = 3.0
	parent.add_child(item)
	return item


## Габариты считаются в системе исходного набора. Дно на 3 мм выше поверхности
## защищает бумагу и осколки от мерцания на полу. Луч взаимодействия проходит насквозь.
static func trash(parent: Node, node_name: String, pos: Vector3, yaw: float, scale := 1.0) -> MeshInstance3D:
	if not ok(TRASH):
		return null
	var src := _template(TRASH).get_node_or_null(NodePath(node_name)) as MeshInstance3D
	if src == null:
		push_warning("Missing prop " + node_name)
		return null
	var box := src.transform * src.get_aabb()
	var span := float(TRASH_SIZE.get(node_name, TRASH_SIZE.get(node_name.get_slice("_", 0), 0.21)))
	var k := span * scale / maxf(box.get_longest_axis_size(), 0.001)
	var pivot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var item := MeshInstance3D.new()
	item.mesh = src.mesh
	item.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * k), pos + Vector3.UP * 0.003) \
		* Transform3D(Basis.IDENTITY, -pivot) * src.transform
	item.visibility_range_end = clampf(span * 70.0, 12.0, 32.0)
	item.visibility_range_end_margin = 1.5
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item


## Деталь станции Metro PSX, поставленная дном на ноль и центром в ноль (для скамей, урны, схемы, плакатов).
static func metro_prop(parent: Node, node_name: String, pos: Vector3, yaw: float, size := 0.0) -> Node3D:
	if not ok(METRO):
		return null
	var p := piece(METRO, node_name)
	if p == null:
		return null
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	parent.add_child(holder)
	var inner := Node3D.new()
	holder.add_child(inner)
	inner.add_child(p)
	var box := Geo.mesh_bounds(inner)
	var k := 1.0 if size <= 0.0 else size / maxf(box.get_longest_axis_size(), 0.001)
	inner.scale = Vector3.ONE * k
	inner.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	return holder


## Вагон метро целиком: корпус, двери, стёкла, сиденья и поручни из Metro PSX, ужатый под наш тоннель.
## Ось вагона — вдоль Z, дно — на нуле. Возвращает узел и длину вагона.
static func metro_car(parent: Node, height: float) -> Array:
	var holder := Node3D.new()
	parent.add_child(holder)
	var inner := Node3D.new()
	holder.add_child(inner)
	var t := _template(METRO)
	var body := t.find_child("subway_car", false, false) as Node3D
	inner.add_child(body.duplicate())
	var car := Geo.mesh_bounds(inner)
	# Всё, что стоит внутри корпуса: двери, стёкла, сиденья, поручни.
	for c in t.get_children():
		var n := String(c.name)
		if not (n.begins_with("Door") or n.begins_with("Glass") or n.begins_with("seats") or n.begins_with("Railing_V")):
			continue
		var probe := Node3D.new()
		probe.add_child((c as Node3D).duplicate())
		var b := Geo.mesh_bounds(probe)
		probe.free()
		var center := b.get_center()
		if car.grow(0.3).has_point(center):
			inner.add_child((c as Node3D).duplicate())
	var k := height / car.size.y
	inner.scale = Vector3.ONE * k
	inner.position = -Vector3(car.get_center().x, car.position.y, car.get_center().z) * k
	return [holder, car.size.z * k, car.size.x * k]


## Паук-охотник (модель без скелета): размах лап ~2 м в файле, size — размах в игре.
static func huntsman(parent: Node, size: float) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	if not ok(HUNTSMAN):
		return holder
	var m := (load(HUNTSMAN) as PackedScene).instantiate() as Node3D
	holder.add_child(m)
	var skin := ProcTex.model_skin("res://models/huntsman/huntsman_albedo.png", Color(0.55, 0.5, 0.45), 0.7)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = skin
	var box := Geo.mesh_bounds(m)
	var k := size / maxf(maxf(box.size.x, box.size.z), 0.001)
	m.scale = Vector3.ONE * k
	m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	return holder
