class_name Geo
extends RefCounted
## Сборка геометрии из примитивов и готовых моделей из models/.


## Одна сетка для отсечения невидимых комнат. Плоскости проходят внутри
## сплошных стен, не затрагивая окна, развилки, люки и движущиеся двери.
class Occlusion:
	var _vertices := PackedVector3Array()
	var _indices := PackedInt32Array()

	func panel(center: Vector3, u: Vector3, v: Vector3) -> void:
		var i := _vertices.size()
		_vertices.append_array([center - u - v, center + u - v, center + u + v, center - u + v])
		_indices.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

	func slab(center: Vector3, size: Vector3) -> void:
		var axis := size.min_axis_index()
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		u[a] = size[a] * 0.5
		v[b] = size[b] * 0.5
		panel(center, u, v)

	func bake(parent: Node3D) -> void:
		if _indices.is_empty():
			return
		var mesh := ArrayOccluder3D.new()
		mesh.set_arrays(_vertices, _indices)
		var instance := OccluderInstance3D.new()
		instance.occluder = mesh
		parent.add_child(instance)
		_vertices.clear()
		_indices.clear()


static func box(parent: Node, pos: Vector3, size: Vector3, mat: Material, collide := true, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := _add(parent, mesh, pos, mat, basis)
	if collide:
		var body := StaticBody3D.new()
		collider_box(body, size)
		mi.add_child(body)
	return mi


static func cylinder(parent: Node, pos: Vector3, radius: float, height: float, mat: Material, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return _add(parent, mesh, pos, mat, basis)


static func sphere(parent: Node, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _add(parent, mesh, pos, mat, Basis.IDENTITY)


static func capsule(parent: Node, pos: Vector3, radius: float, height: float, mat: Material, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return _add(parent, mesh, pos, mat, basis)


static func collider_box(body: CollisionObject3D, size: Vector3, offset := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position = offset
	body.add_child(shape)


## Надпись. Текст смотрит в +Z узла, yaw поворачивает его вокруг Y.
## shaded = true — видна только при свете (для надписей мелом).
static func label(parent: Node, pos: Vector3, text: String, yaw_deg: float, font_size := 32, color := Color.WHITE, shaded := false, pixel := 0.004) -> Label3D:
	var l := Label3D.new()
	l.text = str(TranslationServer.translate(text))
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.shaded = shaded
	l.position = pos
	l.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(l)
	return l


## Масштаб под самую длинную строку локализованной надписи. Ширина задана в метрах.
static func fit_label(sign_text: Label3D, width: float) -> void:
	var longest := 0.0
	for line in sign_text.text.split("\n"):
		var size := sign_text.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, sign_text.font_size)
		longest = maxf(longest, size.x)
	if longest > 0.0:
		sign_text.pixel_size = minf(sign_text.pixel_size, width / longest)


static func _add(parent: Node, mesh: Mesh, pos: Vector3, mat: Material, basis: Basis) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, pos)
	parent.add_child(mi)
	return mi


## Модель из models/ (FBX или glTF, Godot импортирует их сам). Материалы модели заменяются на mat,
## чтобы она не выбивалась из урезанной палитры. Возвращает корень модели.
static func model(parent: Node, path: String, mat: Material, pos := Vector3.ZERO, basis := Basis.IDENTITY) -> Node3D:
	var m := (load(path) as PackedScene).instantiate() as Node3D
	m.transform = Transform3D(basis, pos)
	parent.add_child(m)
	if mat:
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
	return m


## Модель, вписанная по наибольшему размеру в size метров: центр по X/Z в нуле, дно на нуле.
## Удобно для предметов, у которых в файлах разный масштаб.
static func model_fit(parent: Node, path: String, mat: Material, size: float, pos := Vector3.ZERO, basis := Basis.IDENTITY) -> Node3D:
	var holder := Node3D.new()
	holder.transform = Transform3D(basis, pos)
	parent.add_child(holder)
	var m := model(holder, path, mat)
	var box := mesh_bounds(m)
	var k := size / maxf(box.get_longest_axis_size(), 0.0001)
	m.scale = Vector3.ONE * k
	m.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * k
	return holder


## Общий AABB всех мешей узла в его собственных координатах.
static func mesh_bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := inv * mi.global_transform if root.is_inside_tree() else _relative(root, mi)
		var b := xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _relative(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## AnimationPlayer модели; циклы (ходьба, бег, ожидание) зацикливаются.
static func model_anim(m: Node, loops: Array) -> AnimationPlayer:
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		for a in loops:
			if ap.has_animation(a):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return ap

## Слой невидимых стен: игрок о них спотыкается, а луч взаимодействия проходит насквозь
## (иначе не дотянуться до вентблока на изогнутой стене тоннеля).
const WALL_LAYER := 8


## Невидимая стена (только столкновения, слой WALL_LAYER).
static func solid(parent: Node, pos: Vector3, size: Vector3, basis := Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	body.transform = Transform3D(basis, pos)
	collider_box(body, size)
	parent.add_child(body)
	return body


## Внутренняя поверхность трубы радиуса radius вдоль локальной оси Z (от z_from до z_to).
## Ось трубы — локальные (0, 0). Сегменты, у которых sin(угла) < min_sin (ниже пола), пропускаются.
## UV: u — вдоль окружности (u_tile метров на картинку), v — вдоль оси (v_tile метров).
static func tube_mesh(radius: float, z_from: float, z_to: float, segments: int, min_sin: float, u_tile: float, v_tile: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		if sin(a0) < min_sin and sin(a1) < min_sin:
			continue
		# Обход по часовой стрелке, если смотреть изнутри трубы, — это лицевая сторона в Godot.
		var quad := [[a0, z_from], [a1, z_to], [a1, z_from], [a0, z_from], [a0, z_to], [a1, z_to]]
		for q in quad:
			var a: float = q[0]
			var z: float = q[1]
			st.set_normal(-Vector3(cos(a), sin(a), 0.0))
			st.set_uv(Vector2(a * radius / u_tile, -z / v_tile))
			st.add_vertex(Vector3(cos(a) * radius, sin(a) * radius, z))
	st.generate_tangents()
	return st.commit()


## Стена-заглушка с круглым проёмом: прямоугольник rect (относительно центра проёма,
## в плоскости XY) минус круг радиуса radius. Используется там, где труба входит в стену.
static func portal_mesh(radius: float, rect: Rect2, segments: int) -> ArrayMesh:
	var angles: Array[float] = []
	for i in segments:
		angles.append(TAU * i / segments)
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var c: Vector2 = corner
		angles.append(fposmod(c.angle(), TAU))
	angles.sort()
	angles.append(angles[0] + TAU)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in angles.size() - 1:
		var d0 := Vector2.from_angle(angles[i])
		var d1 := Vector2.from_angle(angles[i + 1])
		var o0 := d0 * _ray_to_rect(d0, rect)
		var o1 := d1 * _ray_to_rect(d1, rect)
		var i0 := d0 * minf(radius, _ray_to_rect(d0, rect))
		var i1 := d1 * minf(radius, _ray_to_rect(d1, rect))
		# Двусторонняя стена: лицевая сторона в +Z и отдельно в -Z, у каждой своя нормаль.
		for p in [i0, o1, o0, i0, i1, o1]:
			var v: Vector2 = p
			st.set_normal(Vector3.BACK)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x, v.y, 0.0))
		for p in [i0, o0, o1, i0, o1, i1]:
			var v: Vector2 = p
			st.set_normal(Vector3.FORWARD)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x, v.y, 0.0))
	st.generate_tangents()
	return st.commit()


static func _ray_to_rect(d: Vector2, rect: Rect2) -> float:
	var t := INF
	if d.x > 0.0001:
		t = minf(t, rect.end.x / d.x)
	elif d.x < -0.0001:
		t = minf(t, rect.position.x / d.x)
	if d.y > 0.0001:
		t = minf(t, rect.end.y / d.y)
	elif d.y < -0.0001:
		t = minf(t, rect.position.y / d.y)
	return t
