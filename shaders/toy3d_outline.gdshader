shader_type spatial;
// The 3D toys' dark outlines: each part pushed out across the screen by a
// fixed number of pixels and drawn inside-out, so only a rim shows (like the
// hats'). Its mesh has its normals smoothed across hard edges, so the rim
// doesn't split at corners.
render_mode unshaded, cull_front, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform float width = 1.3; // Pixels.
uniform vec4 ink : source_color = vec4(0.25, 0.2, 0.3, 1.0);

void vertex() {
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 push = n.xy;
	float len = length(push);
	push = len > 1e-4 ? push / len : vec2(0.0);
	VERTEX.xy += push * width;
	VERTEX.z -= width;
	NORMAL = n;
}

void fragment() {
	ALBEDO = ink.rgb;
}
