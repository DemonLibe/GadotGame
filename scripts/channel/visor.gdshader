shader_type canvas_item;
uniform float breath = 0.3;

void fragment() {
	vec2 p = (UV - 0.5)*vec2(2.0,1.52);
	vec2 edge = vec2(abs(p.x)-0.398,p.y);
	float d = length(edge*vec2(0.94,0.84));
	float rim = smoothstep(0.502,0.534,d);
	float s = sin(17.0*p.x + cos(p.y*24.0)) * cos(13.0*p.y)*0.044;
	float wet = smoothstep(0.26,0.52,d+s)*breath + smoothstep(0.15,0.64,p.y)*breath;
	float scratch = (1.0-smoothstep(0.0,0.005,abs(d - 0.495))) * 0.26;
	vec3 glass = mix(vec3(0.65,0.79,0.8),vec3(0.012,0.014,0.011),rim);
	COLOR=vec4(glass,min(1.0,rim+wet*0.52+scratch));
}
