extends StaticBody3D
## Левый край прохода. Мокрые следы продолжаются в сторону станции после осмотра.
var _progress := 0.0
var _lamp := OmniLight3D.new()
var _steps: Array[Node3D] = []


func _ready() -> void:
	add_to_group("day_objects")
	add_to_group("track_trace")
	var iron := ProcTex.flat(Color("3c3934"), 0.6, 0.5)
	var yellow := ProcTex.flat(Color("dda535"), 0.62)
	var grit := ProcTex.concrete(Color("5d5549"), .6)
	for sign_z in [-0.64, 0.64]:
		Geo.box(self, Vector3(0, 0.63, sign_z), Vector3(.055, 1.26, .055), iron, false)
		Geo.box(self, Vector3(-.06, .04, sign_z), Vector3(.32, .08, .19), iron, false)
	Geo.box(self, Vector3(0, 1.04, 0), Vector3(.08, .27, 1.65), yellow, false)
	Geo.box(self, Vector3(.044, .72, 0), Vector3(.035, .12, 1.62), ProcTex.hazard(), false)
	Geo.label(self, Vector3(.046, 1.04, 0), tr("ОБВАЛ"), 90, 50, Color("1a1410"), false, .003)
	for i in 12:
		var at := Vector3(-.24, .12 + .19 * (floori(i / 6.0)), -.75 + (i % 6) * .28)
		Geo.box(self, at, Vector3(.36, .26, .32), grit, false, Basis.from_euler(Vector3(i * .49, .22, i * .54)))
	Geo.collider_box(self, Vector3(.32, 1.38, 1.72), Vector3(-.04, .69, 0))
	Geo.cylinder(self, Vector3(0, 1.32, .64), .10, .12, iron)
	Geo.cylinder(self, Vector3(0, 1.46, .64), .074, .16, ProcTex.emissive(Color("ff9c35"), 3.0))
	_lamp.position = Vector3(.41, 1.48, .64)
	_lamp.light_color = Color("ffb45c")
	_lamp.omni_range = 4.2
	_lamp.light_energy = .66
	add_child(_lamp)
	var mud := ProcTex.flat(Color("a68c72"), .22)
	for i in 6:
		var boot := Node3D.new()
		add_child(boot)
		boot.position = Vector3(.28 if i % 2 else .49, .014, -.63 + .53 * i)
		boot.rotation.y = -.13 if i % 2 else .13
		for rib in 6:
			Geo.box(boot, Vector3(0, 0, rib * .027), Vector3(.118 - absf(rib - 2) * .009, .008, .02), mud, false)
		# У правого каблука отбит внешний угол.
		Geo.box(boot, Vector3(0, 0, -.076), Vector3(.092, .008, .035), mud, false)
		Geo.box(boot, Vector3(.016 if i % 2 else 0.0, 0, -.11), Vector3(.06 if i % 2 else .092, .008, .023), mud, false)
		boot.visible = i < 2 or not Game.has_open_task("inspect:end")
		_steps.append(boot)


func get_prompt(_player) -> String:
	return tr("Удерживай E — сверить след с подошвой") if Game.has_open_task("inspect:end") else tr("Мой след. Только я шёл в другую сторону.")


func hold_cancel() -> void:
	_progress = 0


func hold_interact(_player, delta: float) -> float:
	if not Game.has_open_task("inspect:end"):
		return -1.0
	_progress += delta
	if _progress < 1.2:
		return _progress / 1.2
	Game.say(tr("У завала следы рабочих ботинок. Одна подошва с выбитым уголком на пятке. У моих такой же. Следы идут от ограждения к станции."), Game.THOUGHT, 5.0)
	Game.report("inspect:end")
	var sequence := create_tween()
	for i in range(2, _steps.size()):
		sequence.tween_interval(.44 if i < 5 else 1.08)
		sequence.tween_callback(_print_step.bind(_steps[i]))
	return -1.0


func _print_step(boot: Node3D) -> void:
	boot.show()
	Game.play_at(Sfx.step(), boot.global_position, 2.0)
	_lamp.light_energy = .12
	create_tween().tween_property(_lamp, "light_energy", .66, .14)
