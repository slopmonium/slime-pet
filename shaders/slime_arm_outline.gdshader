shader_type spatial;
// The arm's dark outline: its tube pushed out along its normals and drawn
// inside-out, like the body's (slime_outline.gdshader). Where the arm is
// inside the body, the body hides it, so the two outlines join up.
render_mode unshaded, cull_front, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform vec3 color = vec3(0.18, 0.42, 0.31); // sRGB.
uniform float width = 1.6; // Pixels.

void vertex() {
	vec3 wp = VERTEX;
	vec2 push = NORMAL.xy;
	float len = length(push);
	push = len > 1e-4 ? push / len : vec2(0.0);
	wp.xy += push * width;
	wp.z -= width;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = -normalize(mat3(VIEW_MATRIX) * NORMAL);
}

void fragment() {
	ALBEDO = color;
}
