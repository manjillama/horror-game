shader_type spatial;
render_mode cull_disabled;
// Hair that drifts as if she were underwater: the roots stay on her head (so the face stays hidden),
// the lengths lift, spread and sway more and more toward the tips.
uniform vec4 hair_col : source_color = vec4(0.025, 0.024, 0.03, 1.0);
uniform float lift = 0.35;
uniform float spread = 2.6;
uniform float sway = 0.26;
uniform float speed = 0.5;
uniform float head_y = 1.72;
uniform float length_y = 1.55;
uniform vec2 centre = vec2(0.0, 0.37);

void vertex() {
	// movement starts at the roots and builds smoothly all the way down (no stiff top and floating bottom)
	float t = clamp((head_y - VERTEX.y) / length_y, 0.0, 1.0);
	float k = smoothstep(0.0, 1.0, pow(t, 0.8));
	vec2 d = VERTEX.xz - centre;
	// a slow wave travelling down the length; neighbouring strands share a phase
	float ph = TIME * speed - t * 2.4 + (VERTEX.x + VERTEX.z) * 3.0;
	float fx = sin(ph) + 0.4 * sin(ph * 1.9 + 1.0 + t * 3.0);
	float fz = cos(ph * 0.8 + 0.7);
	VERTEX.x += d.x * k * (spread - 1.0) + fx * sway * k;
	VERTEX.z += d.y * k * (spread - 1.0) * 0.7 + fz * sway * 1.1 * k;
	VERTEX.y += k * (lift + 0.07 * sin(TIME * 0.31)) + 0.1 * sin(ph * 1.2) * k;
}

void fragment() {
	ALBEDO = hair_col.rgb;
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
}
