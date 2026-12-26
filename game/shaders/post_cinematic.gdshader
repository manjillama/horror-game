shader_type canvas_item;
// Subtle lens/film pass: chromatic fringe toward the edges, vignette, fine grain, slight lift of blacks.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fringe = 0.0016;
uniform float vignette = 0.55;
uniform float grain = 0.035;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 off = c * r2 * fringe * 14.0;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	col *= 1.0 - vignette * smoothstep(0.12, 0.62, r2);
	float g = hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 100.0) - 0.5;
	col += g * grain * (1.0 - clamp(dot(col, vec3(0.33)) * 2.0, 0.0, 0.8));
	COLOR = vec4(col, 1.0);
}
