shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
// Inverted-hull outline: the mesh drawn again, pushed outward along its normals, back faces only.
uniform vec4 color : source_color = vec4(0.9, 0.6, 0.25, 0.22);
uniform float grow = 0.008;
void vertex() { VERTEX += NORMAL * grow; }
void fragment() { ALBEDO = color.rgb; ALPHA = color.a; }
