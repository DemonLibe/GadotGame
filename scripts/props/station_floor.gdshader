shader_type spatial;

// Сохраняем масштаб плит. Влага покрывает несколько плит сразу и заполняет швы.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float tile_scale;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos.xz;
	vec2 uv = p * tile_scale;
	vec2 flood = vec2(dot(p,vec2(.073,.119)),dot(p,vec2(-.13,.083)));
	vec3 base = texture(stone,uv).rgb;
	vec3 stain = texture(stone,flood).rgb;
	float grit = texture(stone,p*.27+vec2(.31,.17)).g;
	float pool = .49+.16*sin(p.y*1.37+p.x)+.22*cos(p.x*3.08-p.y*.47);
	float wet = smoothstep(.42,.78,pool + (grit-stain.g)*.55);
	ALBEDO = mix(base,stain,.17) * mix(vec3(1.05,1.02,.97),vec3(.59,.69,.73),wet);
	NORMAL_MAP = texture(relief,uv).rgb;
	NORMAL_MAP_DEPTH = mix(.62,.061,wet);
	ROUGHNESS = mix(.88,.13,wet);
	SPECULAR = .49+wet*.24;
}
