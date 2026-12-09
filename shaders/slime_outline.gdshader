shader_type spatial;
// The dark outline: the same bent mesh, pushed out along its normals and drawn
// inside-out, so only a thin rim shows around the body's silhouette.
render_mode unshaded, cull_front, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

#include "res://shaders/slime_deform.gdshaderinc"

uniform vec3 color = vec3(0.18, 0.42, 0.31); // sRGB.
uniform float width = 1.6; // Pixels.

void vertex() {
	rest_pos = VERTEX;
	rest_normal = NORMAL;
	vec3 wp;
	vec3 wn;
	vec3 cp;
	deform(VERTEX, NORMAL, wp, wn, cp);
	cube_pos = cp;
	wp = keep_in_bounds(wp, 0.0);
	// Push out in the screen plane only, so the rim has the same width all round.
	vec2 push = wn.xy;
	float len = length(push);
	push = len > 1e-4 ? push / len : vec2(0.0);
	wp.xy += push * width;
	wp.z -= width;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = -normalize(mat3(VIEW_MATRIX) * wn);
}

void fragment() {
	ALBEDO = color;
}
