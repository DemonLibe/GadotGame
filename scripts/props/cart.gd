class_name Cart
extends StaticBody3D
## Единственная вагонетка станции. Однажды она окажется не там, где стояла.


const HANDLE := Vector3(.3, 1.06, .84)
var _water: Node3D


func _ready() -> void:
	# Модель: Mine Object collection (loafbrr_1, CC0). Ржавчина под тусклую палитру тоннеля.
	var rust := ProcTex.model_skin("res://models/mine/cart_albedo.png", Color(0.5, 0.42, 0.36), 0.85, 0.4)
	var m := Geo.model(self, "res://models/mine/CartFrame.fbx", rust)
	m.get_node("CartFrame/Cart_2").visible = false  # второй вариант кузова в том же файле
	Geo.collider_box(self, Vector3(1.05, 1.2, 1.75), Vector3(0, 0.6, 0))
	_add_handle()


func _add_handle() -> void:
	var steel := ProcTex.flat(Color("66594a"), .78, .43)
	var rubber := ProcTex.flat(Color("2a2926"))
	var paint := ProcTex.flat(Color("b3883f"))
	var horizontal := Basis(Vector3.FORWARD, PI / 2)
	Geo.cylinder(self, Vector3(0, HANDLE.y, HANDLE.z), .022, .94, steel, horizontal)
	for side in [-1, 1]:
		var base := Vector3(.43 * side, .83, .68)
		var bar := Vector3(base.x, HANDLE.y, HANDLE.z)
		Geo.box(self, base, Vector3(.07, .13, .036), steel, false)
		Geo.cylinder(self, (base + bar) * .5, .024, base.distance_to(bar),
			steel, Basis(Vector3.RIGHT, atan2(bar.z - base.z, bar.y - base.y)))
		Geo.cylinder(self, _grip(side), .03, .18, rubber, horizontal)
		for edge in [-1, 1]:
			Geo.cylinder(self, _grip(side) + Vector3.RIGHT * edge * .09, .031, .014, paint, horizontal)


func _grip(side: int) -> Vector3:
	return Vector3(HANDLE.x * side, HANDLE.y, HANDLE.z)


func hand_position(side: int) -> Vector3:
	return to_global(_grip(side))


func reset_for_day(day: int) -> void:
	hold_cancel()
	_creak = 0.0
	if day == 3 and not _water:
		# Внутреннее дно кузова на высоте 19,4 см. Кораблики видны через край.
		var water := ProcTex.flat(Color("273a3d"), .2, .28)
		_water = Geo.box(self, Vector3(0, .209, 0), Vector3(.752, .028, 1.286), water, false)
		var boat := _paper_boat()
		for side in [-1, 1]:
			var paper := MeshInstance3D.new()
			paper.mesh = boat
			paper.scale = Vector3.ONE * (1.0 if side < 0 else .78)
			paper.position = Vector3(.124 * side, .014, -.25 + side * .116)
			paper.rotation = Vector3(.04, -.44 * side, .035 * side)
			_water.add_child(paper)
	if _water:
		_water.visible = day == 3


## Один лист. Сведённые уголки образуют парус, отогнутые края — борта.
func _paper_boat() -> ArrayMesh:
	var paper := ProcTex.flat(Color("8a8273"))
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper.backlight_enabled = true
	paper.backlight = Color("483e35")
	paper.vertex_color_use_as_albedo = true
	var folds := SurfaceTool.new()
	folds.begin(Mesh.PRIMITIVE_TRIANGLES)
	folds.set_material(paper)
	for side in [-1, 1]:
		var bow := Vector3(.18 * side, .087, 0)
		var keel := Vector3(.099 * side, -.008, 0)
		var tip := Vector3(0, .148, 0)
		for face in [-1, 1]:
			var lip := Vector3(0, .046, .078 * face)
			var foot := Vector3(0, -.006, .045 * face)
			folds.set_color(Color.WHITE if face == side else Color("a4bec4"))
			for vertex in [keel, foot, lip, lip, bow, keel]:
				folds.add_vertex(vertex)
			folds.set_color(Color("98b8bf") if side > 0 else Color.WHITE)
			for vertex in [keel, tip, foot]:
				folds.add_vertex(vertex)
	folds.generate_normals()
	return folds.commit()


