shader_type spatial;
// The 3D toys' solid parts (world/toy_model.gd): one colour each, lit from
// the top left like the hats and the pond (two tones with a soft edge), a
// touch of rim light and a glint on shiny things. util/flat3d.gd draws the
// flat toys with the same light and tones.
render_mode unshaded, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float gloss = 0.0;
uniform float shade = 0.68; // How dark the side away from the light is.

void fragment() {
	vec3 L = normalize(vec3(-0.35, 0.65, 0.68));
	vec3 n = normalize(NORMAL);
	float lit = smoothstep(-0.08, 0.14, dot(n, L));
	// (A little darker the more a lit face turns from the light, so boxes'
	// faces aren't all one colour.)
	vec3 col = albedo.rgb * mix(shade, 0.86 + 0.14 * clamp(dot(n, L), 0.0, 1.0), lit);
	col += vec3(pow(1.0 - max(n.z, 0.0), 3.0) * 0.06);
	if (gloss > 0.0) {
		float s = pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 50.0);
		col = mix(col, vec3(1.0), smoothstep(0.45, 0.55, s) * gloss);
	}
	ALBEDO = clamp(col, 0.0, 1.0);
}
