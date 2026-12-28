class_name Hideout
extends StaticBody3D
## Шкаф и верстак. Локальная +Z направлена в проход. У обоих укрытий одна точка выхода.

const W := 0.8
const D := 0.6
const H := 2.0

var bench := false
var _door: Node3D


func _ready() -> void:
	add_to_group("hideouts")
	if bench:
		_build_bench()
		return
	var steel := ProcTex.flat(Color(0.3, 0.33, 0.3), 0.6, 0.6)
	var dark := ProcTex.flat(Color(0.05, 0.05, 0.05), 1.0)
	# Стенки по отдельности — изнутри шкаф тоже должен быть виден.
	var two_sided := steel.duplicate() as StandardMaterial3D
	two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	Geo.box(self, Vector3(0, H / 2, -D / 2), Vector3(W, H, 0.03), two_sided, false)
	Geo.box(self, Vector3(-W / 2, H / 2, 0), Vector3(0.03, H, D), two_sided, false)
	Geo.box(self, Vector3(W / 2, H / 2, 0), Vector3(0.03, H, D), two_sided, false)
	Geo.box(self, Vector3(0, H, 0), Vector3(W, 0.03, D), two_sided, false)
	Geo.box(self, Vector3(0, 0.02, 0), Vector3(W, 0.04, D), dark, false)
	# Дверь из горизонтальных планок с щелями.
	_door = Node3D.new()
	_door.position = Vector3(-W / 2, 0, D / 2)
	add_child(_door)
	var y := 0.1
	while y < H - 0.05:
		Geo.box(_door, Vector3(W / 2, y, 0), Vector3(W - 0.02, 0.07, 0.02), two_sided, false)
		y += 0.11
	Geo.box(_door, Vector3(W - 0.08, 1.05, 0.03), Vector3(0.03, 0.14, 0.03), dark, false)
	Geo.label(self, Vector3(0, H - 0.25, D / 2 + 0.02), tr("ИНСТРУМЕНТ"), 0, 22, Color(0.85, 0.8, 0.6), true, 0.002)
	Geo.collider_box(self, Vector3(W, H, D), Vector3(0, H / 2, 0))


## Низкое укрытие. Передняя кромка и полосы видны в луче с обоих направлений.
func _build_bench() -> void:
	var iron := ProcTex.paint(Color("315354"), "bench")
	var black := ProcTex.flat(Color("191e1c"), .7, .55)
	var yellow := ProcTex.flat(Color("df962d"))
	var grey := ProcTex.flat(Color("6e7871"), .39, .75)
	Geo.box(self, Vector3(0,.965,0), Vector3(1.65,.098,.70), iron, false)
	Geo.box(self, Vector3(0,.51,-.31), Vector3(1.49,.91,.035), iron, false)
	for x in [-.71,.71]:
		for z in [-.254,.254]:
			Geo.box(self, Vector3(x,.46,z), Vector3(.065,.92,.065), iron, false)
			Geo.box(self, Vector3(x,.055,z), Vector3(.092,.11,.092), black, false)
		Geo.box(self, Vector3(x,.19,0), Vector3(.064,.06,.52), iron, false)
		for i in 3:
			Geo.box(self, Vector3(x,.38+.084*i,.29), Vector3(.065,.044,.01), yellow, false)
	Geo.box(self, Vector3(0,.946,.35), Vector3(1.64,.042,.016), grey, false)
	# Тиски и съёмная рукоять.
	Geo.cylinder(self, Vector3(.51,1.034,0),.145,.04,black)
	Geo.box(self,Vector3(.51,1.092,0),Vector3(.16,.12,.42),iron,false)
	for z in [-.11,.145]:
		Geo.box(self,Vector3(.51,1.18,z),Vector3(.216,.086,.063),grey,false)
	Geo.cylinder(self,Vector3(.51,1.081,.252),.024,.132,grey,Basis(Vector3.RIGHT,PI/2))
	Geo.cylinder(self,Vector3(.51,1.062,.303),.011,.24,grey,Basis(Vector3.BACK,.74))
	Geo.label(self,Vector3(-.23,.55,-.288),"08",0,64,Color("acc3b6"),false,.0035)
	Geo.collider_box(self,Vector3(1.63,1.01,.68),Vector3(0,.505,0))


func inside_pos() -> Vector3:
	return global_transform * Vector3(0, 0.05, 0)


## Взгляд — наружу, сквозь щели двери.
func facing_yaw() -> float:
	var f := global_transform.basis.z
	return atan2(-f.x, -f.z)


func exit_pos() -> Vector3:
	return global_transform * Vector3(0, 0.05, D / 2 + 0.55)


func get_prompt(player) -> String:
	if player.hiding:
		return tr("E — выйти")
	return tr("E — залезть под верстак") if bench else tr("E — спрятаться в шкаф")


func interact(player) -> void:
	if bench:
		if player.hiding:
			player.exit_hide()
		else:
			player.enter_hide(self)
		return
	var tw := create_tween()
	tw.tween_property(_door, "rotation:y", -1.2, 0.15)
	tw.tween_property(_door, "rotation:y", 0.0, 0.2)
	if player.hiding:
		player.exit_hide()
	else:
		player.enter_hide(self)
