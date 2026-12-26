shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Rotted funeral-sari overlay: keeps the original colour texture, then adds mud up from the hem,
// rust-black blood runs, mildew, a tarnished gold border that is half gone, and moth-eaten holes.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.5, 0.38, 0.36, 1.0);
uniform vec4 mud_col : source_color = vec4(0.07, 0.05, 0.035, 1.0);
uniform vec4 blood_col : source_color = vec4(0.12, 0.015, 0.012, 1.0);
uniform vec4 mildew_col : source_color = vec4(0.10, 0.13, 0.10, 1.0);
uniform vec4 gold_col : source_color = vec4(0.46, 0.33, 0.11, 1.0);
uniform float hem_y = 0.30;
uniform float border_y = 0.50;
uniform float holes = 0.80;
varying vec3 lp;

float h31(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++) { s += a * vn(p); p *= 2.07; a *= 0.5; } return s; }

void vertex() { lp = VERTEX; }

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint.rgb;
	// fine woven threads
	col *= 0.85 + 0.15 * sin(UV.x * 900.0) * sin(UV.y * 900.0);
	float n = fbm(lp * 7.0);
	// mud wicking up from the hem, ragged edge
	float mud = smoothstep(hem_y + 0.18 * (n - 0.5) * 2.0, hem_y - 0.15, lp.y);
	col = mix(col, mud_col.rgb, clamp(mud, 0.0, 0.92));
	// general grime blotches
	col *= 0.55 + 0.6 * fbm(lp * 3.0 + 4.0);
	// blood runs: stretched vertically
	float run = fbm(vec3(lp.x * 38.0, lp.y * 2.6, lp.z * 38.0));
	float blood = smoothstep(0.56, 0.66, run) * smoothstep(0.1, 0.9, fbm(lp * 2.0));
	col = mix(col, blood_col.rgb, blood * 0.9);
	// mildew speckle
	float mil = smoothstep(0.66, 0.78, fbm(lp * 16.0 + 9.0));
	col = mix(col, mildew_col.rgb, mil * 0.6);
	// tarnished gold border band, broken up
	float ang = atan(lp.x, lp.z);
	float band = smoothstep(0.035, 0.0, abs(lp.y - border_y));
	float pat = 0.5 + 0.5 * sin(ang * 40.0) * sin(lp.y * 260.0);
	float broken = smoothstep(0.35, 0.6, fbm(lp * 9.0 + 2.0));
	col = mix(col, gold_col.rgb * (0.6 + 0.5 * pat), band * broken * 0.9);
	// second, narrower motif row higher up: a row of diamonds
	float b2 = smoothstep(0.03, 0.0, abs(lp.y - (border_y + 0.22)));
	float dia = step(0.0, sin(ang * 26.0) * sin((lp.y - border_y) * 150.0));
	col = mix(col, gold_col.rgb * 0.7, b2 * dia * broken * 0.85);
	// pale grave-dust settled in the folds
	col = mix(col, vec3(0.45, 0.42, 0.38), smoothstep(0.7, 0.85, fbm(lp * 5.0 + 17.0)) * 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	// moth holes, more of them near the hem
	float hole = fbm(lp * 13.0 + 31.0) + 0.12 * mud;
	ALPHA = step(0.0, holes - hole + 0.0) > 0.5 ? 1.0 : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
