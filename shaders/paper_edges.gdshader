shader_type spatial;
// The dark lines along folded paper's edges (world/paper_plane_model.gd).
// Paper has no thickness to push out into an outline the way the slime and
// hats do, so each edge is a thin ribbon instead, turned to face the screen
// and `width` pixels wide whichever way the paper turns: every corner of the
// ribbon carries the edge's other end (CUSTOM0.xyz) and which side it's on
// (CUSTOM0.w). Lines are nudged toward the camera so they sit on top of
// their own paper, while paper in front still hides them.
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform float width = 1.4; // Pixels.

void vertex() {
	vec4 a = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 b = MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0);
	// Orthographic: view space is already in pixels.
	vec2 d = b.xy - a.xy;
	float len = length(d);
	d = len > 1e-4 ? d / len : vec2(1.0, 0.0);
	a.xy += (vec2(-d.y, d.x) * CUSTOM0.w - d) * width * 0.5;
	a.z += 1.0;
	POSITION = PROJECTION_MATRIX * a;
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
