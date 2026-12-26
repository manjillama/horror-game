shader_type sky;
// Night sky: pale moon with halo, drifting cloud banks lit from behind, sparse stars, haze at the horizon.
uniform vec3 moon_dir = vec3(0.3, 0.8, 0.5);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 6; i++) {
		s += a * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 md = normalize(moon_dir);
	vec3 haze = vec3(0.075, 0.095, 0.135);
	vec3 col = mix(haze, vec3(0.006, 0.011, 0.028), pow(clamp(h, 0.0, 1.0), 0.45));
	float mdot = dot(d, md);
	// stars
	if (h > 0.02) {
		vec2 sp = d.xz / (h + 0.2) * 140.0;
		float st = step(0.9965, hash(floor(sp))) * smoothstep(0.32, 0.0, length(fract(sp) - 0.5));
		col += vec3(0.8, 0.85, 1.0) * st * 0.9 * smoothstep(0.05, 0.4, h);
	}
	// clouds: two layers drifting at different speeds
	float cover = 0.0;
	float lit = 0.0;
	if (h > -0.02) {
		vec2 uv = d.xz / (max(h, 0.0) + 0.28);
		float c1 = fbm(uv * 0.9 + vec2(TIME * 0.006, TIME * 0.003));
		float c2 = fbm(uv * 2.1 - vec2(TIME * 0.011, 0.0) + 4.0);
		float dens = c1 * 0.7 + c2 * 0.45;
		cover = smoothstep(0.36, 0.62, dens) * smoothstep(-0.02, 0.18, h);
		lit = smoothstep(0.35, 0.85, dens) * 0.3;
	}
	// moon: disc with faint maria, tight glow, wide halo
	vec3 right = normalize(cross(md, vec3(0, 1, 0)));
	vec3 up = cross(right, md);
	vec2 mp = vec2(dot(d, right), dot(d, up)) * 21.0;
	float disc = smoothstep(0.9984, 0.9988, mdot);
	float maria = fbm(mp * 3.0 + 7.0);
	vec3 moon_col = vec3(0.86, 0.9, 1.0) * (0.75 + 0.35 * maria) * 2.4;
	float halo = pow(max(mdot, 0.0), 220.0) * 0.55 + pow(max(mdot, 0.0), 24.0) * 0.10 + pow(max(mdot, 0.0), 4.0) * 0.02;
	vec3 moon_light = vec3(0.45, 0.55, 0.8);
	col += moon_light * halo;
	col = mix(col, moon_col, disc * (1.0 - cover * 0.88));
	// cloud colour: nearly black, with silver rims where the moon shines through
	float rim = pow(max(mdot, 0.0), 6.0);
	vec3 cloud_col = mix(vec3(0.012, 0.018, 0.03), vec3(0.2, 0.25, 0.36), rim * (1.0 - cover * 0.35) + lit * 0.5);
	col = mix(col, cloud_col, cover * 0.93);
	col += moon_light * halo * cover * 0.6;
	// ground haze
	float fog = exp(-max(h, 0.0) * 5.5);
	col = mix(col, haze * 0.9, fog * 0.55);
	if (h < 0.0) {
		col = mix(haze * 0.8, vec3(0.01, 0.014, 0.022), smoothstep(0.0, -0.4, h));
	}
	COLOR = col;
}
