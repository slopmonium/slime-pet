shader_type spatial;
// The 3D pond's solid parts (world/pond_model.gd): flat colours per vertex,
// lit from the top left like the hats and the paper plane (two tones with a
// soft edge), a touch of rim light, and a glint on shiny things.
render_mode unshaded, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform float gloss = 0.0;
uniform float shade = 0.68; // How dark the side away from the light is.

void fragment() {
	// The light, in view space (the stage's camera only ever looks down -z).
	vec3 L = normalize(vec3(-0.35, 0.65, 0.68));
	vec3 n = normalize(NORMAL);
	float lit = smoothstep(-0.08, 0.14, dot(n, L));
	vec3 col = COLOR.rgb * mix(shade, 1.0, lit);
	col += vec3(pow(1.0 - max(n.z, 0.0), 3.0) * 0.06);
	if (gloss > 0.0) {
		float s = pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 50.0);
		col = mix(col, vec3(1.0), smoothstep(0.45, 0.55, s) * gloss);
	}
	ALBEDO = clamp(col, 0.0, 1.0);
}
