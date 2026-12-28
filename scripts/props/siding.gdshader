shader_type spatial;
render_mode unshaded, shadows_disabled;

// За решёткой виден лишь узкий отрезок соседнего пути.
uniform float offset = 0.0;
uniform float power = 0.0;
uniform float reverse = 1.0;

void fragment(){
	vec2 p = UV - .5;
	float x = p.x * 2.48 * reverse + offset;
	float w = abs(fract(x) - .5);
	float h = abs(p.y + .08);
	float glow = 1.0 - smoothstep(.28, .31, max(w,h));
	float car = step(.15,fract(x/5.0));
	float n = floor(x);
	float head = length((vec2(fract(x)-.44,p.y-.02))*vec2(1.8,1.0));
	float rider = min(head-.105,length(vec2((fract(x)-.44)*1.44,p.y-.32))-.25);
	glow *= mix(.13,1.0,max(smoothstep(-.014,.02,rider),step(.0,sin(n*31.0))));
	glow *= .81 + .19 * sin(n*7.1);
	glow *= car;
	float louver = smoothstep(.13,.18,fract(UV.y*9.0));
	float edge = 1.0-smoothstep(.43,.51,max(abs(p.x),abs(p.y)));
	vec3 tint = mix(vec3(.19,.46,.52),vec3(.94,.70,.35),step(.1,sin(n*3.2)));
	ALBEDO = vec3(.025,.041,.042)+edge*louver*(vec3(.02,.03,.025)+tint*(.045+glow)*power);
}
