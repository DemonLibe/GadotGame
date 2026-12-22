class_name AirEffects
extends RefCounted

enum Mode { DUST, STEAM, WATER }


static func emit(parent: Node3D, at: Vector3, mode: Mode) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.add_to_group("air_effect")
	p.set_meta("quantity", [90, 22, 9][mode])
	p.lifetime = [3.8, 1.53, 1.13][mode]
	p.direction = [Vector3.RIGHT, Vector3(0.73, 1, 0), Vector3.DOWN][mode]
	p.spread = [71.0, 16.0, 3.0][mode]
	p.gravity = [Vector3(0, -0.05, 0), Vector3(0, 0.22, 0), Vector3.DOWN * 6.7][mode]
	p.initial_velocity_min = [0.09, 0.77, 0.26][mode]
	p.initial_velocity_max = p.initial_velocity_min * 1.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = [Vector3(1.46, 0.91, 2.1), Vector3.ONE * 0.022, Vector3(0.077, 0, 0.03)][mode]
	p.local_coords = false
	p.color_ramp = Gradient.new()
	var tint: Color = [Color("fff0d6aa"), Color("cbe4ec5c"), Color("accde2ba")][mode]
	p.color_ramp.offsets = PackedFloat32Array([0.0, 0.21, 1.0])
	p.color_ramp.colors = PackedColorArray([Color(tint, 0), tint, Color(tint, 0)])
	var sprite := QuadMesh.new()
	sprite.size = [Vector2(0.013, 0.013), Vector2(0.72, 0.69), Vector2(0.019, 0.126)][mode]
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = ProcTex.soft_dot()
	sprite.material = mat
	p.mesh = sprite
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	quality(p)
	return p


static func quality(p: CPUParticles3D) -> void:
	var q := int(Settings.get_value("quality"))
	p.amount = maxi(3, int(float(p.get_meta("quantity"))*[0.22, 0.5, 1.0, 1.7][q]))
