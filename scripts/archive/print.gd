extends TextureRect
## Два кадра нужны для готовности скелета и надписей. Снимок не рендерится при чтении.
const Location := preload("res://scripts/archive/location.gd")
var _plate := SubViewport.new()
var _set: Node3D


func _ready() -> void:
	_plate.own_world_3d = true
	_plate.size = Vector2i(440,458)
	_plate.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_plate)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture = _plate.get_texture()
	var shade := Shader.new()
	shade.code = """
shader_type canvas_item;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float grain = fract(sin(dot(floor(UV*vec2(440.,458.)),vec2(12.99,74.77)))*43758.54);
	float v = dot(c,vec3(.3,.57,.13))*1.36 + .05 + .09 * (grain-.5);
	v *= 1.0 - .49 * smoothstep(.2,.72,length(UV-.5));
	COLOR = vec4(vec3(.065,.04,.027)+v*vec3(1.,.91,.73),1.);
}"""
	material = ShaderMaterial.new()
	material.shader = shade


func develop(id: int, preview := false) -> void:
	if _set:
		_set.queue_free()
	var stage := Location.new()
	_set = stage
	_plate.add_child(stage)
	stage.eye.fov = 52
	var aim := Vector3(0,1.39,0)
	match id:
		1,2,3:
			stage.pit()
			stage.eye.position = Vector3(.82,1.46,3.8)
			if id == 2 and not preview:
				stage.worker(Vector3(-.25,0,.72), .21, "П")
			if id == 3:
				for course in stage.wall:
					course.hide()
				stage.eye.position = Vector3(0,1.34,2.1)
				aim.y = 1.09
				stage.worker(Vector3(0,0,-1.62), PI, "П")
		5:
			stage.exit_hall()
			ExtModels.fixture(stage,"dispatch", Vector3(0,0,2.36))
			stage.eye.position = Vector3(1.46,2.2,4.27)
			aim = Vector3(0,1,2.36)
		7:
			stage.exit_hall()
			ExtModels.fixture(stage,"night_car",Vector3(0,.35,-3))
			stage.eye.position = Vector3(.32,1.3,-.48)
			aim = Vector3(-2,1.37,-3)
		_:
			stage.exit_hall()
			stage.counter.text = "048" if id == 8 and not preview else "046"
			stage.clock.text = "05:47" if preview else "05:48"
			stage.eye.position = Vector3(.39,1.55,3.2)
			if id == 6:
				stage.eye.position = Vector3(.17,1.67,.88)
				aim.y = 1.55
			if not preview:
				stage.worker(Vector3(0,0,-.16),.32 if id == 4 else PI, "07" if id == 4 else "08")
			if id == 8 and not preview:
				stage.worker(Vector3(.73,0,-1.72))
	stage.eye.look_at(aim)
	_plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(_redraw):
		RenderingServer.frame_post_draw.connect(_redraw, CONNECT_ONE_SHOT)


func _redraw() -> void:
	_plate.render_target_update_mode = SubViewport.UPDATE_ONCE
