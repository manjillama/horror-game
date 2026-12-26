shader_type spatial;
render_mode cull_disabled;
// The ghost's shawl: the part fitted to her body stays put, the free end floats and ripples
// in a wind nobody else feels. UV2.x (baked into the model) is 0 where fitted and 1 where free.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.16;
uniform float speed = 1.2;

void vertex() {
	float f = UV2.x;
	float k = f * f;
	float t = TIME * speed;
	float w1 = sin(t + VERTEX.y * 2.6 + VERTEX.z * 1.7);
	float w2 = sin(t * 0.7 + VERTEX.x * 3.3 + VERTEX.z * 2.4 + 1.3);
	float w3 = cos(t * 1.3 + VERTEX.y * 3.9 + VERTEX.x * 2.1);
	VERTEX += NORMAL * w1 * strength * k;
	VERTEX += vec3(w2 * 0.6, w3 * 0.8, w1 * 0.4) * strength * 0.7 * k;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
	ROUGHNESS = 1.0;
}
