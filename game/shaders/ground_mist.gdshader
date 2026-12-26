shader_type fog;
// Drifting, patchy ground mist: thick and lumpy near the floor, thinning with height,
// slowly rolling past. Thinner inside the palace footprint than out in the courtyard/forest.

uniform sampler3D noise_tex : repeat_enable, filter_linear;
uniform float density = 0.5;
uniform float height = 3.2;
uniform vec3 mist_color : source_color = vec3(0.62, 0.68, 0.78);

void fog() {
	vec3 p = WORLD_POSITION;
	float big = texture(noise_tex, p * 0.035 + vec3(TIME * 0.010, 0.0, TIME * 0.006)).r;
	float small = texture(noise_tex, p * 0.11 + vec3(-TIME * 0.022, TIME * 0.004, TIME * 0.015)).r;
	float lumps = smoothstep(0.30, 0.80, big * 0.65 + small * 0.35);
	float h = clamp(1.0 - p.y / height, 0.0, 1.0);
	float inside = step(abs(p.x), 28.5) * step(-35.0, p.z) * step(p.z, 10.3);
	float courtyard = step(abs(p.x), 10.2) * step(-10.2, p.z);
	inside *= 1.0 - courtyard;
	DENSITY = density * h * h * (0.25 + 0.75 * lumps) * mix(1.0, 0.18, inside);
	ALBEDO = mist_color;
}
