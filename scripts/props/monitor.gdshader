shader_type canvas_item;
uniform sampler2D camera_image : hint_screen_texture, filter_linear;
uniform float retune = 0.0;

float static_noise(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(0.06711, 0.00584))));
}

void fragment() {
	vec2 p = SCREEN_UV;
	float t = floor(TIME * 27.0);
	float scan = floor(p.y*362.0);
	float noise = static_noise(floor(p*vec2(642.0,362.0)) + vec2(t*32.0,t));
	float roll = smoothstep(0.955,1.0,fract(p.y - TIME*0.16));
	p.x += (static_noise(vec2(scan,t)) - 0.5)*(0.0015+roll*0.007+retune*0.06);
	vec3 rgb = texture(camera_image,p).rgb;
	float grey = dot(rgb,vec3(0.28,0.61,0.11));
	float light = pow(grey,0.75) * (1.20+0.07*sin(p.y*2261.95));
	light *= 1.0-0.8*dot(p-0.5,p-0.5);
	light += (noise-0.26)*0.057 + roll*0.041;
	light = mix(light,noise,retune*0.7);
	COLOR = vec4(vec3(0.61,1.0,0.84)*light + vec3(0.013,0.038,0.032),1.0);
}
