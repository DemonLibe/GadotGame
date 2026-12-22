shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform vec2 wake;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = length(world.xz - wake);
	VERTEX.y += 0.015 * sin(world.z * 4.2 + TIME * 1.2) + 0.01 * sin(world.x * 7.6 - TIME * 1.7)
		+ 0.045 * sin(r * 16.0 - TIME * 7.6) * exp(-r);
}

void fragment() {
	float r = length(world.xz - wake);
	float ripple = sin(r * 16.0 - TIME * 7.6) * exp(-r * 0.93);
	float glint = pow(abs(sin(world.x * 6.1 + sin(world.z * 11.6 + TIME * 1.4) + TIME)), 18.0);
	float fresnel = 1.0 - max(dot(VIEW, NORMAL), 0.0);
	ALBEDO = vec3(0.046, 0.135, 0.153);
	EMISSION = vec3(0.13, 0.34, 0.37) * (max(0.0, ripple) + 0.22 * glint * fresnel + 0.06);
	ROUGHNESS = 0.18;
	METALLIC = 0.34;
	ALPHA = 0.53 + 0.29 * fresnel;
}
