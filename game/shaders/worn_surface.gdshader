shader_type spatial;
// World-space triplanar surface that hides texture repetition: two different scales and
// rotations are blended by a slow noise, plus broad light/dark patches and rising damp
// (walls get darker and greener toward the floor). Used for walls, floors and wood.

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : hint_roughness_g, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float use_rough = 0.0;
uniform float uv_scale = 0.28;
uniform float roughness_value = 0.88;
uniform float damp_height = 1.3;
uniform vec3 damp_tint = vec3(0.35, 0.5, 0.36);
uniform float damp_amount = 0.75;
uniform float patch_amount = 0.55;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float dirt_amount = 0.0;
uniform vec3 age_tint = vec3(1.0);
uniform float soot_amount = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
			mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

vec2 rot(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Triplanar sampling that skips axes with almost no weight (walls are nearly always one axis).
// Derivatives are taken before the branches so mip selection stays correct.
vec3 tri_albedo(vec3 p, vec3 w, float s, float angle) {
	vec2 ux = rot(p.zy * s, angle);
	vec2 uy = rot(p.xz * s, angle);
	vec2 uz = rot(p.xy * s, angle);
	vec2 dxx = dFdx(ux), dxy = dFdy(ux), dyx = dFdx(uy), dyy = dFdy(uy), dzx = dFdx(uz), dzy = dFdy(uz);
	vec3 c = vec3(0.0);
	float tot = 0.0;
	if (w.x > 0.02) { c += textureGrad(albedo_tex, ux, dxx, dxy).rgb * w.x; tot += w.x; }
	if (w.y > 0.02) { c += textureGrad(albedo_tex, uy, dyx, dyy).rgb * w.y; tot += w.y; }
	if (w.z > 0.02) { c += textureGrad(albedo_tex, uz, dzx, dzy).rgb * w.z; tot += w.z; }
	return c / max(tot, 0.001);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= (w.x + w.y + w.z);

	float blend = smoothstep(0.3, 0.7, vnoise(vec2(wpos.x + wpos.z, wpos.y * 1.6) * 0.23 + 4.0));
	vec3 a1 = tri_albedo(wpos, w, uv_scale, 0.0);
	vec3 a2 = tri_albedo(wpos + vec3(7.3, 3.1, 11.7), w, uv_scale * 0.41, 0.83);
	vec3 col = mix(a1, a2, blend);

	// big soft light/dark patches so no two metres of wall look alike
	float patches = vnoise(vec2(wpos.x + wpos.z * 0.7, wpos.y * 0.8) * 0.37) * 0.6
			+ vnoise(vec2(wpos.z - wpos.x * 0.6, wpos.y * 1.3) * 0.9) * 0.4;
	col *= 1.0 - patch_amount * 0.5 + patch_amount * patches;

	// rising damp: darker and greener near the ground, on upright surfaces
	float vertical = 1.0 - smoothstep(0.4, 0.9, abs(n.y));
	float damp = (1.0 - smoothstep(0.0, damp_height, wpos.y)) * vertical;
	damp *= 0.6 + 0.8 * vnoise(vec2(wpos.x + wpos.z, 0.0) * 1.7);
	col = mix(col, col * damp_tint, clamp(damp * damp_amount, 0.0, 1.0));

	// century of dirt, leaf litter and moss creeping over upward-facing stone, in ragged irregular drifts
	if (dirt_amount > 0.0) {
		float up = smoothstep(0.6, 0.9, n.y);
		float big = vnoise(wpos.xz * 0.35 + 9.0);
		float mid = vnoise(wpos.xz * 1.3 + 3.0);
		float fine = vnoise(wpos.xz * 7.0);
		float m = smoothstep(0.42, 0.62, big * 0.6 + mid * 0.3 + (fine - 0.5) * 0.35) * up * dirt_amount;
		vec3 dcol = texture(dirt_tex, wpos.xz * 0.16).rgb * 1.5;
		col = mix(col, dcol, clamp(m, 0.0, 0.92));
		col *= 0.85 + 0.3 * vnoise(wpos.xz * 2.1);
	}
	col *= age_tint;
	if (soot_amount > 0.0) {
		// smoke and a century of damp: dark blotches and streaks, heaviest on undersides, plus pale mildew bloom
		float under = smoothstep(0.2, 0.8, -n.y) * 0.6 + 0.4;
		float sb = vnoise(wpos.xz * 0.8 + wpos.y * 3.0) * 0.55 + vnoise(wpos.xz * 3.1 + 5.0) * 0.3 + vnoise(wpos.xz * 11.0) * 0.15;
		float soot = smoothstep(0.35, 0.7, sb) * under * soot_amount;
		col = mix(col, col * vec3(0.28, 0.26, 0.25), clamp(soot, 0.0, 0.9));
		float mil = smoothstep(0.6, 0.85, vnoise(wpos.xz * 4.5 + wpos.y * 2.0 + 17.0)) * soot_amount * 0.4;
		col = mix(col, col * vec3(0.7, 0.85, 0.7), mil);
	}
	ALBEDO = col;
	vec2 ruv = w.y > 0.5 ? wpos.xz : (w.x > w.z ? wpos.zy : wpos.xy);
	float rt = texture(rough_tex, ruv * uv_scale).g;
	ROUGHNESS = mix(roughness_value, clamp(rt * 1.05, 0.15, 1.0), use_rough);

	// triplanar normal map (whiteout blend), converted to view space
	vec2 nx = wpos.zy * uv_scale, ny = wpos.xz * uv_scale, nz = wpos.xy * uv_scale;
	vec2 nxx = dFdx(nx), nxy = dFdy(nx), nyx = dFdx(ny), nyy = dFdy(ny), nzx = dFdx(nz), nzy = dFdy(nz);
	vec3 tx = vec3(0.0, 0.0, 1.0), ty = tx, tz = tx;
	if (w.x > 0.02) tx = textureGrad(normal_tex, nx, nxx, nxy).xyz * 2.0 - 1.0;
	if (w.y > 0.02) ty = textureGrad(normal_tex, ny, nyx, nyy).xyz * 2.0 - 1.0;
	if (w.z > 0.02) tz = textureGrad(normal_tex, nz, nzx, nzy).xyz * 2.0 - 1.0;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 nw = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
