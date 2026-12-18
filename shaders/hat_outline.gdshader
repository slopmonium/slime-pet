shader_type spatial;
// A hat's dark outline, like the slime's: the bent mesh pushed out in the
// screen plane and drawn inside-out, so only a thin rim shows around it. Its
// normals are smoothed across hard edges (hat_mesh.gd), so the rim doesn't
// split at corners. Each bit is its own colour, darkened.
render_mode unshaded, cull_front, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

#include "res://shaders/hat_skin.gdshaderinc"

uniform float width = 1.6; // Pixels.

void vertex() {
	vec3 wp;
	vec3 wn;
	skin(VERTEX, NORMAL, CUSTOM0, CUSTOM1, wp, wn);
	vec2 push = wn.xy;
	float len = length(push);
	push = len > 1e-4 ? push / len : vec2(0.0);
	wp.xy += push * width;
	wp.z -= width;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = -normalize(mat3(VIEW_MATRIX) * wn);
}

void fragment() {
	ALBEDO = tinted(COLOR.rgb) * 0.45;
}