## Удар капли. Маленький кораблик качнётся первым, большой — следом.
func _drip() -> void:
	Game.play_at(Sfx.drip(), _water.global_position, -4.0)
	for paper in _water.get_children():
		var roll: float = paper.rotation.x
		var wave := paper.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		wave.tween_interval(.12 if paper.position.x > 0 else .42)
		for angle in [.16, -.09, .04, 0.0]:
			wave.tween_property(paper, "rotation:x", roll + angle, .38)


## Поручение «докатить до ПК 2»: откуда и докуда (z), скорость толкания.
const PUSH_FROM := -40.0
const PUSH_TO := Level.TUN_Z0 - Level.PICKET_STEP * 2.0
const PUSH_SPEED := 1.65

var _creak := 0.0
var pushing := false


func behind(player) -> bool:
	var gap: Vector3 = player.global_position - global_position
	return gap.z > 1.0 and gap.z < 2.5 and absf(gap.x) < .92 and absf(gap.y) < .4 and player.forward_flat().z < -.5


func can_push(player) -> bool:
	return behind(player) and not player.input_locked and not player.cranking and not player.hands.inspecting \
		and not Input.is_action_pressed("move_back") and not Input.is_action_pressed("move_left") \
		and not Input.is_action_pressed("move_right") and not Input.is_action_pressed("jump")


## Небольшой зазор между ботинками и осью. За борт тянутся руки, а не камера.
func follow_velocity(player) -> Vector3:
	var gap: Vector3 = player.global_position - global_position
	return Vector3(clampf(-gap.x * 5, -1.6, 1.6), 0, clampf(-PUSH_SPEED + (1.39 - gap.z) * 5, -2.6, 0))


func get_prompt(player) -> String:
	if Game.has_open_task("cartpush"):
		if pushing:
			return tr("До ПК 2 осталось %d м   ·   отпусти E, чтобы остановиться") % ceili(position.z - PUSH_TO)
		if not behind(player):
			return tr("Зайди за вагонетку со стороны лестницы")
		return tr("Удерживай E — толкать вагонетку к ПК 2 (громко)")
	return tr("Вагонетка — E: осмотреть")


## Толкать, удерживая E: катится по рельсам вглубь, скрипит, слышно далеко.
func hold_interact(player, delta: float) -> float:
	pushing = Game.has_open_task("cartpush") and can_push(player)
	if not pushing:
		return -1.0
	position.z = maxf(PUSH_TO, position.z - PUSH_SPEED * delta)
	_creak -= delta
	if _creak <= 0.0:
		_creak = 1.0
		Game.play_at(Sfx.creak(), global_position + Vector3(0, 0.4, 0), -4.0)
		Game.make_noise(global_position, 14.0)
	if position.z <= PUSH_TO + 0.01:
		pushing = false
		Game.report("cartpush")
		Game.say(tr("Докатил. Руки трясутся. Это было слышно, наверное, до самой решётки."), Game.THOUGHT, 4.0)
		return -1.0
	return (PUSH_FROM - position.z) / (PUSH_FROM - PUSH_TO)


func hold_cancel() -> void:
	pushing = false


func interact(_player) -> void:
	if Game.has_open_task("cartpush"):
		return
	if Game.has_open_task("inspect:cart"):
		_drip()
		Game.report("inspect:cart")
		Game.say(tr("На дне вагонетки лужица. В ней два бумажных кораблика из больничных талонов. Я делал такие Маше."), Game.THOUGHT, 6.0)
	else:
		Game.say(tr("Старая вагонетка. Колёса в ржавчине."))
