shader_type spatial;
// Procedural decay laid over Kichkandi's original skin texture. One shader, many looks (see ghost_skin.gd):
// livid mottling, dark veins, cracked dry skin, grime, sores, wet sheen, and glowing embers.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(0.8, 0.85, 0.95);
uniform float desat = 0.5;
uniform vec3 mottle_col = vec3(0.30, 0.18, 0.30);
uniform float mottle_amt = 0.6;
uniform vec3 vein_col = vec3(0.12, 0.10, 0.20);
uniform float vein_amt = 0.8;
uniform float crack_amt = 0.6;
uniform vec3 crack_col = vec3(0.03, 0.02, 0.02);
uniform vec3 grime_col = vec3(0.08, 0.06, 0.04);
uniform float grime_amt = 0.5;
uniform vec3 sore_col = vec3(0.25, 0.03, 0.03);
uniform float sore_amt = 0.3;
uniform float wet = 0.0;
uniform float ember = 0.0;
uniform float scale = 22.0;
uniform float bump = 0.0035;
uniform float sss = 0.55;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5, s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * vn(p); p = p * 2.03 + 7.1; a *= 0.5; }
	return s;
}
vec2 cell(vec2 p) {            // returns (distance to nearest, distance to second nearest)
	vec2 g = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 r = o + vec2(h21(g + o), h21(g + o + 17.3)) - f;
		float d = dot(r, r);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return vec2(sqrt(d1), sqrt(d2));
}

varying vec2 uvv;
void vertex() { uvv = UV; }

void fragment() {
	vec2 uv = uvv;
	vec3 base = texture(albedo_tex, uv).rgb;
	float lum = dot(base, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(base, vec3(lum), desat) * tint;

	// livid mottling: pooled blood, bruise-coloured blotches
	float mt = smoothstep(0.42, 0.72, fbm(uv * scale * 0.7 + 3.0));
	col = mix(col, mottle_col * (0.6 + 0.8 * fbm(uv * scale * 3.0)), mt * mottle_amt);

	// veins: thin ridges of warped noise, a little blue-black
	vec2 w = uv * scale * 1.6 + vec2(fbm(uv * scale * 1.2), fbm(uv * scale * 1.2 + 9.0)) * 1.8;
	float r = 1.0 - abs(fbm(w) * 2.0 - 1.0);
	float veins = smoothstep(0.90, 0.985, r) * smoothstep(0.35, 0.65, fbm(uv * scale * 0.5 + 21.0));
	col = mix(col, vein_col, veins * vein_amt);

	// cracked, dry skin in patches
	vec2 c = cell(uv * scale * 3.5 + fbm(uv * scale) * 0.6);
	float line = 1.0 - smoothstep(0.0, 0.06, c.y - c.x);
	float patch = smoothstep(0.50, 0.68, fbm(uv * scale * 0.9 + 40.0));
	float cracks = line * patch * crack_amt;
	col = mix(col, crack_col, cracks);
	float plates = patch * crack_amt * (0.5 + 0.5 * h21(floor(uv * scale * 3.5)));   // each flake of skin a slightly different tone
	col *= 1.0 - 0.18 * plates;

	// sores and weeping wounds
	float sore = smoothstep(0.72, 0.80, fbm(uv * scale * 1.1 + 70.0)) * sore_amt;
	col = mix(col, sore_col, sore);

	// grime: dirt ground into the creases
	float gr = smoothstep(0.35, 0.75, fbm(uv * scale * 2.2 + 11.0)) * grime_amt;
	col = mix(col, grime_col, gr);

	// micro relief: pores, fine wrinkles, deep cracks, so light rakes across the skin instead of sliding over paint
	float pores = vn(uv * scale * 38.0) * 0.5 + vn(uv * scale * 90.0) * 0.5;
	float wrinkle = abs(fbm(uv * scale * 9.0) * 2.0 - 1.0);
	float h = 0.16 * pores + 0.30 * wrinkle - 1.1 * cracks - 0.5 * sore;
	vec3 dpdx = dFdx(VERTEX); vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h); float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL); vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	NORMAL = normalize(abs(det) * NORMAL - bump * grad);
	col *= 0.9 + 0.2 * pores;      // pores catch grime
	ALBEDO = col;
	SSS_STRENGTH = sss * (1.0 - 0.8 * cracks) * (1.0 - 0.5 * gr);
	SSS_TRANSMITTANCE_COLOR = vec4(0.45, 0.12, 0.10, 1.0);
	SSS_TRANSMITTANCE_DEPTH = 0.04;
	RIM = 0.25; RIM_TINT = 0.6;
	float rough = mix(0.82, 0.18, wet * (0.4 + 0.6 * fbm(uv * scale * 2.0)));
	ROUGHNESS = rough - 0.2 * cracks;
	SPECULAR = 0.4 + 0.4 * wet;
	// glowing embers inside the cracks
	EMISSION = vec3(1.0, 0.28, 0.05) * ember * (cracks * 2.5 + smoothstep(0.62, 0.7, fbm(uv * scale * 1.6 + 5.0)) * line * 3.0);
}
