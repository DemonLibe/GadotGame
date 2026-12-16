class_name Landing
extends Node3D
## Вид через глазок. На долю секунды гаснет свет, расстояние до фигуры меняется.
## Отдельная площадка над дежуркой существует только пока в неё смотрят.
const LENS := """
shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_linear;
void fragment() {
	vec2 p = (SCREEN_UV - 0.5) * 2.0;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float r = length(p);
	vec2 uv = 0.5 + (SCREEN_UV - 0.5) * (0.74 + 0.54 * r * r);
	vec2 d = (uv - 0.5) * 0.009 * r;
	vec3 c = vec3(texture(frame, uv+d).r, texture(frame, uv).g, texture(frame, uv-d).b);
	float ring = 1.0 - smoothstep(0.0, 0.025, abs(r - 0.85));
	c *= 1.0 - smoothstep(0.48, 0.83, r);
	c += ring * vec3(0.14, 0.095, 0.055) * (1.0 - p.y);
	COLOR = vec4(c, 1.0);
}
"""
var _lamp: OmniLight3D
var _glass: StandardMaterial3D
var _man: Double
var _camera: Camera3D
var _beat := 0


func _ready() -> void:
	position = Vector3(0, 70, 0)
	var plaster := ProcTex.concrete(Color(0.68, 0.64, 0.49))
	var paint := ProcTex.paint(Color(0.2, 0.42, 0.36), "paint_landing")
	var metal := ProcTex.flat(Color(0.26, 0.29, 0.27), 0.55, 0.4)
	var black := ProcTex.flat(Color(0.055, 0.054, 0.05))
	Geo.box(self, Vector3(0, -0.07, -2), Vector3(5, 0.14, 5), ProcTex.linoleum(), false)
	Geo.box(self, Vector3(0, 2.78, -2), Vector3(5, 0.14, 5), plaster, false)
	for i in [-1, 0, 1]:
		var wall := Node3D.new()
		wall.position = Vector3(0, 0, -4) if i == 0 else Vector3(i * 2.2, 0, -2)
		wall.rotation.y = -PI / 2 * i
		add_child(wall)
		Geo.box(wall, Vector3(0, 1.35, -0.05), Vector3(4.5, 2.7, 0.1), plaster, false)
		Geo.box(wall, Vector3(0, 0.67, 0.01), Vector3(4.5, 1.34, 0.02), paint, false)
		for y in [0.06, 1.34]:
			Geo.box(wall, Vector3(0, y, 0.025), Vector3(4.5, 0.04, 0.02), black, false)
	# Лифт, этаж и почтовые ящики.
	Geo.box(self, Vector3(0, 1.12, -3.94), Vector3(1.63, 2.24, 0.11), black, false)
	for x in [-0.367, 0.367]:
		Geo.box(self, Vector3(x, 1.07, -3.87), Vector3(0.714, 2.14, 0.065), metal, false)
	Geo.box(self, Vector3(0, 2.4, -3.93), Vector3(0.46, 0.22, 0.12), black, false)
	Geo.label(self, Vector3(0, 2.4, -3.86), "↑  04", 0, 44, Color(1.0, 0.36, 0.08), false, 0.0035).font = HudWidgets.mono()
	Geo.label(self, Vector3(-1.43, 1.79, -3.97), "4", 0, 100, Color(0.2, 0.17, 0.13), true, 0.007).font = HudWidgets.oswald(600)
	for i in 6:
		var at := Vector3(1.45, 0.78 + 0.175 * i, -3.87)
		Geo.box(self, at, Vector3(0.73, 0.166, 0.19), metal, false)
		Geo.box(self, at + Vector3(-0.06, 0.031, 0.098), Vector3(0.4, 0.023, 0.012), black, false)
		Geo.label(self, at + Vector3(0.265, 0, 0.1), str(48 - i), 0, 24, Color.BEIGE, false, 0.0025)
	_glass = ProcTex.emissive(Color(0.8, 1.0, 0.85), 2.0)
	Geo.box(self, Vector3(0, 2.65, -2.27), Vector3(1.18, 0.04, 0.23), _glass, false)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.2, 2.44, -2.25)
	_lamp.omni_range = 5.2
	_lamp.light_color = Color(0.78, 1.0, 0.86)
	_lamp.light_energy = 1.5
	add_child(_lamp)
	_man = Double.new()
	_man.position = Vector3(-0.67, 0, -3.1)
	_man.headlamp_on = false
	add_child(_man)
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 1.51, 0)
	_camera.rotation.x = -0.135
	_camera.fov = 85.0
	_camera.far = 9.0
	add_child(_camera)
	_camera.make_current()
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	var lens := ColorRect.new()
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = LENS
	var mat := ShaderMaterial.new()
	mat.shader = shader
	lens.material = mat
	overlay.add_child(lens)
	create_tween().tween_property(_camera, "rotation:x", 0.065, 4.0).set_trans(Tween.TRANS_SINE)


func beat() -> void:
	_beat += 1
	_lamp.light_energy = 0.0
	_glass.emission_energy_multiplier = 0.0
	Game.play_ui(Sfx.door_tap(), -4.0)
	if _beat == 3 and Game.answered_door:
		_man.visible = false
		Game.play_ui(Sfx.breath(), -7.0)
	else:
		_man.position = [Vector3(0.28, 0, -2.42), Vector3(-0.16, 0, -1.6), Vector3(0.08, 0, -0.78)][_beat - 1]
		_man.rotation.y = [0.14, -0.35, 0.04][_beat - 1]
	var seq := create_tween().set_parallel()
	seq.tween_property(_lamp, "light_energy", 1.5, 0.08).set_delay(0.075)
	seq.tween_property(_glass, "emission_energy_multiplier", 2.0, 0.08).set_delay(0.075)
