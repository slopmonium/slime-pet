shader_type spatial;
// The slime's jelly arm (slime_arm.gd): a tube in world space, shaded like
// its body, so where it comes out of the body the two look like one jelly.
render_mode unshaded, cull_back, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

#include "res://shaders/slime_shading.gdshaderinc"

uniform vec3 color = vec3(0.37, 0.84, 0.63); // sRGB.
uniform vec2 body_span = vec2(100.0, 0.0); // The body's top and bottom, world y.
uniform float shine = 1.0;

varying float vertical;

void vertex() {
	vertical = clamp((body_span.x - VERTEX.y) / max(body_span.x - body_span.y, 1.0), 0.0, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 base = jelly_base(n, color, vertical);
	base = mix(base, vec3(1.0), jelly_gloss(n) * shine);
	ALBEDO = clamp(base, 0.0, 1.0);
}
