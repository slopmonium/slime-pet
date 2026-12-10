shader_type spatial;
// Folded paper (world/paper_plane_model.gd): flat colours (sRGB, per
// vertex) lit from the top left like the hats (hat.gdshader), on both sides,
// since paper is thin.
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform float wet = 0.0; // 0-1: soaked paper goes darker and bluer.

void fragment() {
	// Whichever side of the paper you're looking at (view space: the
	// camera looks down -z).
	vec3 n = normalize(NORMAL);
	n = n.z < 0.0 ? -n : n;
	vec3 col = mix(COLOR.rgb, COLOR.rgb * vec3(0.72, 0.78, 0.9), wet * 0.6);
	// The light, in view space (the stage's camera only ever looks down -z).
	float c = dot(n, normalize(vec3(-0.35, 0.65, 0.68)));
	float lit = smoothstep(-0.12, 0.12, c);
	vec3 base = mix(col * vec3(0.72, 0.74, 0.84), col, lit);
	base = mix(base, col + (1.0 - col) * 0.15, smoothstep(0.6, 0.8, c));
	ALBEDO = clamp(base, 0.0, 1.0);
}
