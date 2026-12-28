shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Только плоскость за стеклом. Мокрые дорожки тянутся вниз, за ними видны дальние дома.
uniform float visitor = 0.0;
uniform float lightning = 0.0;

float noise_id(vec2 n) {
	return fract(sin(dot(n, vec2(41.35, 91.07))) * 17931.7);
}

float rivulet(vec2 uv, float speed) {
	vec2 p = uv * vec2(88.0, 3.5);
	float id = noise_id(vec2(floor(p.x), 5.0));
	p.y -= TIME * speed * (0.18 + id * 0.47) + 32.0 * id;
	vec2 d = fract(p);
	float x = d.x - 0.48 - sin(uv.y * 17.0 + id * 31.0) * 0.19;
	float y = d.y - 0.81;
	float streak = (1.0 - smoothstep(0.0, 0.045, abs(x))) * smoothstep(0.13, 0.8, d.y) * step(y, 0.0);
	float drop = 1.0 - smoothstep(0.0, 1.0, length(vec2(x * 7.0, y * 24.0)));
	return (streak * 0.34 + drop * 0.7) * smoothstep(0.19, 0.67, id);
}

void fragment() {
	vec2 p = UV;
	float water = rivulet(p, 0.83) + rivulet(p * 1.57 + 0.38, 1.28) * 0.54;
	p.x += water * 0.026;
	vec2 city = p * vec2(33.0, 16.0);
	float roof = 0.49 + 0.27 * noise_id(vec2(floor(city.x / 6.0), 2.0));
	float silhouette = smoothstep(roof - 0.009, roof + 0.009, p.y);
	vec3 fog = mix(vec3(0.030, 0.061, 0.123), vec3(0.19, 0.39, 0.51), p.y);
	vec3 c = fog * (1.0 - 0.69 * silhouette);
	vec2 window = (fract(city) - 0.5) * vec2(1.0, 0.71);
	float intensity = smoothstep(0.88, 1.0, noise_id(floor(city)));
	c += vec3(0.58, 0.32, 0.107) * intensity * silhouette * (1.0 - smoothstep(0.05, 0.35, max(abs(window.x), abs(window.y))));
	c += vec3(0.19, 0.43, 0.57) * water + lightning * (1.0 - silhouette * 0.8) * vec3(0.44, 0.68, 0.96);
	// В дождевом стекле на мгновение проступает каска за плечом.
	vec2 d = (p - vec2(.34 + VIEW.x*.13,.47)) * vec2(1.39,1.0);
	d.x += water*.021;
	float brim = length((d+vec2(0.,.053))*vec2(1.,8.))-.122;
	float face = length(d*vec2(1.19,1.))-.117;
	float shoulders = length((d-vec2(0.,.37))*vec2(1.21,.81))-.248;
	float mask = 1.-smoothstep(-.007,.009,min(min(face,brim),shoulders));
	c = mix(c,vec3(.025,.047,.072),mask*visitor*(.37+.5*lightning));
	c += visitor*vec3(.65,.31,.092)*lightning*(1.-smoothstep(.011,.018,length(d+vec2(0.,.085))));
	ALBEDO = c;
}
