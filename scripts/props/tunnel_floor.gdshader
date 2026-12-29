shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Координаты в метрах общие для прямых, стыков и боковых штолен.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec2 floor_pos;

void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = floor_pos;
	vec2 uv = p * .5;
	vec3 grit = texture(stone, uv).rgb;
	vec3 stain = texture(stone, p * vec2(.25, .079)).rgb;
	float depth = clamp((-p.y - 50.) / 310., 0., 1.);
	float water = sin(p.y*.35 + p.x*.74)*.15 + cos(p.x*3.1-p.y*.16)*.16;
	float wet = smoothstep(.22,.38,water+(grit.r-stain.r)*3.2+.22*depth);
	vec3 tint = mix(vec3(1.13,1.04,.91),vec3(.86,1.05,1.13),depth);
	ALBEDO = mix(grit,stain,.24) * tint * mix(1.08,.61,wet);
	NORMAL_MAP = texture(relief,uv).rgb;
	NORMAL_MAP_DEPTH = mix(.87,.037,wet);
	ROUGHNESS = mix(.91,.16,wet);
	SPECULAR = mix(.38,.72,wet);
}
